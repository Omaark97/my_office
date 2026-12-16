import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_office/features/documents/data/category_feed.dart';
import 'package:my_office/features/documents/presentation/category_providers.dart';
import 'package:my_office/features/transactions/domain/document_category.dart';
import 'package:my_office/features/transactions/presentation/transaction_providers.dart';

import '../category_test_data.dart';

void main() {
  ProviderContainer containerFor(CategoryTestData data) {
    final container = ProviderContainer.test(
      overrides: [
        transactionRepositoryProvider.overrideWithValue(data.transactions),
        standaloneDocumentRepositoryProvider.overrideWithValue(data.standalone),
      ],
    );
    container.listen(
      categoryDocumentsProvider(DocumentCategory.policeReport),
      (_, _) {},
    );
    return container;
  }

  test('loads the first page of a category', () async {
    final data = CategoryTestData();
    await data.addStandalone('Test User S1', 20);
    final container = containerFor(data);

    final results = await container.read(
      categoryDocumentsProvider(DocumentCategory.policeReport).future,
    );

    expect(results.documents.map((d) => d.clientName), [
      'Test User B',
      'Test User S1',
      'Test User A',
    ]);
    expect(results.hasMore, isFalse);
  });

  test('Load more adds the next page', () async {
    final data = CategoryTestData(documents: {});
    for (var i = 0; i < categoryPageSize + 3; i++) {
      await data.addStandalone('Test User $i', i);
    }
    final container = containerFor(data);
    final provider = categoryDocumentsProvider(DocumentCategory.policeReport);

    final first = await container.read(provider.future);
    expect(first.documents, hasLength(categoryPageSize));
    expect(first.hasMore, isTrue);

    await container.read(provider.notifier).loadMore();

    final all = container.read(provider).value!;
    expect(all.documents, hasLength(categoryPageSize + 3));
    expect(all.hasMore, isFalse);
  });
}
