import { test, before } from 'node:test';
import assert from 'node:assert/strict';
import { execFileSync } from 'node:child_process';
import { existsSync, mkdtempSync, readFileSync, readdirSync } from 'node:fs';
import { tmpdir } from 'node:os';
import path from 'node:path';

import { initializeApp } from 'firebase-admin/app';
import { Timestamp, getFirestore } from 'firebase-admin/firestore';
import { getStorage } from 'firebase-admin/storage';

const projectId = 'demo-my-office';
const bucketName = `${projectId}.appspot.com`;
const dest = mkdtempSync(path.join(tmpdir(), 'my-office-backup-'));

initializeApp({ projectId, storageBucket: bucketName });
const db = getFirestore();
const bucket = getStorage().bucket(bucketName);
const received = Timestamp.fromDate(new Date('2026-12-01T10:00:00Z'));

function runBackup(...extra) {
  return execFileSync(
    process.execPath,
    ['backup.mjs', '--project', projectId, '--bucket', bucketName, '--dest', dest, ...extra],
    {
      encoding: 'utf8',
      env: { ...process.env, BACKUP_ALLOW_UNENCRYPTED_FOR_EMULATOR_TESTS: '1' },
    },
  );
}

async function putFile(name, text) {
  await bucket.file(name).save(Buffer.from(text), { contentType: 'image/jpeg' });
}

before(async () => {
  await db.doc('staff/staff-uid').set({ email: 'staff@example.com' });
  await db.doc('transactions/tx-1').set({
    clientName: 'Test User 1',
    status: 'pending',
    dateReceived: received,
  });
  await db.doc('transactions/tx-1/documents/doc-1').set({
    name: 'Page 1',
    storagePath: 'transactions/tx-1/documents/doc-1.jpg',
    uploadedAt: received,
  });
  await db.doc('standaloneDocuments/sd-1').set({
    clientName: 'Test User 2',
    storagePath: 'standaloneDocuments/sd-1.jpg',
    uploadedAt: received,
  });
  await putFile('transactions/tx-1/documents/doc-1.jpg', 'first file');
  await putFile('standaloneDocuments/sd-1.jpg', 'second file');
});

test('the first run copies Firestore and every file', () => {
  const output = runBackup();

  assert.match(output, /Storage files downloaded: 2/);
  assert.match(output, /Finished without errors/);
  assert.equal(
    readFileSync(path.join(dest, 'files/transactions/tx-1/documents/doc-1.jpg'), 'utf8'),
    'first file',
  );
  assert.equal(readFileSync(path.join(dest, 'files/standaloneDocuments/sd-1.jpg'), 'utf8'), 'second file');

  const [snapshot] = readdirSync(path.join(dest, 'firestore'));
  const transactions = JSON.parse(
    readFileSync(path.join(dest, 'firestore', snapshot, 'transactions.json'), 'utf8'),
  );
  assert.equal(transactions.count, 1);
  assert.deepEqual(transactions.documents[0].data.dateReceived, {
    __type: 'timestamp',
    value: '2026-12-01T10:00:00.000Z',
  });
  const pages = JSON.parse(
    readFileSync(path.join(dest, 'firestore', snapshot, 'transactionDocuments.json'), 'utf8'),
  );
  assert.equal(pages.documents[0].path, 'transactions/tx-1/documents/doc-1');
  assert.ok(existsSync(path.join(dest, 'firestore', snapshot, 'staff.json')));
  assert.ok(existsSync(path.join(dest, 'files-manifest.json')));
  assert.ok(readdirSync(path.join(dest, 'logs')).length === 1);
});

test('the next run downloads nothing new but takes a new Firestore snapshot', () => {
  const output = runBackup();

  assert.match(output, /2 already backed up/);
  assert.match(output, /Storage files downloaded: 0/);
  assert.equal(readdirSync(path.join(dest, 'firestore')).length, 2);
});

test('a new file is the only one downloaded', async () => {
  await putFile('standaloneDocuments/sd-2.jpg', 'third file');

  const output = runBackup();

  assert.match(output, /Storage files downloaded: 1/);
  assert.equal(readFileSync(path.join(dest, 'files/standaloneDocuments/sd-2.jpg'), 'utf8'), 'third file');
});

test('a file removed from the cloud is kept and reported', async () => {
  await bucket.file('standaloneDocuments/sd-2.jpg').delete();

  const output = runBackup();

  assert.match(output, /kept local copy of standaloneDocuments\/sd-2\.jpg/);
  assert.ok(existsSync(path.join(dest, 'files/standaloneDocuments/sd-2.jpg')));
});

test('a dry run writes nothing', async () => {
  await putFile('standaloneDocuments/sd-3.jpg', 'fourth file');
  const snapshotsBefore = readdirSync(path.join(dest, 'firestore')).length;

  const output = runBackup('--dry-run');

  assert.match(output, /Storage files to download: 1/);
  assert.match(output, /Dry run: nothing was written/);
  assert.equal(readdirSync(path.join(dest, 'firestore')).length, snapshotsBefore);
  assert.ok(!existsSync(path.join(dest, 'files/standaloneDocuments/sd-3.jpg')));
});

test('without the test switch it refuses a folder that is not on an encrypted drive', () => {
  assert.throws(
    () =>
      execFileSync(
        process.execPath,
        ['backup.mjs', '--project', projectId, '--bucket', bucketName, '--dest', dest],
        { encoding: 'utf8', stdio: 'pipe', env: { ...process.env } },
      ),
    (error) => /Refusing to back up|diskutil|df/.test(String(error.stderr) + String(error.message)),
  );
});
