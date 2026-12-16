# My Office — Document Archive Mobile App

A Flutter mobile app to digitize document management for a real business — a notary office handling vehicle ownership transfers and authorizations. Built to replace paper-based document tracking with searchable digital archives.

> **🚧 Status:** Active development. Frontend in progress. Backend integration with Firebase coming next.

---

## The Problem

My family runs a notary services office that handles dozens of vehicle ownership transfers, sale deeds, and authorization documents every week. All paperwork is currently tracked on paper, making it hard to:

- Find past transactions quickly
- Verify document status (pending vs. completed)
- Securely store and back up sensitive legal paperwork

**This app aims to solve that.**

---

## Tech Stack

- **Framework:** Flutter (Dart)
- **Planned Backend:** Firebase Auth + Firestore + Firebase Storage
- **Document Scanning:** `cunning_document_scanner` package (planned)
- **Design References:** Real-world UI patterns from Dribbble and Mobbin

---

## Features

### ✅ Built so far
- Home screen with horizontal scrollable Quick Access cards (Identification Documents, Vehicle Sale Deeds, Sale Power of Attorney, Special Power of Attorney)
- Searchable transaction list with status indicators (completed / pending)
- Search by client name (any word, Arabic or English), type, status and date received
- Quick Access category screens with standalone documents that can be attached to a transaction
- Clean Material Design UI built with custom widgets

### 🛠️ Coming next
- [x] Firebase Authentication (Admin login)
- [ ] Firestore integration for transaction data
- [ ] Document scanning via camera
- [ ] Firebase Storage for scanned documents and PDFs
- [x] Transaction details screen
- [ ] Filter by document type

---

## Screenshots

> *Coming soon as more screens are built.*

---

## Why I'm Building This

I'm a CS graduate learning Flutter, and I wanted my first mobile app to solve a real problem rather than be another todo list. Building this app teaches me:

- Flutter widget composition and layout
- State management patterns
- Firebase backend integration
- Mobile UI/UX from real-world design references
- Working with cameras, file uploads, and cloud storage

Progress is iterative — small commits, daily improvements.

---

## Development Setup

### Requirements

- Flutter **3.41.9** (the same version CI uses, see `.github/workflows/ci.yml`)
- Xcode and CocoaPods (iOS only; the app targets iOS 15+)
- For the Firestore rules tests and deploying rules: Node **24.12+** and Java **21**

### Firebase (one-time)

The Firebase config file is **not** in this repository. Each developer adds their own copy locally.

1. In the [Firebase console](https://console.firebase.google.com), create a project. The free **Spark** plan is enough for login and Firestore.
2. Add an **iOS app** with the bundle ID `com.omarkhaled.myoffice` and download `GoogleService-Info.plist`.
3. Copy it to `ios/Runner/GoogleService-Info.plist`, open `ios/Runner.xcworkspace` in Xcode and drag the file into the `Runner` group (target **Runner** checked).
   - The file is git-ignored. Never commit it.
4. **Authentication → Sign-in method:** enable **Email/Password**.
5. **Authentication → Users → Add user:** create the staff accounts. The app has no sign-up screen.
   - To reset a password, use the user's menu in the same list.

### Data location

Firestore and Storage both use **`europe-west1` (Belgium)**. The location is permanent once a database or bucket is created, so pick it when creating them:

- Firestore database: when Firestore is added.
- Storage bucket: when document uploads are added.

### Firestore (one-time)

1. **Firestore Database → Create database:** Standard edition, location **`europe-west1`**, start in **production mode**.
2. **Add yourself to the staff list.** Only accounts on this list can read or write transactions.
   1. In **Authentication → Users**, copy your **User UID**.
   2. In **Firestore**, start a collection named `staff`, with a document whose **Document ID is your UID** and one field `email` (string) with your email.
3. **Deploy the security rules and indexes** from the project root:

   ```bash
   (cd rules_test && npm ci)
   rules_test/node_modules/.bin/firebase login
   rules_test/node_modules/.bin/firebase deploy --only firestore --project YOUR_PROJECT_ID
   ```

   Your project ID is shown in the Firebase console under **Project settings**.

#### Optional: a fake transaction for testing

Until the app can add transactions, you can add one by hand in **Firestore → transactions → Add document** (auto ID). Use fake names only.

| Field | Type | Example |
|---|---|---|
| `type` | string | `lienRelease` |
| `clientName` | string | `Test User 1` |
| `clientNameLower` | string | `test user 1` |
| `clientNameWords` | array | leave it out, then run the name words script below |
| `clientPhone` | null | |
| `customerId` | null | |
| `status` | string | `pending` |
| `dateReceived` | timestamp | any date |
| `dateCompleted` | null | |
| `createdBy` | string | your User UID |
| `createdAt` | timestamp | now |
| `updatedAt` | timestamp | now |

### Security rules tests

The rules in `firestore.rules` and `storage.rules` are tested against the local Firestore and Storage emulators. The tests use a `demo-` project, so they never touch the real database or files.

```bash
cd rules_test
npm ci
npm run test:emulator
```

### Storage: Blaze plan and budget alert

Cloud Storage requires the pay-as-you-go **Blaze** plan. Before creating the Storage bucket:

1. Upgrade the project to **Blaze**.
2. In Google Cloud **Billing → Budgets & alerts**, create a **$5/month** budget with email alerts.

Budget alerts only send notifications. They do **not** stop charges.

### Storage (one-time)

1. **Storage → Get started:** create the default bucket in **`europe-west1`**, in **production mode**.
2. **Deploy the Storage rules** from the project root:

   ```bash
   rules_test/node_modules/.bin/firebase deploy --only storage --project YOUR_PROJECT_ID
   ```

   The Storage rules check the staff list in Firestore. On the first deploy, the CLI asks to let Storage read Firestore: answer **yes**, or uploads and downloads are refused.

Uploaded photos are converted to JPEG at archive quality (longest side 3,500 px, quality 90) so they print well. Every file is limited to 10 MB. Files can be added but never changed or deleted.

**Share / Print** sends a document through the iOS share sheet for Print (AirPrint), AirDrop or Save to Files. Images are shared as a one-page A4 PDF with the original image inside, so they never offer Save to Photos or iCloud Shared Albums; Save to Photos, Copy and Assign to Contact are also hidden. The temporary copy made for sharing is deleted when the share sheet closes.

### Category screens and standalone documents

Each Quick Access card opens a screen listing every document of that category, newest first, 50 at a time. It shows documents added to transactions and **standalone documents** together, with the client name and date. Files are only downloaded when one is opened.

- **Scan / Add** on a category screen adds standalone documents: scan, photo, photos or PDF, then the client name (required) and an optional note. Each page becomes its own document. They are stored in `standaloneDocuments` in Firestore and in the `standaloneDocuments/` folder in Storage, with the same file rules as transaction documents (JPEG/PNG/PDF, 10 MB, archive quality).
- Standalone documents are never deleted. Only the client name, note and category can be corrected (who and when is recorded); the file and its attachment never change.
- **Attach to transaction** links a standalone document once to a pending or completed transaction. It then also appears on that transaction's page, marked "Added separately".

The category screens need the indexes in `firestore.indexes.json` and the updated rules. After merging, deploy Firestore and Storage together:

```bash
rules_test/node_modules/.bin/firebase deploy --only firestore,storage --project YOUR_PROJECT_ID
```

### Price records

Price records (`priceRecords` in Firestore) collect registration prices of private cars for a future price model. They hold **no personal data**: only the car (make, model, manufacturing year, cylinders, body type, full option), its registration status and dates, the price in USD, and whether it came from an office transaction or an external car.

- Completing a Private Car Registration or Private Car Ownership Transfer opens the price form. It can be skipped and added later from the transaction page.
- The tag icon on the home screen opens the list, where external cars can be added and any record corrected or deleted.
- The security rules check every field; after changing `firestore.rules`, deploy them with `firebase deploy --only firestore:rules`.

### Search

The home search finds a client by the beginning of **any word** of the name, so "مصطفى" finds "أحمد مصطفى" and "khat" finds "El Khatib". Arabic spelling differences (أ/إ/آ, ة/ه, ى/ي, tashkeel) are ignored, and words are also found without a leading "ال", "El" or "Al" ("خطيب" finds "الخطيب").

Each transaction stores these word beginnings in `clientNameWords`. The type, status and date filters work together with the name. Results come 50 at a time with **Load more**.

The searches need the indexes in `firestore.indexes.json`. Deploy them with the rules:

```bash
rules_test/node_modules/.bin/firebase deploy --only firestore --project YOUR_PROJECT_ID
```

New indexes take a few minutes to build. Until then, a search can fail with an index error.

#### One-time: add name words to existing transactions

Transactions saved before search existed have no `clientNameWords`, so they don't show up in name searches. The app can't add them to completed or cancelled transactions, because the rules lock those. A one-time script does it with the Firebase Admin SDK from your Mac. The Admin SDK skips the security rules, so the rules stay strict. The script only adds `clientNameWords` and changes nothing else, not even `updatedAt`.

1. Deploy the rules and indexes (above) and install the new app version first.
2. Create a temporary key: **Project settings → Service accounts → Generate new private key**. Save it **outside this repository**, for example `~/firebase-keys/my-office-admin.json`. Never commit it (key files are also git-ignored).
3. Install and do a dry run. It lists the transaction ids that need words and writes nothing:

   ```bash
   cd tool/migrate_client_name_words
   npm ci
   export GOOGLE_APPLICATION_CREDENTIALS="$HOME/firebase-keys/my-office-admin.json"
   npm run migrate -- --project YOUR_PROJECT_ID
   ```

4. Write the words, then run the dry run once more. It should report `Need clientNameWords: 0`:

   ```bash
   npm run migrate -- --project YOUR_PROJECT_ID --write
   npm run migrate -- --project YOUR_PROJECT_ID
   ```

5. Delete the key: remove the file, run `unset GOOGLE_APPLICATION_CREDENTIALS`, and in **Google Cloud console → IAM & Admin → Service accounts → firebase-adminsdk → Keys**, delete the key.

The script is safe to run again; it skips transactions that already have the right words. `client_name_words.mjs` is a copy of the app's Dart function, and both are tested against the same cases in `client_name_words_cases.json`.

### Run

```bash
flutter pub get
flutter run --release
flutter test
```

---

## Author

**Omar Khaled** — Computer Science graduate from Beirut Arab University.

- 🔗 [LinkedIn](https://www.linkedin.com/in/omar-khaled-b2b351311)
- 💻 [GitHub](https://github.com/Omaark97)