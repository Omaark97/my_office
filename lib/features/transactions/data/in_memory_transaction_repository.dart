import '../domain/archive_file.dart';
import '../domain/document_category.dart';
import '../domain/new_document.dart';
import '../domain/transaction.dart';
import '../domain/transaction_document.dart';
import '../domain/transaction_document_page.dart';
import '../domain/transaction_draft.dart';
import '../domain/transaction_search.dart';
import '../domain/transaction_status.dart';
import '../domain/transaction_type.dart';
import 'transaction_repository.dart';

class InMemoryTransactionRepository implements TransactionRepository {
  InMemoryTransactionRepository({
    List<Transaction>? transactions,
    Map<String, List<TransactionDocument>>? documents,
    DateTime Function()? clock,
  }) : _transactions = List.of(transactions ?? _testTransactions()),
       _documents = Map.of(documents ?? _testDocuments()),
       _clock = clock ?? DateTime.now;

  final List<Transaction> _transactions;
  final Map<String, List<TransactionDocument>> _documents;
  final DateTime Function() _clock;
  int _documentIds = 0;

  @override
  Future<TransactionPage> searchTransactions(
    TransactionSearch search, {
    TransactionCursor? after,
  }) async {
    final matching = _transactions.where(search.matches).toList()
      ..sort(_newestReceivedFirst);
    final start = after == null
        ? 0
        : matching.indexWhere((t) => _isAfter(t, after));
    final remaining = start < 0 ? <Transaction>[] : matching.sublist(start);
    final page = remaining.take(transactionPageSize).toList();
    final hasMore = remaining.length > transactionPageSize;
    return TransactionPage(
      transactions: List.unmodifiable(page),
      next: hasMore
          ? TransactionCursor(
              dateReceived: page.last.dateReceived,
              id: page.last.id,
            )
          : null,
    );
  }

  static bool _isAfter(Transaction transaction, TransactionCursor cursor) {
    final byDate = transaction.dateReceived.compareTo(cursor.dateReceived);
    return byDate < 0 ||
        (byDate == 0 && transaction.id.compareTo(cursor.id) < 0);
  }

  @override
  Future<Transaction?> getTransaction(String id) async {
    return _transactions.where((t) => t.id == id).firstOrNull;
  }

  @override
  Future<List<TransactionDocument>> getDocuments(String transactionId) async {
    return List.unmodifiable(_documents[transactionId] ?? const []);
  }

  @override
  Future<TransactionDocumentPage> documentsInCategory(
    DocumentCategory category, {
    required int limit,
    DocumentCursor? after,
  }) async {
    final matching = [
      for (final entry in _documents.entries)
        for (final document in entry.value)
          if (document.category == category)
            TransactionDocumentEntry(
              transactionId: entry.key,
              document: document,
            ),
    ]..sort(_newestUploadedFirst);
    final start = after == null
        ? 0
        : matching.indexWhere((entry) => entry.path == after.path) + 1;
    final remaining = matching.sublist(start);
    final page = remaining.take(limit).toList();
    return TransactionDocumentPage(
      entries: page,
      next: remaining.length > limit
          ? DocumentCursor(
              uploadedAt: page.last.document.uploadedAt,
              path: page.last.path,
            )
          : null,
    );
  }

  static int _newestUploadedFirst(
    TransactionDocumentEntry a,
    TransactionDocumentEntry b,
  ) {
    final byDate = b.document.uploadedAt.compareTo(a.document.uploadedAt);
    return byDate != 0 ? byDate : b.path.compareTo(a.path);
  }

  @override
  String newDocumentId(String transactionId) {
    _documentIds++;
    return 'new-doc-$_documentIds';
  }

  @override
  Future<void> addDocument(
    String transactionId,
    String documentId,
    NewDocument document, {
    required String uploadedBy,
  }) async {
    final existing = _documents[transactionId] ?? const <TransactionDocument>[];
    _documents[transactionId] = [
      ...existing,
      TransactionDocument(
        id: documentId,
        name: document.name,
        mimeType: document.mimeType,
        sizeBytes: document.sizeBytes,
        category: document.category,
        uploadedAt: _clock().toUtc(),
        uploadedBy: uploadedBy,
        storagePath: document.storagePath,
      ),
    ];
  }

  @override
  Future<String> createTransaction(
    TransactionDraft draft, {
    required String createdBy,
  }) async {
    final now = _clock().toUtc();
    final id = 'new-${_transactions.length + 1}';
    _transactions.add(
      Transaction(
        id: id,
        type: draft.type,
        clientName: draft.clientName,
        clientPhone: draft.clientPhone,
        status: TransactionStatus.pending,
        dateReceived: draft.dateReceived,
        createdBy: createdBy,
        createdAt: now,
        updatedAt: now,
      ),
    );
    return id;
  }

  @override
  Future<void> updateDetails(String id, TransactionDraft draft) async {
    final index = _indexOf(id);
    final current = _transactions[index];
    _transactions[index] = Transaction(
      id: current.id,
      type: draft.type,
      clientName: draft.clientName,
      clientPhone: draft.clientPhone,
      customerId: current.customerId,
      status: current.status,
      dateReceived: draft.dateReceived,
      dateCompleted: current.dateCompleted,
      createdBy: current.createdBy,
      createdAt: current.createdAt,
      updatedAt: _clock().toUtc(),
    );
  }

  @override
  Future<void> updateStatus(String id, TransactionStatus status) async {
    final index = _indexOf(id);
    final now = _clock().toUtc();
    _transactions[index] = _transactions[index].copyWith(
      status: status,
      dateCompleted: status == TransactionStatus.completed ? now : null,
      updatedAt: now,
    );
  }

  int _indexOf(String id) {
    final index = _transactions.indexWhere((t) => t.id == id);
    if (index == -1) {
      throw StateError('No transaction with id "$id"');
    }
    return index;
  }
}

int _newestReceivedFirst(Transaction a, Transaction b) {
  final byDate = b.dateReceived.compareTo(a.dateReceived);
  return byDate != 0 ? byDate : b.id.compareTo(a.id);
}

const _staffUid = 'test-staff-uid';

DateTime _day(int year, int month, int day) =>
    DateTime.utc(year, month, day, 12);

int _megabytes(double mb) => (mb * 1024 * 1024).round();

List<Transaction> _testTransactions() {
  return [
    Transaction(
      id: 'test-1',
      type: TransactionType.publicTaxiRegistration,
      clientName: 'Test User 1',
      status: TransactionStatus.completed,
      dateReceived: _day(2024, 5, 15),
      dateCompleted: _day(2024, 5, 15),
      createdBy: _staffUid,
      createdAt: _day(2024, 5, 15),
      updatedAt: _day(2024, 5, 15),
    ),
    Transaction(
      id: 'test-2',
      type: TransactionType.licenseRenewal,
      clientName: 'Test User 2',
      status: TransactionStatus.pending,
      dateReceived: _day(2024, 6, 1),
      createdBy: _staffUid,
      createdAt: _day(2024, 6, 1),
      updatedAt: _day(2024, 6, 1),
    ),
    Transaction(
      id: 'test-3',
      type: TransactionType.lienRelease,
      clientName: 'Test User 3',
      status: TransactionStatus.completed,
      dateReceived: _day(2024, 4, 15),
      dateCompleted: _day(2024, 4, 20),
      createdBy: _staffUid,
      createdAt: _day(2024, 4, 15),
      updatedAt: _day(2024, 4, 20),
    ),
    Transaction(
      id: 'test-4',
      type: TransactionType.privateCarOwnershipTransfer,
      clientName: 'Test User 4',
      status: TransactionStatus.pending,
      dateReceived: _day(2024, 5, 30),
      createdBy: _staffUid,
      createdAt: _day(2024, 5, 30),
      updatedAt: _day(2024, 5, 30),
    ),
    Transaction(
      id: 'test-5',
      type: TransactionType.publicTaxiRegistration,
      clientName: 'Test User 5',
      status: TransactionStatus.pending,
      dateReceived: _day(2024, 5, 30),
      createdBy: _staffUid,
      createdAt: _day(2024, 5, 30),
      updatedAt: _day(2024, 5, 30),
    ),
  ];
}

TransactionDocument _testDocument({
  required String transactionId,
  required String id,
  required String name,
  required double megabytes,
  required DocumentCategory category,
  required DateTime uploadedAt,
}) {
  final isPdf = name.endsWith('.pdf');
  return TransactionDocument(
    id: id,
    name: name,
    mimeType: isPdf ? 'application/pdf' : 'image/jpeg',
    sizeBytes: _megabytes(megabytes),
    category: category,
    uploadedAt: uploadedAt,
    uploadedBy: _staffUid,
    storagePath:
        'transactions/$transactionId/documents/$id.${isPdf ? 'pdf' : 'jpg'}',
  );
}

Map<String, List<TransactionDocument>> _testDocuments() {
  return {
    'test-1': [
      _testDocument(
        transactionId: 'test-1',
        id: 'doc-1',
        name: 'ID_Front.jpg',
        megabytes: 1.2,
        category: DocumentCategory.identification,
        uploadedAt: _day(2024, 5, 15),
      ),
      _testDocument(
        transactionId: 'test-1',
        id: 'doc-2',
        name: 'Taxi_License.pdf',
        megabytes: 2.5,
        category: DocumentCategory.other,
        uploadedAt: _day(2024, 5, 15),
      ),
      _testDocument(
        transactionId: 'test-1',
        id: 'doc-3',
        name: 'Sale_Deed.pdf',
        megabytes: 3.1,
        category: DocumentCategory.saleDeed,
        uploadedAt: _day(2024, 5, 15),
      ),
    ],
    'test-2': [
      _testDocument(
        transactionId: 'test-2',
        id: 'doc-4',
        name: 'Current_License.jpg',
        megabytes: 1.2,
        category: DocumentCategory.identification,
        uploadedAt: _day(2024, 6, 1),
      ),
      _testDocument(
        transactionId: 'test-2',
        id: 'doc-5',
        name: 'Proof_of_Residency.pdf',
        megabytes: 2.8,
        category: DocumentCategory.other,
        uploadedAt: _day(2024, 6, 1),
      ),
    ],
    'test-3': [
      _testDocument(
        transactionId: 'test-3',
        id: 'doc-6',
        name: 'Bank_Release_Letter.pdf',
        megabytes: 0.8,
        category: DocumentCategory.lienRelease,
        uploadedAt: _day(2024, 4, 15),
      ),
    ],
    'test-4': [
      _testDocument(
        transactionId: 'test-4',
        id: 'doc-7',
        name: 'Buyer_ID.jpg',
        megabytes: 1.4,
        category: DocumentCategory.identification,
        uploadedAt: _day(2024, 5, 30),
      ),
      _testDocument(
        transactionId: 'test-4',
        id: 'doc-8',
        name: 'Seller_ID.jpg',
        megabytes: 1.3,
        category: DocumentCategory.identification,
        uploadedAt: _day(2024, 5, 30),
      ),
      _testDocument(
        transactionId: 'test-4',
        id: 'doc-9',
        name: 'Notary_POA.pdf',
        megabytes: 2.2,
        category: DocumentCategory.salePowerOfAttorney,
        uploadedAt: _day(2024, 5, 30),
      ),
      _testDocument(
        transactionId: 'test-4',
        id: 'doc-10',
        name: 'Vehicle_Registration.pdf',
        megabytes: 1.8,
        category: DocumentCategory.other,
        uploadedAt: _day(2024, 5, 30),
      ),
    ],
  };
}
