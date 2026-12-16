import { createHash } from 'node:crypto';
import { execFileSync } from 'node:child_process';
import { existsSync, mkdirSync, readdirSync, readFileSync, renameSync, rmSync, statSync, writeFileSync } from 'node:fs';
import path from 'node:path';

import { applicationDefault, initializeApp } from 'firebase-admin/app';
import { FieldPath, getFirestore } from 'firebase-admin/firestore';
import { getStorage } from 'firebase-admin/storage';

import {
  checkBackupVolume,
  knownCollections,
  mountPointFromDf,
  planFiles,
  safeLocalPath,
  snapshotFolderName,
  toJsonValue,
  transactionDocumentsGroup,
} from './backup_plan.mjs';

const readPageSize = 500;
const parallelDownloads = 4;

function parseArguments(argv) {
  const valueOf = (flag) => {
    const index = argv.indexOf(flag);
    const value = index >= 0 ? argv[index + 1] : undefined;
    return value && !value.startsWith('--') ? value : undefined;
  };
  const projectId = valueOf('--project');
  const dest = valueOf('--dest');
  if (!projectId || !dest) {
    console.error(
      'Usage: npm run backup -- --project YOUR_PROJECT_ID --dest "/Volumes/YourDrive/my_office_backup" [--bucket NAME] [--dry-run]',
    );
    process.exit(1);
  }
  return {
    projectId,
    dest: path.resolve(dest),
    bucketName: valueOf('--bucket'),
    dryRun: argv.includes('--dry-run'),
  };
}

function usingEmulators() {
  return Boolean(process.env.FIRESTORE_EMULATOR_HOST && process.env.FIREBASE_STORAGE_EMULATOR_HOST);
}

function checkDestination(dest) {
  if (!existsSync(dest) || !statSync(dest).isDirectory()) {
    throw new Error(`The backup folder does not exist: ${dest}\nCreate it on the encrypted drive first.`);
  }
  if (process.env.BACKUP_ALLOW_UNENCRYPTED_FOR_EMULATOR_TESTS === '1' && usingEmulators()) {
    return;
  }
  const mountPoint = mountPointFromDf(execFileSync('df', ['-P', dest], { encoding: 'utf8' }));
  const info = execFileSync('diskutil', ['info', '-plist', mountPoint], { encoding: 'utf8' });
  const volume = checkBackupVolume(info);
  if (!volume.ok) {
    throw new Error(`Refusing to back up to ${dest}: ${volume.problems.join('; ')}.`);
  }
}

async function chooseBucket(projectId, bucketName) {
  const storage = getStorage();
  if (bucketName) return storage.bucket(bucketName);
  for (const candidate of [`${projectId}.firebasestorage.app`, `${projectId}.appspot.com`]) {
    const bucket = storage.bucket(candidate);
    const [exists] = await bucket.exists();
    if (exists) return bucket;
  }
  throw new Error('Could not find the Storage bucket. Pass it with --bucket.');
}

async function readAll(query) {
  const documents = [];
  let last = null;
  for (;;) {
    let page = query.orderBy(FieldPath.documentId()).limit(readPageSize);
    if (last) page = page.startAfter(last);
    const snapshot = await page.get();
    documents.push(...snapshot.docs);
    if (snapshot.size < readPageSize) break;
    last = snapshot.docs[snapshot.docs.length - 1];
  }
  return documents.map((doc) => ({ id: doc.id, path: doc.ref.path, data: toJsonValue(doc.data()) }));
}

function writeJsonAtomically(file, value) {
  const partial = `${file}.partial`;
  writeFileSync(partial, JSON.stringify(value, null, 2) + '\n');
  renameSync(partial, file);
}

async function snapshotFirestore(firestore, dest, now, dryRun, log) {
  const known = new Set(knownCollections);
  const unknown = (await firestore.listCollections()).map((c) => c.id).filter((id) => !known.has(id));
  for (const id of unknown) log(`WARNING: collection "${id}" is not in the backup list`);

  const sets = [
    ...knownCollections.map((name) => ({ file: name, query: firestore.collection(name) })),
    { file: 'transactionDocuments', query: firestore.collectionGroup(transactionDocumentsGroup) },
  ];
  const results = [];
  for (const { file, query } of sets) {
    results.push({ file, documents: await readAll(query) });
  }
  const total = results.reduce((sum, r) => sum + r.documents.length, 0);
  for (const { file, documents } of results) log(`Firestore ${file}: ${documents.length} documents`);
  if (dryRun) return { total, folder: null };

  const parent = path.join(dest, 'firestore');
  mkdirSync(parent, { recursive: true });
  const folderName = snapshotFolderName(now, new Set(readdirSync(parent)));
  const partialFolder = path.join(parent, `${folderName}.partial`);
  rmSync(partialFolder, { recursive: true, force: true });
  mkdirSync(partialFolder);
  for (const { file, documents } of results) {
    writeJsonAtomically(path.join(partialFolder, `${file}.json`), {
      collection: file,
      exportedAt: now.toISOString(),
      count: documents.length,
      documents,
    });
  }
  renameSync(partialFolder, path.join(parent, folderName));
  return { total, folder: folderName };
}

function md5Base64(file) {
  return createHash('md5').update(readFileSync(file)).digest('base64');
}

async function downloadVerified(bucket, remote, target) {
  mkdirSync(path.dirname(target), { recursive: true });
  const partial = `${target}.partial`;
  await bucket.file(remote.name).download({ destination: partial, validation: false });
  const size = statSync(partial).size;
  if (size !== Number(remote.size)) {
    rmSync(partial, { force: true });
    throw new Error(`Size mismatch for ${remote.name}: expected ${remote.size}, got ${size}`);
  }
  const md5Hash = md5Base64(partial);
  if (remote.md5Hash && md5Hash !== remote.md5Hash) {
    rmSync(partial, { force: true });
    throw new Error(`Checksum mismatch for ${remote.name}`);
  }
  renameSync(partial, target);
}

async function backUpFiles(bucket, dest, dryRun, log) {
  const filesRoot = path.join(dest, 'files');
  const manifestFile = path.join(dest, 'files-manifest.json');
  const manifest = existsSync(manifestFile) ? JSON.parse(readFileSync(manifestFile, 'utf8')) : {};

  const [files] = await bucket.getFiles({ autoPaginate: true });
  const remote = files.map((file) => ({
    name: file.name,
    size: Number(file.metadata.size),
    md5Hash: file.metadata.md5Hash,
    generation: String(file.metadata.generation),
  }));
  for (const file of remote) safeLocalPath(filesRoot, file.name);

  const plan = planFiles(remote, manifest, (name) => existsSync(safeLocalPath(filesRoot, name)));
  const bytes = plan.toDownload.reduce((sum, file) => sum + file.size, 0);
  log(`Storage files: ${remote.length} in the cloud, ${plan.unchanged.length} already backed up`);
  log(`Storage files to download: ${plan.toDownload.length} (${(bytes / 1024 / 1024).toFixed(1)} MB)`);
  for (const name of plan.missingInCloud) log(`WARNING: kept local copy of ${name}, which is no longer in the cloud`);
  if (dryRun) return { downloaded: 0, failed: 0, plan };

  mkdirSync(filesRoot, { recursive: true });
  let downloaded = 0;
  const failures = [];
  const queue = [...plan.toDownload];
  const worker = async () => {
    for (let file = queue.shift(); file; file = queue.shift()) {
      try {
        await downloadVerified(bucket, file, safeLocalPath(filesRoot, file.name));
        manifest[file.name] = { size: file.size, md5Hash: file.md5Hash ?? null, generation: file.generation };
        downloaded++;
        if (downloaded % 20 === 0) {
          writeJsonAtomically(manifestFile, manifest);
          console.log(`  ${downloaded} of ${plan.toDownload.length} downloaded`);
        }
      } catch (error) {
        failures.push(`${file.name}: ${error.message}`);
      }
    }
  };
  await Promise.all(Array.from({ length: parallelDownloads }, worker));
  writeJsonAtomically(manifestFile, manifest);
  log(`Storage files downloaded: ${downloaded}`);
  for (const failure of failures) log(`ERROR: ${failure}`);
  return { downloaded, failed: failures.length, plan };
}

async function main() {
  const { projectId, dest, bucketName, dryRun } = parseArguments(process.argv.slice(2));
  const now = new Date();
  const lines = [];
  const log = (line) => {
    lines.push(line);
    console.log(line);
  };

  checkDestination(dest);
  initializeApp(
    usingEmulators() ? { projectId } : { credential: applicationDefault(), projectId },
  );
  const bucket = await chooseBucket(projectId, bucketName);
  log(`Backup of ${projectId} (bucket ${bucket.name}) to ${dest}${dryRun ? ' [dry run]' : ''}`);
  log(`Started ${now.toISOString()}`);

  const firestore = await snapshotFirestore(getFirestore(), dest, now, dryRun, log);
  if (firestore.folder) log(`Firestore snapshot: firestore/${firestore.folder} (${firestore.total} documents)`);
  const files = await backUpFiles(bucket, dest, dryRun, log);
  log(files.failed === 0 ? 'Finished without errors.' : `Finished with ${files.failed} errors. Run it again to retry them.`);

  if (!dryRun) {
    const logs = path.join(dest, 'logs');
    mkdirSync(logs, { recursive: true });
    writeFileSync(path.join(logs, `${firestore.folder}.txt`), lines.join('\n') + '\n');
  } else {
    console.log('Dry run: nothing was written.');
  }
  if (files.failed > 0) process.exitCode = 1;
}

main().catch((error) => {
  console.error(error.message);
  process.exit(1);
});
