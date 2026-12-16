import path from 'node:path';

export const knownCollections = [
  'transactions',
  'standaloneDocuments',
  'priceRecords',
  'staff',
];

export const transactionDocumentsGroup = 'documents';

export function safeLocalPath(root, storagePath) {
  if (
    typeof storagePath !== 'string' ||
    storagePath.length === 0 ||
    storagePath.startsWith('/') ||
    storagePath.includes('\\') ||
    storagePath.split('/').some((part) => part === '' || part === '.' || part === '..')
  ) {
    throw new Error(`Unsafe storage path: ${JSON.stringify(storagePath)}`);
  }
  const resolvedRoot = path.resolve(root);
  const target = path.resolve(resolvedRoot, ...storagePath.split('/'));
  if (!target.startsWith(resolvedRoot + path.sep)) {
    throw new Error(`Storage path leaves the backup folder: ${storagePath}`);
  }
  return target;
}

export function sameFile(remote, saved) {
  if (!saved) return false;
  if (Number(saved.size) !== Number(remote.size)) return false;
  if (remote.md5Hash && saved.md5Hash) return remote.md5Hash === saved.md5Hash;
  return String(saved.generation) === String(remote.generation);
}

export function planFiles(remoteFiles, manifest, existsLocally) {
  const toDownload = [];
  const unchanged = [];
  for (const remote of remoteFiles) {
    if (remote.name.endsWith('/')) continue;
    if (sameFile(remote, manifest[remote.name]) && existsLocally(remote.name)) {
      unchanged.push(remote);
    } else {
      toDownload.push(remote);
    }
  }
  const remoteNames = new Set(remoteFiles.map((file) => file.name));
  const missingInCloud = Object.keys(manifest)
    .filter((name) => !remoteNames.has(name))
    .sort();
  return { toDownload, unchanged, missingInCloud };
}

export function toJsonValue(value) {
  if (value === null || value === undefined) return null;
  if (Array.isArray(value)) return value.map(toJsonValue);
  if (typeof value === 'object') {
    if (typeof value.toDate === 'function' && 'seconds' in value && 'nanoseconds' in value) {
      return { __type: 'timestamp', value: value.toDate().toISOString() };
    }
    if (typeof value.path === 'string' && typeof value.parent === 'object' && 'firestore' in value) {
      return { __type: 'reference', path: value.path };
    }
    if (typeof value.latitude === 'number' && typeof value.longitude === 'number') {
      return { __type: 'geopoint', latitude: value.latitude, longitude: value.longitude };
    }
    if (value instanceof Uint8Array) {
      return { __type: 'bytes', base64: Buffer.from(value).toString('base64') };
    }
    return Object.fromEntries(
      Object.keys(value)
        .sort()
        .map((key) => [key, toJsonValue(value[key])]),
    );
  }
  return value;
}

export function snapshotFolderName(now, existing) {
  const pad = (n) => String(n).padStart(2, '0');
  const day = `${now.getFullYear()}-${pad(now.getMonth() + 1)}-${pad(now.getDate())}`;
  if (!existing.has(day)) return day;
  const withTime = `${day}_${pad(now.getHours())}${pad(now.getMinutes())}${pad(now.getSeconds())}`;
  if (!existing.has(withTime)) return withTime;
  let count = 2;
  while (existing.has(`${withTime}-${count}`)) count++;
  return `${withTime}-${count}`;
}

export function mountPointFromDf(dfOutput) {
  const lines = dfOutput.trim().split('\n');
  if (lines.length < 2) throw new Error('Could not read df output');
  const fields = lines[lines.length - 1].trim().split(/\s+/);
  if (fields.length < 6) throw new Error('Could not read df output');
  return fields.slice(5).join(' ');
}

function plistValue(plist, key) {
  const escaped = key.replace(/[.*+?^${}()|[\]\\]/g, '\\$&');
  const flag = plist.match(new RegExp(`<key>${escaped}</key>\\s*<(true|false)\\s*/>`));
  if (flag) return flag[1] === 'true';
  const text = plist.match(new RegExp(`<key>${escaped}</key>\\s*<string>([^<]*)</string>`));
  return text ? text[1] : undefined;
}

export function checkBackupVolume(diskutilPlist) {
  const mountPoint = plistValue(diskutilPlist, 'MountPoint');
  const filesystem = String(plistValue(diskutilPlist, 'FilesystemType') ?? '').toLowerCase();
  const encrypted =
    plistValue(diskutilPlist, 'FileVault') === true ||
    plistValue(diskutilPlist, 'Encryption') === true;
  const problems = [];
  if (typeof mountPoint !== 'string' || !mountPoint.startsWith('/Volumes/')) {
    problems.push('the destination must be on an external drive under /Volumes/');
  }
  if (filesystem !== 'apfs') problems.push('the drive must use APFS');
  if (!encrypted) problems.push('the drive must be encrypted');
  return { ok: problems.length === 0, mountPoint, problems };
}
