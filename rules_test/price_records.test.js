import { readFileSync } from 'node:fs';
import { after, before, beforeEach, describe, it } from 'node:test';

import {
  assertFails,
  assertSucceeds,
  initializeTestEnvironment,
} from '@firebase/rules-unit-testing';
import {
  Timestamp,
  collection,
  deleteDoc,
  doc,
  getDoc,
  getDocs,
  serverTimestamp,
  setDoc,
  updateDoc,
} from 'firebase/firestore';

const STAFF_UID = 'staff-uid';
const OTHER_STAFF_UID = 'other-staff-uid';
const NOT_STAFF_UID = 'not-staff-uid';
const ONE_HOUR_MS = 60 * 60 * 1000;
const THIS_YEAR = new Date().getUTCFullYear();

const fixedTime = Timestamp.fromDate(new Date('2024-05-15T12:00:00Z'));

let testEnv;

function hoursFromNow(hours) {
  return Timestamp.fromMillis(Date.now() + hours * ONE_HOUR_MS);
}

function utcDate(isoDate) {
  return Timestamp.fromDate(new Date(isoDate));
}

function transaction(type, status) {
  return {
    type,
    clientName: 'Test User 1',
    clientNameLower: 'test user 1',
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

function newRecord(fields = {}) {
  return {
    make: 'toyota',
    makeOther: null,
    makeOtherKey: null,
    model: 'COROLLA',
    modelKey: 'corolla',
    year: 2019,
    cylinders: '4',
    bodyType: 'sedan',
    fullOption: true,
    registrationStatus: 'newImport',
    entryYear: 2020,
    lastRegistrationDate: null,
    priceUsd: 12500,
    dateRegistered: hoursFromNow(-1),
    source: 'external',
    transactionId: null,
    createdBy: STAFF_UID,
    createdAt: serverTimestamp(),
    updatedAt: serverTimestamp(),
    ...fields,
  };
}

function savedRecord(fields = {}) {
  return newRecord({ createdAt: fixedTime, updatedAt: fixedTime, ...fields });
}

function staffDb() {
  return testEnv.authenticatedContext(STAFF_UID).firestore();
}

function notStaffDb() {
  return testEnv.authenticatedContext(NOT_STAFF_UID).firestore();
}

function signedOutDb() {
  return testEnv.unauthenticatedContext().firestore();
}

let externalCount = 0;

function createExternal(fields = {}, db = staffDb()) {
  externalCount += 1;
  return setDoc(doc(db, 'priceRecords', `external-${externalCount}`), newRecord(fields));
}

function createOffice(transactionId, fields = {}, recordId = transactionId) {
  return setDoc(
    doc(staffDb(), 'priceRecords', recordId),
    newRecord({ source: 'office', transactionId, ...fields }),
  );
}

function correct(fields) {
  return updateDoc(doc(staffDb(), 'priceRecords', 'saved-1'), {
    updatedAt: serverTimestamp(),
    ...fields,
  });
}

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
    const db = context.firestore();
    await setDoc(doc(db, 'staff', STAFF_UID), { email: 'staff@example.com' });
    await setDoc(doc(db, 'staff', OTHER_STAFF_UID), { email: 'other@example.com' });
    await setDoc(
      doc(db, 'transactions', 'car-registration-tx'),
      transaction('privateCarRegistration', 'completed'),
    );
    await setDoc(
      doc(db, 'transactions', 'car-transfer-tx'),
      transaction('privateCarOwnershipTransfer', 'completed'),
    );
    await setDoc(
      doc(db, 'transactions', 'pending-car-tx'),
      transaction('privateCarRegistration', 'pending'),
    );
    await setDoc(
      doc(db, 'transactions', 'lien-tx'),
      transaction('lienRelease', 'completed'),
    );
    await setDoc(doc(db, 'priceRecords', 'saved-1'), savedRecord());
  });
});

describe('who can use price records', () => {
  it('signed out: cannot read, create or delete', async () => {
    await assertFails(getDoc(doc(signedOutDb(), 'priceRecords', 'saved-1')));
    await assertFails(createExternal({}, signedOutDb()));
    await assertFails(deleteDoc(doc(signedOutDb(), 'priceRecords', 'saved-1')));
  });

  it('not on the staff list: cannot read, list, create, correct or delete', async () => {
    await assertFails(getDoc(doc(notStaffDb(), 'priceRecords', 'saved-1')));
    await assertFails(getDocs(collection(notStaffDb(), 'priceRecords')));
    await assertFails(createExternal({ createdBy: NOT_STAFF_UID }, notStaffDb()));
    await assertFails(
      updateDoc(doc(notStaffDb(), 'priceRecords', 'saved-1'), {
        priceUsd: 1,
        updatedAt: serverTimestamp(),
      }),
    );
    await assertFails(deleteDoc(doc(notStaffDb(), 'priceRecords', 'saved-1')));
  });

  it('staff can read, list and delete', async () => {
    await assertSucceeds(getDoc(doc(staffDb(), 'priceRecords', 'saved-1')));
    await assertSucceeds(getDocs(collection(staffDb(), 'priceRecords')));
    await assertSucceeds(deleteDoc(doc(staffDb(), 'priceRecords', 'saved-1')));
  });
});

describe('creating an external record', () => {
  it('staff can create a valid external record', async () => {
    await assertSucceeds(createExternal());
  });

  it('cannot link an external record to a transaction', async () => {
    await assertFails(createExternal({ transactionId: 'car-registration-tx' }));
  });

  it('cannot create it in someone else\'s name or with phone-clock times', async () => {
    await assertFails(createExternal({ createdBy: OTHER_STAFF_UID }));
    await assertFails(createExternal({ createdAt: Timestamp.now() }));
    await assertFails(createExternal({ updatedAt: Timestamp.now() }));
  });

  it('cannot add personal data or other extra fields', async () => {
    await assertFails(createExternal({ clientName: 'Test User 1' }));
    await assertFails(createExternal({ plateNumber: '123456' }));
    const missingModelKey = newRecord();
    delete missingModelKey.modelKey;
    await assertFails(setDoc(doc(staffDb(), 'priceRecords', 'external-1'), missingModelKey));
  });
});

describe('creating an office record', () => {
  it('works for completed private car registrations and ownership transfers', async () => {
    await assertSucceeds(createOffice('car-registration-tx'));
    await assertSucceeds(createOffice('car-transfer-tx'));
  });

  it('the record id must be the transaction id', async () => {
    await assertFails(createOffice('car-registration-tx', {}, 'some-other-id'));
  });

  it('refuses a pending transaction, another type, or a missing one', async () => {
    await assertFails(createOffice('pending-car-tx'));
    await assertFails(createOffice('lien-tx'));
    await assertFails(createOffice('missing-tx'));
  });

  it('refuses an office record without a transaction', async () => {
    await assertFails(
      setDoc(
        doc(staffDb(), 'priceRecords', 'office-1'),
        newRecord({ source: 'office', transactionId: null }),
      ),
    );
  });

  it('refuses an unknown source', async () => {
    await assertFails(createExternal({ source: 'website' }));
  });
});

describe('make', () => {
  it('a listed make must not have a make name', async () => {
    await assertFails(createExternal({ makeOther: 'PROTON', makeOtherKey: 'proton' }));
  });

  it('OTHER requires a make name and its key', async () => {
    await assertSucceeds(
      createExternal({ make: 'other', makeOther: 'PROTON', makeOtherKey: 'proton' }),
    );
  });

  it('OTHER without a make name is refused', async () => {
    await assertFails(createExternal({ make: 'other' }));
    await assertFails(createExternal({ make: 'other', makeOther: '', makeOtherKey: '' }));
    await assertFails(createExternal({ make: 'other', makeOther: 'PROTON', makeOtherKey: null }));
  });

  it('the make name must be English letters and numbers', async () => {
    await assertFails(
      createExternal({ make: 'other', makeOther: 'بروتون', makeOtherKey: 'بروتون' }),
    );
  });

  it('an unknown make is refused', async () => {
    await assertFails(createExternal({ make: 'trabant' }));
  });
});

describe('choices and text', () => {
  it('refuses values outside the dropdown lists', async () => {
    await assertFails(createExternal({ cylinders: '0' }));
    await assertFails(createExternal({ cylinders: 4 }));
    await assertFails(createExternal({ bodyType: 'limousine' }));
    await assertFails(createExternal({ registrationStatus: 'imported' }));
    await assertFails(createExternal({ fullOption: 'yes' }));
  });

  it('accepts Electric as a cylinder value', async () => {
    await assertSucceeds(createExternal({ cylinders: 'electric' }));
  });

  it('models and make names may contain spaces', async () => {
    await assertSucceeds(createExternal({ model: '318 I', modelKey: '318i' }));
    await assertSucceeds(createExternal({ model: 'LAND CRUISER', modelKey: 'landcruiser' }));
    await assertSucceeds(createExternal({ model: 'C 200', modelKey: 'c200' }));
    await assertSucceeds(
      createExternal({
        make: 'other',
        makeOther: 'GREAT WALL MOTOR',
        makeOtherKey: 'greatwallmotor',
      }),
    );
  });

  it('the model must be English, not empty, and not too long', async () => {
    await assertFails(createExternal({ model: '' }));
    await assertFails(createExternal({ model: 'كورولا' }));
    await assertFails(createExternal({ model: 'A'.repeat(41) }));
    await assertFails(createExternal({ modelKey: '' }));
  });
});

describe('years and dates', () => {
  it('the manufacturing year runs from 1950 to next year', async () => {
    await assertSucceeds(createExternal({ year: 1950, entryYear: 1950 }));
    await assertSucceeds(createExternal({ year: THIS_YEAR + 1, entryYear: THIS_YEAR }));
    await assertFails(createExternal({ year: 1949, entryYear: 1950 }));
    await assertFails(createExternal({ year: THIS_YEAR + 2, entryYear: THIS_YEAR }));
    await assertFails(createExternal({ year: 2019.5 }));
  });

  it('a new import needs an entry year, at least the manufacturing year minus one', async () => {
    await assertSucceeds(createExternal({ year: 2019, entryYear: 2018 }));
    await assertFails(createExternal({ year: 2019, entryYear: 2017 }));
    await assertFails(createExternal({ year: 2019, entryYear: THIS_YEAR + 1 }));
    await assertFails(createExternal({ entryYear: null }));
  });

  it('an already registered car needs a last registration date, never an entry year', async () => {
    await assertSucceeds(
      createExternal({
        registrationStatus: 'alreadyRegistered',
        entryYear: null,
        lastRegistrationDate: utcDate('2022-03-01T10:00:00Z'),
      }),
    );
    await assertFails(
      createExternal({ registrationStatus: 'alreadyRegistered', entryYear: null }),
    );
    await assertFails(
      createExternal({
        registrationStatus: 'alreadyRegistered',
        entryYear: 2020,
        lastRegistrationDate: utcDate('2022-03-01T10:00:00Z'),
      }),
    );
  });

  it('a new import cannot also have a last registration date', async () => {
    await assertFails(
      createExternal({ lastRegistrationDate: utcDate('2022-03-01T10:00:00Z') }),
    );
  });

  it('the last registration year must be at least the manufacturing year minus one', async () => {
    await assertSucceeds(
      createExternal({
        year: 2019,
        registrationStatus: 'alreadyRegistered',
        entryYear: null,
        lastRegistrationDate: utcDate('2018-06-01T10:00:00Z'),
      }),
    );
    await assertFails(
      createExternal({
        year: 2019,
        registrationStatus: 'alreadyRegistered',
        entryYear: null,
        lastRegistrationDate: utcDate('2017-12-31T10:00:00Z'),
      }),
    );
  });

  it('dates cannot be in the future', async () => {
    await assertFails(createExternal({ dateRegistered: hoursFromNow(72) }));
    await assertFails(
      createExternal({
        registrationStatus: 'alreadyRegistered',
        entryYear: null,
        lastRegistrationDate: hoursFromNow(72),
      }),
    );
    await assertSucceeds(createExternal({ dateRegistered: hoursFromNow(6) }));
  });

  it('dates must be real timestamps', async () => {
    await assertFails(createExternal({ dateRegistered: '2026-12-14' }));
  });
});

describe('price', () => {
  it('accepts whole dollars from 1 to 1,000,000', async () => {
    await assertSucceeds(createExternal({ priceUsd: 1 }));
    await assertSucceeds(createExternal({ priceUsd: 1000000 }));
  });

  it('refuses zero, negative, decimal and too-large prices', async () => {
    await assertFails(createExternal({ priceUsd: 0 }));
    await assertFails(createExternal({ priceUsd: -500 }));
    await assertFails(createExternal({ priceUsd: 12500.5 }));
    await assertFails(createExternal({ priceUsd: 1000001 }));
    await assertFails(createExternal({ priceUsd: '12500' }));
  });
});

describe('correcting a record', () => {
  it('staff can correct the car details and price', async () => {
    await assertSucceeds(correct({ priceUsd: 13000, model: 'CAMRY', modelKey: 'camry' }));
  });

  it('corrections must use server time and stay valid', async () => {
    await assertFails(
      updateDoc(doc(staffDb(), 'priceRecords', 'saved-1'), {
        priceUsd: 13000,
        updatedAt: Timestamp.now(),
      }),
    );
    await assertFails(correct({ priceUsd: 0 }));
    await assertFails(correct({ make: 'other' }));
  });

  it('cannot change the source, the transaction, or who created it and when', async () => {
    await assertFails(correct({ source: 'office' }));
    await assertFails(correct({ transactionId: 'car-registration-tx' }));
    await assertFails(correct({ createdBy: OTHER_STAFF_UID }));
    await assertFails(correct({ createdAt: serverTimestamp() }));
  });

  it('cannot add personal data in a correction', async () => {
    await assertFails(correct({ clientName: 'Test User 1' }));
  });
});

describe('everything else stays denied', () => {
  it('transactions still cannot be deleted', async () => {
    await assertFails(deleteDoc(doc(staffDb(), 'transactions', 'car-registration-tx')));
  });
});
