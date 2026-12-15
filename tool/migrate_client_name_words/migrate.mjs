import { initializeApp, applicationDefault } from 'firebase-admin/app';
import { getFirestore, FieldPath } from 'firebase-admin/firestore';
import { clientNameWords } from './client_name_words.mjs';

const readPageSize = 300;
const writeBatchSize = 400;

function parseArguments(argv) {
  const projectIndex = argv.indexOf('--project');
  const projectId = projectIndex >= 0 ? argv[projectIndex + 1] : undefined;
  if (!projectId || projectId.startsWith('--')) {
    console.error('Usage: npm run migrate -- --project YOUR_PROJECT_ID [--write]');
    process.exit(1);
  }
  return { projectId, write: argv.includes('--write') };
}

function sameWords(saved, expected) {
  return (
    Array.isArray(saved) &&
    saved.length === expected.length &&
    saved.every((word, index) => word === expected[index])
  );
}

async function findChanges(firestore) {
  const changes = [];
  let total = 0;
  let last = null;
  for (;;) {
    let query = firestore
      .collection('transactions')
      .orderBy(FieldPath.documentId())
      .limit(readPageSize);
    if (last) query = query.startAfter(last);
    const page = await query.get();
    if (page.empty) break;
    for (const doc of page.docs) {
      total++;
      const clientName = doc.get('clientName');
      if (typeof clientName !== 'string') {
        console.warn(`Skipped ${doc.id}: clientName is missing`);
        continue;
      }
      const words = clientNameWords(clientName);
      if (!sameWords(doc.get('clientNameWords'), words)) {
        changes.push({ ref: doc.ref, words });
      }
    }
    last = page.docs[page.docs.length - 1];
  }
  return { total, changes };
}

async function applyChanges(firestore, changes) {
  for (let start = 0; start < changes.length; start += writeBatchSize) {
    const batch = firestore.batch();
    for (const { ref, words } of changes.slice(start, start + writeBatchSize)) {
      batch.update(ref, { clientNameWords: words });
    }
    await batch.commit();
    console.log(`Updated ${Math.min(start + writeBatchSize, changes.length)} of ${changes.length}`);
  }
}

async function main() {
  const { projectId, write } = parseArguments(process.argv.slice(2));
  initializeApp({ credential: applicationDefault(), projectId });
  const firestore = getFirestore();

  const { total, changes } = await findChanges(firestore);
  console.log(`Project: ${projectId}`);
  console.log(`Transactions read: ${total}`);
  console.log(`Need clientNameWords: ${changes.length}`);
  for (const { ref } of changes) console.log(`  ${ref.id}`);

  if (!write) {
    console.log('Dry run: nothing was written. Add --write to update them.');
    return;
  }
  await applyChanges(firestore, changes);
  console.log('Done.');
}

main().catch((error) => {
  console.error(error.message);
  process.exit(1);
});
