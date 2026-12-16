import '../../transactions/data/transaction_repository.dart';
import '../../transactions/domain/archive_file.dart';
import '../../transactions/domain/document_category.dart';
import '../../transactions/domain/transaction_document_page.dart';
import '../domain/category_document.dart';
import '../domain/standalone_document.dart';
import 'standalone_document_repository.dart';

const categoryPageSize = 50;

class CategoryFeed {
  CategoryFeed({
    required this.category,
    required TransactionRepository transactions,
    required StandaloneDocumentRepository standalone,
    this.pageSize = categoryPageSize,
  }) : _transactions = transactions,
       _standalone = standalone;

  final DocumentCategory category;
  final int pageSize;
  final TransactionRepository _transactions;
  final StandaloneDocumentRepository _standalone;

  final _transactionBuffer = <TransactionDocumentEntry>[];
  final _standaloneBuffer = <StandaloneDocument>[];
  DocumentCursor? _transactionCursor;
  DocumentCursor? _standaloneCursor;
  bool _transactionsDone = false;
  bool _standaloneDone = false;
  final _clientNames = <String, String>{};

  bool get hasMore =>
      _transactionBuffer.isNotEmpty ||
      _standaloneBuffer.isNotEmpty ||
      !_transactionsDone ||
      !_standaloneDone;

  Future<List<CategoryDocument>> nextPage() async {
    await Future.wait([_fillTransactions(), _fillStandalone()]);

    final taken = <Object>[];
    var fromTransactions = 0;
    var fromStandalone = 0;
    while (taken.length < pageSize &&
        (fromTransactions < _transactionBuffer.length ||
            fromStandalone < _standaloneBuffer.length)) {
      final takeTransaction =
          fromStandalone >= _standaloneBuffer.length ||
          (fromTransactions < _transactionBuffer.length &&
              !_transactionBuffer[fromTransactions].document.uploadedAt
                  .isBefore(_standaloneBuffer[fromStandalone].uploadedAt));
      taken.add(
        takeTransaction
            ? _transactionBuffer[fromTransactions++]
            : _standaloneBuffer[fromStandalone++],
      );
    }

    await _loadClientNames({
      for (final item in taken)
        if (item is TransactionDocumentEntry) item.transactionId,
    });
    _transactionBuffer.removeRange(0, fromTransactions);
    _standaloneBuffer.removeRange(0, fromStandalone);

    return [
      for (final item in taken)
        if (item is TransactionDocumentEntry)
          CategoryDocument.ofTransaction(
            transactionId: item.transactionId,
            document: item.document,
            clientName: _clientNames[item.transactionId] ?? '',
          )
        else
          CategoryDocument.standalone(item as StandaloneDocument),
    ];
  }

  Future<void> _fillTransactions() async {
    while (!_transactionsDone && _transactionBuffer.length < pageSize) {
      final page = await _transactions.documentsInCategory(
        category,
        limit: pageSize,
        after: _transactionCursor,
      );
      _transactionBuffer.addAll(page.entries);
      _transactionCursor = page.next;
      _transactionsDone = page.next == null;
    }
  }

  Future<void> _fillStandalone() async {
    while (!_standaloneDone && _standaloneBuffer.length < pageSize) {
      final page = await _standalone.byCategory(
        category,
        limit: pageSize,
        after: _standaloneCursor,
      );
      _standaloneBuffer.addAll(page.documents);
      _standaloneCursor = page.next;
      _standaloneDone = page.next == null;
    }
  }

  Future<void> _loadClientNames(Set<String> transactionIds) async {
    final missing = transactionIds.where((id) => !_clientNames.containsKey(id));
    final transactions = await Future.wait(
      missing.map(_transactions.getTransaction),
    );
    for (final transaction in transactions) {
      if (transaction != null) {
        _clientNames[transaction.id] = transaction.clientName;
      }
    }
  }
}
