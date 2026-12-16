import { test } from 'node:test';
import assert from 'node:assert/strict';
import path from 'node:path';

import {
  checkBackupVolume,
  mountPointFromDf,
  planFiles,
  safeLocalPath,
  snapshotFolderName,
  toJsonValue,
} from './backup_plan.mjs';

test('storage paths stay inside the backup folder', () => {
  const root = '/Volumes/Backup/files';
  assert.equal(
    safeLocalPath(root, 'transactions/tx1/documents/doc1.jpg'),
    path.join(root, 'transactions', 'tx1', 'documents', 'doc1.jpg'),
  );
  for (const bad of ['../x.jpg', 'a/../../x', '/etc/passwd', 'a//b', 'a\\b', '', './a', 'a/']) {
    assert.throws(() => safeLocalPath(root, bad), /Unsafe|leaves/, bad);
  }
});

test('only new or changed files are downloaded', () => {
  const remote = [
    { name: 'a.jpg', size: 10, md5Hash: 'm1', generation: '1' },
    { name: 'b.jpg', size: 20, md5Hash: 'm2', generation: '1' },
    { name: 'c.jpg', size: 30, md5Hash: 'm3', generation: '1' },
    { name: 'd.jpg', size: 40, md5Hash: 'm4', generation: '1' },
    { name: 'folder/', size: 0, md5Hash: 'x', generation: '1' },
  ];
  const manifest = {
    'a.jpg': { size: 10, md5Hash: 'm1', generation: '1' },
    'b.jpg': { size: 20, md5Hash: 'old', generation: '1' },
    'd.jpg': { size: 40, md5Hash: 'm4', generation: '1' },
    'gone.jpg': { size: 5, md5Hash: 'm0', generation: '1' },
  };
  const exists = (name) => name !== 'd.jpg';

  const plan = planFiles(remote, manifest, exists);

  assert.deepEqual(plan.unchanged.map((f) => f.name), ['a.jpg']);
  assert.deepEqual(plan.toDownload.map((f) => f.name), ['b.jpg', 'c.jpg', 'd.jpg']);
  assert.deepEqual(plan.missingInCloud, ['gone.jpg']);
});

test('without a checksum, size and generation decide', () => {
  const remote = [{ name: 'a.pdf', size: 10, generation: '2' }];

  assert.equal(
    planFiles(remote, { 'a.pdf': { size: 10, generation: '2' } }, () => true).toDownload.length,
    0,
  );
  assert.equal(
    planFiles(remote, { 'a.pdf': { size: 10, generation: '1' } }, () => true).toDownload.length,
    1,
  );
});

test('Firestore values become plain JSON with exact dates', () => {
  const timestamp = {
    seconds: 1765900800,
    nanoseconds: 0,
    toDate: () => new Date('2025-12-16T16:00:00.000Z'),
  };

  assert.deepEqual(
    toJsonValue({
      clientName: 'Test User 1',
      dateReceived: timestamp,
      words: ['t', 'te'],
      clientPhone: null,
      nested: { at: timestamp, count: 3, ok: true },
    }),
    {
      clientName: 'Test User 1',
      clientPhone: null,
      dateReceived: { __type: 'timestamp', value: '2025-12-16T16:00:00.000Z' },
      nested: {
        at: { __type: 'timestamp', value: '2025-12-16T16:00:00.000Z' },
        count: 3,
        ok: true,
      },
      words: ['t', 'te'],
    },
  );
});

test('a second snapshot on the same day gets its own folder', () => {
  const now = new Date(2026, 11, 16, 9, 5, 7);

  assert.equal(snapshotFolderName(now, new Set()), '2026-12-16');
  assert.equal(snapshotFolderName(now, new Set(['2026-12-16'])), '2026-12-16_090507');
  assert.equal(
    snapshotFolderName(now, new Set(['2026-12-16', '2026-12-16_090507'])),
    '2026-12-16_090507-2',
  );
  assert.equal(
    snapshotFolderName(
      now,
      new Set(['2026-12-16', '2026-12-16_090507', '2026-12-16_090507-2']),
    ),
    '2026-12-16_090507-3',
  );
});

test('reads the mount point from df, including spaces', () => {
  const output =
    'Filesystem 1024-blocks Used Available Capacity Mounted on\n' +
    '/dev/disk4s1 976000000 1000 975000000 1% /Volumes/Office Backup\n';

  assert.equal(mountPointFromDf(output), '/Volumes/Office Backup');
});

function plist({ mountPoint, filesystem = 'apfs', fileVault = true, encryption = true }) {
  return `<?xml version="1.0"?><plist><dict>
    <key>Encryption</key><${encryption}/>
    <key>FileVault</key><${fileVault}/>
    <key>FilesystemType</key><string>${filesystem}</string>
    <key>MountPoint</key><string>${mountPoint}</string>
  </dict></plist>`;
}

test('accepts only an encrypted APFS external drive', () => {
  assert.equal(checkBackupVolume(plist({ mountPoint: '/Volumes/Office Backup' })).ok, true);

  const internal = checkBackupVolume(plist({ mountPoint: '/' }));
  assert.equal(internal.ok, false);
  assert.match(internal.problems.join(), /external drive/);

  const plain = checkBackupVolume(
    plist({ mountPoint: '/Volumes/USB', fileVault: false, encryption: false }),
  );
  assert.equal(plain.ok, false);
  assert.match(plain.problems.join(), /encrypted/);

  const exfat = checkBackupVolume(plist({ mountPoint: '/Volumes/USB', filesystem: 'exfat' }));
  assert.equal(exfat.ok, false);
  assert.match(exfat.problems.join(), /APFS/);
});
