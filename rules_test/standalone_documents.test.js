import { readFileSync } from 'node:fs';
import { after, before, beforeEach, describe, it } from 'node:test';

import {
  assertFails,
  assertSucceeds,
  initializeTestEnvironment,
} from '@firebase/rules-unit-testing';
import {
  Timestamp,
  collectionGroup,
  deleteDoc,
  doc,
  getDoc,
  getDocs,
  orderBy,
  query,
  serverTimestamp,
  setDoc,
  updateDoc,
  where,
} from 'firebase/firestore';

const STAFF_UID = 'staff-uid';
const OTHER_STAFF_UID = 'other-staff-uid';
const NOT_STAFF_UID = 'not-staff-uid';
const fixedTime = Timestamp.fromDate(new Date('2026-12-01T10:00:00Z'));

let testEnv;
let newCount = 0;

function transaction(status) {
  return {
    type: 'lienRelease',
    clientName: 'Test User 1',
    clientNameLower: 'test user 1',
    clientNameWords: ['t', 'te', 'tes', 'test', 'u', 'us', 'use', 'user', '1'],
    clientPhone: null,
    customerId: null,
    status,
    dateReceived: fixedTime,
    dateCompleted: status === 'completed' ? fixedTime : null,
    createdBy: STAFF_UID,
    createdAt: fixedTime,
    updatedAt: fixedTime,
  };
}

function standalone(id, fields = {}) {
  return {
    name: 'Police Reports 2026-12-01',
    mimeType: 'image/jpeg',
    sizeBytes: 1200000,
    storagePath: `standaloneDocuments/${id}.jpg`,
    category: 'policeReport',
    clientName: 'Test User 2',
    clientNameLower: 'test user 2',
    clientNameWords: ['t', 'te', 'tes', 'test', 'u', 'us', 'use', 'user', '2'],
    note: null,
    uploadedAt: serverTimestamp(),
    uploadedBy: STAFF_UID,
    transactionId: null,
    attachedAt: null,
    attachedBy: null,
    correctedAt: null,
    correctedBy: null,
    ...fields,
  };
}

function saved(id, fields = {}) {
  return standalone(id, { uploadedAt: fixedTime, ...fields });
}

function db(uid) {
  return uid
    ? testEnv.authenticatedContext(uid).firestore()
    : testEnv.unauthenticatedContext().firestore();
}

function create(fields = {}, { uid = STAFF_UID, idOverride } = {}) {
  newCount++;
  const id = idOverride ?? `NewStandalone${String(newCount).padStart(7, '0')}`;
  return setDoc(doc(db(uid), 'standaloneDocuments', id), standalone(id, fields));
}

function change(id, fields, uid = STAFF_UID) {
  return updateDoc(doc(db(uid), 'standaloneDocuments', id), fields);
}

const correction = (fields = {}) => ({
  clientName: 'Test User Two',
  clientNameLower: 'test user two',
  clientNameWords: ['t', 'te', 'tes', 'test', 'u', 'us', 'use', 'user', 'tw', 'two'],
  note: 'Corrected',
  category: 'saleDeed',
  correctedAt: serverTimestamp(),
  correctedBy: STAFF_UID,
  ...fields,
});

const attach = (transactionId, fields = {}) => ({
  transactionId,
  attachedAt: serverTimestamp(),
  attachedBy: STAFF_UID,
  ...fields,
});

before(async () => {
  testEnv = await initializeTestEnvironment({
    projectId: 'demo-my-office',
    firestore: {
      rules: readFileSync(new URL('../firestore.rules', import.meta.url), 'utf8'),
    },
  });
});

after(async () => {
  await testEnv.cleanup();
});

beforeEach(async () => {
  await testEnv.clearFirestore();
  await testEnv.withSecurityRulesDisabled(async (context) => {
    const adminDb = context.firestore();
    await setDoc(doc(adminDb, 'staff', STAFF_UID), { email: 'staff@example.com' });
    await setDoc(doc(adminDb, 'staff', OTHER_STAFF_UID), { email: 'other@example.com' });
    await setDoc(doc(adminDb, 'transactions', 'pending-tx'), transaction('pending'));
    await setDoc(doc(adminDb, 'transactions', 'completed-tx'), transaction('completed'));
    await setDoc(doc(adminDb, 'transactions', 'cancelled-tx'), transaction('cancelled'));
    await setDoc(doc(adminDb, 'transactions', 'pending-tx', 'documents', 'doc-1'), {
      name: 'ID_Front.jpg',
      mimeType: 'image/jpeg',
      sizeBytes: 1200,
      category: 'policeReport',
      uploadedAt: fixedTime,
      uploadedBy: STAFF_UID,
      storagePath: 'transactions/pending-tx/documents/doc-1.jpg',
    });
    await setDoc(doc(adminDb, 'standaloneDocuments', 'saved-doc'), saved('saved-doc'));
    await setDoc(
      doc(adminDb, 'standaloneDocuments', 'attached-doc'),
      saved('attached-doc', {
        transactionId: 'pending-tx',
        attachedAt: fixedTime,
        attachedBy: STAFF_UID,
      }),
    );
  });
});

describe('who can use standalone documents', () => {
  it('signed out: no read, create, correct or attach', async () => {
    await assertFails(getDoc(doc(db(null), 'standaloneDocuments', 'saved-doc')));
    await assertFails(create({}, { uid: null }));
    await assertFails(change('saved-doc', correction(), null));
    await assertFails(change('saved-doc', attach('pending-tx'), null));
  });

  it('not on the staff list: no read, create, correct or attach', async () => {
    await assertFails(getDoc(doc(db(NOT_STAFF_UID), 'standaloneDocuments', 'saved-doc')));
    await assertFails(create({ uploadedBy: NOT_STAFF_UID }, { uid: NOT_STAFF_UID }));
    await assertFails(
      change('saved-doc', correction({ correctedBy: NOT_STAFF_UID }), NOT_STAFF_UID),
    );
    await assertFails(
      change('saved-doc', attach('pending-tx', { attachedBy: NOT_STAFF_UID }), NOT_STAFF_UID),
    );
  });

  it('staff can read one', async () => {
    await assertSucceeds(getDoc(doc(db(STAFF_UID), 'standaloneDocuments', 'saved-doc')));
  });
});

describe('creating a standalone document', () => {
  it('staff can add a valid JPEG, PNG or PDF', async () => {
    await assertSucceeds(create());
    newCount++;
    const pngId = `NewStandalone${String(newCount).padStart(7, '0')}`;
    await assertSucceeds(
      create(
        { mimeType: 'image/png', storagePath: `standaloneDocuments/${pngId}.png` },
        { idOverride: pngId },
      ),
    );
    newCount++;
    const pdfId = `NewStandalone${String(newCount).padStart(7, '0')}`;
    await assertSucceeds(
      create(
        { mimeType: 'application/pdf', storagePath: `standaloneDocuments/${pdfId}.pdf` },
        { idOverride: pdfId },
      ),
    );
  });

  it('can have a short note', async () => {
    await assertSucceeds(create({ note: 'n'.repeat(200) }));
  });

  it('the path must be this document in the standalone folder, with a matching extension', async () => {
    await assertFails(create({ storagePath: 'standaloneDocuments/other-id.jpg' }));
    await assertFails(create({ storagePath: 'transactions/pending-tx/documents/x.jpg' }));
    newCount++;
    const id = `NewStandalone${String(newCount).padStart(7, '0')}`;
    await assertFails(
      create({ storagePath: `standaloneDocuments/${id}.pdf` }, { idOverride: id }),
    );
  });

  it('refuses unknown categories and file types', async () => {
    await assertFails(create({ category: 'spaceship' }));
    await assertFails(create({ mimeType: 'image/heic' }));
  });

  it('refuses empty or too large files', async () => {
    await assertFails(create({ sizeBytes: 0 }));
    await assertFails(create({ sizeBytes: 10 * 1024 * 1024 + 1 }));
    await assertSucceeds(create({ sizeBytes: 10 * 1024 * 1024 }));
  });

  it('needs a client name, its search key and name words', async () => {
    await assertFails(create({ clientName: '' }));
    await assertFails(create({ clientName: 'a'.repeat(101) }));
    await assertFails(create({ clientNameLower: '' }));
    await assertFails(create({ clientNameWords: [] }));
    await assertFails(create({ clientNameWords: 'test' }));
  });

  it('refuses a note over 200 characters', async () => {
    await assertFails(create({ note: 'n'.repeat(201) }));
    await assertFails(create({ note: 42 }));
  });

  it('cannot be created already attached or corrected', async () => {
    await assertFails(
      create({ transactionId: 'pending-tx', attachedAt: serverTimestamp(), attachedBy: STAFF_UID }),
    );
    await assertFails(create({ correctedAt: serverTimestamp(), correctedBy: STAFF_UID }));
  });

  it('needs server time and the uploader\'s own uid', async () => {
    await assertFails(create({ uploadedAt: Timestamp.now() }));
    await assertFails(create({ uploadedBy: OTHER_STAFF_UID }));
  });

  it('refuses extra or missing fields', async () => {
    await assertFails(create({ clientPhone: '00 000 000' }));
    newCount++;
    const id = `NewStandalone${String(newCount).padStart(7, '0')}`;
    const missingNote = standalone(id);
    delete missingNote.note;
    await assertFails(setDoc(doc(db(STAFF_UID), 'standaloneDocuments', id), missingNote));
  });
});

describe('correcting a standalone document', () => {
  it('staff can correct the client name, note and category', async () => {
    await assertSucceeds(change('saved-doc', correction()));
  });

  it('works on an attached document too', async () => {
    await assertSucceeds(change('attached-doc', correction()));
  });

  it('can correct only the category', async () => {
    await assertSucceeds(
      change('saved-doc', {
        category: 'saleDeed',
        correctedAt: serverTimestamp(),
        correctedBy: STAFF_UID,
      }),
    );
  });

  it('must record server time and the corrector\'s own uid', async () => {
    await assertFails(change('saved-doc', correction({ correctedAt: Timestamp.now() })));
    await assertFails(change('saved-doc', correction({ correctedBy: OTHER_STAFF_UID })));
    await assertFails(change('saved-doc', { clientName: 'Test User Two', clientNameLower: 'test user two' }));
  });

  it('the corrected details must still be valid', async () => {
    await assertFails(change('saved-doc', correction({ clientName: '' })));
    await assertFails(change('saved-doc', correction({ clientNameWords: [] })));
    await assertFails(change('saved-doc', correction({ category: 'spaceship' })));
    await assertFails(change('saved-doc', correction({ note: 'n'.repeat(201) })));
  });

  it('can never change the file, path, uploader or attachment', async () => {
    await assertFails(change('saved-doc', correction({ storagePath: 'standaloneDocuments/x.jpg' })));
    await assertFails(change('saved-doc', correction({ mimeType: 'application/pdf' })));
    await assertFails(change('saved-doc', correction({ sizeBytes: 10 })));
    await assertFails(change('saved-doc', correction({ name: 'Renamed' })));
    await assertFails(change('saved-doc', correction({ uploadedBy: OTHER_STAFF_UID })));
    await assertFails(change('saved-doc', correction({ transactionId: 'pending-tx' })));
    await assertFails(change('attached-doc', correction({ transactionId: null })));
  });
});

describe('attaching to a transaction', () => {
  it('can attach to a pending transaction', async () => {
    await assertSucceeds(change('saved-doc', attach('pending-tx')));
  });

  it('can attach to a completed transaction', async () => {
    await assertSucceeds(change('saved-doc', attach('completed-tx')));
  });

  it('cannot attach to a cancelled or missing transaction', async () => {
    await assertFails(change('saved-doc', attach('cancelled-tx')));
    await assertFails(change('saved-doc', attach('missing-tx')));
    await assertFails(change('saved-doc', attach('pending-tx/documents/doc-1')));
  });

  it('can only be attached once', async () => {
    await assertFails(change('attached-doc', attach('completed-tx')));
  });

  it('needs server time and the attacher\'s own uid', async () => {
    await assertFails(change('saved-doc', attach('pending-tx', { attachedAt: Timestamp.now() })));
    await assertFails(change('saved-doc', attach('pending-tx', { attachedBy: OTHER_STAFF_UID })));
  });

  it('cannot change anything else at the same time', async () => {
    await assertFails(change('saved-doc', attach('pending-tx', { clientName: 'Other' })));
    await assertFails(change('saved-doc', attach('pending-tx', { category: 'saleDeed' })));
  });
});

describe('standalone documents are permanent', () => {
  it('nobody can delete one, not even staff', async () => {
    await assertFails(deleteDoc(doc(db(STAFF_UID), 'standaloneDocuments', 'saved-doc')));
    await assertFails(deleteDoc(doc(db(STAFF_UID), 'standaloneDocuments', 'attached-doc')));
  });
});

describe('documents of every transaction by category', () => {
  const byCategory = (uid) =>
    getDocs(
      query(
        collectionGroup(db(uid), 'documents'),
        where('category', '==', 'policeReport'),
        orderBy('uploadedAt', 'desc'),
      ),
    );

  it('staff can list them', async () => {
    const result = await assertSucceeds(byCategory(STAFF_UID));
    if (result.size !== 1) throw new Error(`expected 1 document, got ${result.size}`);
  });

  it('signed out and non-staff cannot', async () => {
    await assertFails(byCategory(null));
    await assertFails(byCategory(NOT_STAFF_UID));
  });

  it('the collection-group rule does not allow writing', async () => {
    await assertFails(
      setDoc(doc(db(STAFF_UID), 'transactions', 'cancelled-tx', 'documents', 'doc-9'), {
        name: 'x',
      }),
    );
  });
});
