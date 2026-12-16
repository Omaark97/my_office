import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../transactions/domain/document_category.dart';
import '../../transactions/presentation/transaction_providers.dart';
import '../data/category_feed.dart';
import '../data/firestore_standalone_document_repository.dart';
import '../data/standalone_document_repository.dart';
import '../domain/category_document.dart';
import '../domain/standalone_document.dart';

final standaloneDocumentRepositoryProvider =
    Provider<StandaloneDocumentRepository>(
      (ref) => FirestoreStandaloneDocumentRepository(),
    );

final standaloneDocumentProvider = FutureProvider.autoDispose
    .family<StandaloneDocument?, String>(
      (ref, id) => ref.watch(standaloneDocumentRepositoryProvider).get(id),
    );

class CategoryResults {
  const CategoryResults({
    required this.documents,
    required this.hasMore,
    this.isLoadingMore = false,
    this.loadMoreFailed = false,
  });

  final List<CategoryDocument> documents;
  final bool hasMore;
  final bool isLoadingMore;
  final bool loadMoreFailed;
}

final categoryDocumentsProvider = AsyncNotifierProvider.autoDispose
    .family<CategoryDocumentsNotifier, CategoryResults, DocumentCategory>(
      CategoryDocumentsNotifier.new,
    );

class CategoryDocumentsNotifier extends AsyncNotifier<CategoryResults> {
  CategoryDocumentsNotifier(this.category);

  final DocumentCategory category;
  late CategoryFeed _feed;

  @override
  Future<CategoryResults> build() async {
    _feed = CategoryFeed(
      category: category,
      transactions: ref.watch(transactionRepositoryProvider),
      standalone: ref.watch(standaloneDocumentRepositoryProvider),
    );
    final documents = await _feed.nextPage();
    return CategoryResults(documents: documents, hasMore: _feed.hasMore);
  }

  bool _stillShowing(CategoryResults results) =>
      ref.mounted && !state.isLoading && identical(state.value, results);

  Future<void> loadMore() async {
    final current = state.value;
    if (current == null || !current.hasMore || current.isLoadingMore) return;
    final loading = CategoryResults(
      documents: current.documents,
      hasMore: true,
      isLoadingMore: true,
    );
    state = AsyncData(loading);
    final feed = _feed;
    try {
      final more = await feed.nextPage();
      if (!_stillShowing(loading) || !identical(feed, _feed)) return;
      state = AsyncData(
        CategoryResults(
          documents: [...current.documents, ...more],
          hasMore: feed.hasMore,
        ),
      );
    } catch (_) {
      if (!_stillShowing(loading)) return;
      state = AsyncData(
        CategoryResults(
          documents: current.documents,
          hasMore: true,
          loadMoreFailed: true,
        ),
      );
    }
  }
}
