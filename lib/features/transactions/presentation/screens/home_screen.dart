import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/routes.dart';
import '../../../auth/presentation/auth_providers.dart';
import '../../domain/document_category.dart';
import '../transaction_status_style.dart';
import '../load_error_message.dart';
import '../transaction_icons.dart';
import '../transaction_providers.dart';
import '../widgets/transaction_search_bar.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key, required this.title});
  final String title;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final transactions = ref.watch(transactionListProvider);
    final hasFilters = ref.watch(
      transactionSearchProvider.select((search) => search.hasFilters),
    );

    return Scaffold(
      appBar: AppBar(
        backgroundColor: const Color(0xFFF2F2F7),
        title: Text(title),
        actions: [
          IconButton(
            icon: const Icon(Icons.sell_outlined, color: Colors.teal),
            tooltip: 'Price records',
            onPressed: () => context.push(AppRoutes.priceRecords),
          ),
          IconButton(
            icon: const Icon(Icons.logout, color: Colors.teal),
            tooltip: 'Sign out',
            onPressed: () =>
                ref.read(authControllerProvider.notifier).signOut(),
          ),
        ],
      ),

      body: Column(
        mainAxisAlignment: MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const SizedBox(height: 20),

          const Padding(
            padding: EdgeInsets.only(left: 16),
            child: Text("Quick Access"),
          ),

          const SizedBox(height: 10),

          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 5),
            child: SizedBox(
              height: 120,
              child: ListView(
                scrollDirection: Axis.horizontal,
                children: <Widget>[
                  GestureDetector(
                    onTap: () {
                      context.push(
                        AppRoutes.categoryDocuments(
                          DocumentCategory.identification,
                        ),
                      );
                    },
                    child: Card(
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Container(
                        width: 100,
                        height: 100,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.badge, size: 32, color: Colors.teal),
                            const SizedBox(height: 8),
                            Text(
                              "Identification Documents",
                              style: TextStyle(fontSize: 12),
                              textAlign: TextAlign.center,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  GestureDetector(
                    onTap: () {
                      context.push(
                        AppRoutes.categoryDocuments(DocumentCategory.saleDeed),
                      );
                    },
                    child: Card(
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Container(
                        width: 100,
                        height: 100,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.description,
                              size: 32,
                              color: Colors.teal,
                            ),
                            const SizedBox(height: 8),
                            Text(
                              "Vehicle Sale Deeds",
                              style: TextStyle(fontSize: 12),
                              textAlign: TextAlign.center,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  GestureDetector(
                    onTap: () {
                      context.push(
                        AppRoutes.categoryDocuments(
                          DocumentCategory.salePowerOfAttorney,
                        ),
                      );
                    },
                    child: Card(
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Container(
                        width: 100,
                        height: 100,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.draw, size: 32, color: Colors.teal),
                            const SizedBox(height: 8),
                            Text(
                              "Sale Power of Attorney",
                              style: TextStyle(fontSize: 12),
                              textAlign: TextAlign.center,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  GestureDetector(
                    onTap: () {
                      context.push(
                        AppRoutes.categoryDocuments(
                          DocumentCategory.powerOfAttorney,
                        ),
                      );
                    },
                    child: Card(
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Container(
                        width: 100,
                        height: 100,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const SizedBox(height: 7),
                            Icon(Icons.gavel, size: 30, color: Colors.teal),
                            const SizedBox(height: 8),

                            Text(
                              "Special/General Power of Attorney",
                              style: TextStyle(fontSize: 11),
                              textAlign: TextAlign.center,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  GestureDetector(
                    onTap: () {
                      context.push(
                        AppRoutes.categoryDocuments(
                          DocumentCategory.policeReport,
                        ),
                      );
                    },
                    child: Card(
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Container(
                        width: 100,
                        height: 100,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.local_police,
                              size: 32,
                              color: Colors.teal,
                            ),
                            const SizedBox(height: 8),
                            Text(
                              "Police Reports",
                              style: TextStyle(fontSize: 12),
                              textAlign: TextAlign.center,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  GestureDetector(
                    onTap: () {
                      context.push(
                        AppRoutes.categoryDocuments(
                          DocumentCategory.inheritanceCertificate,
                        ),
                      );
                    },
                    child: Card(
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Container(
                        width: 100,
                        height: 100,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const SizedBox(height: 17),
                            Icon(
                              Icons.family_restroom,
                              size: 32,
                              color: Colors.teal,
                            ),
                            const SizedBox(height: 8),

                            Text(
                              "Inheritance Certificates",
                              style: TextStyle(fontSize: 12),
                              textAlign: TextAlign.center,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  GestureDetector(
                    onTap: () {
                      context.push(
                        AppRoutes.categoryDocuments(
                          DocumentCategory.lienRelease,
                        ),
                      );
                    },
                    child: Card(
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Container(
                        width: 100,
                        height: 100,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const SizedBox(height: 7),
                            Icon(Icons.lock_open, size: 32, color: Colors.teal),
                            const SizedBox(height: 8),

                            Text(
                              "Lien Release",
                              style: TextStyle(fontSize: 12),
                              textAlign: TextAlign.center,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  GestureDetector(
                    onTap: () {
                      context.push(
                        AppRoutes.categoryDocuments(
                          DocumentCategory.scrapCertificate,
                        ),
                      );
                    },
                    child: Card(
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Container(
                        width: 100,
                        height: 100,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const SizedBox(height: 8),
                            Icon(
                              Icons.delete_forever,
                              size: 32,
                              color: Colors.teal,
                            ),
                            const SizedBox(height: 8),

                            Text(
                              "Vehicle Scrap Certificate",
                              style: TextStyle(fontSize: 11),
                              textAlign: TextAlign.center,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),

                  GestureDetector(
                    onTap: () {
                      context.push(
                        AppRoutes.categoryDocuments(DocumentCategory.other),
                      );
                    },

                    child: Card(
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Container(
                        width: 100,
                        height: 100,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const SizedBox(height: 10),
                            Icon(
                              Icons.more_horiz,
                              size: 32,
                              color: Colors.teal,
                            ),
                            const SizedBox(height: 8),
                            Text(
                              "Other",
                              style: TextStyle(fontSize: 12),
                              textAlign: TextAlign.center,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 20),

          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 48),
            child: Row(
              children: [
                const Expanded(child: TransactionSearchField()),
                const SizedBox(width: 2),

                Tooltip(
                  message: 'Add transaction',
                  child: GestureDetector(
                    onTap: () => context.push(AppRoutes.newTransaction),
                    child: Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(Icons.add, color: Colors.teal),
                    ),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 8),
          const TransactionFilterBar(),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 23, vertical: 16),

              child: Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                ),

                child: transactions.when(
                  loading: () =>
                      const Center(child: CircularProgressIndicator()),
                  error: (error, stackTrace) => Center(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Text(
                        loadErrorMessage(
                          error,
                          fallback: 'Could not load transactions',
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ),
                  data: (results) =>
                      results.transactions.isEmpty && !results.hasMore
                      ? Center(
                          child: Text(
                            hasFilters
                                ? 'No matching transactions'
                                : 'No transactions yet',
                            style: TextStyle(color: Colors.grey.shade500),
                          ),
                        )
                      : ListView.builder(
                          keyboardDismissBehavior:
                              ScrollViewKeyboardDismissBehavior.onDrag,
                          itemCount:
                              results.transactions.length +
                              (results.hasMore ? 1 : 0),
                          itemBuilder: (context, index) {
                            if (index == results.transactions.length) {
                              return _LoadMoreRow(results: results);
                            }
                            final t = results.transactions[index];

                            return ListTile(
                              onTap: () {
                                context.push(AppRoutes.transaction(t.id));
                              },
                              leading: Icon(t.type.icon, color: Colors.teal),
                              title: Text(t.clientName),
                              subtitle: Text(statusLine(t)),
                              trailing: Icon(
                                t.status.icon,
                                color: t.status.iconColor,
                              ),
                            );
                          },
                        ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _LoadMoreRow extends ConsumerWidget {
  const _LoadMoreRow({required this.results});

  final TransactionResults results;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Center(
        child: results.isLoadingMore
            ? const SizedBox(
                width: 24,
                height: 24,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (results.loadMoreFailed)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: Text(
                        'Could not load more transactions',
                        style: TextStyle(color: Colors.grey.shade600),
                      ),
                    ),
                  TextButton(
                    onPressed: () =>
                        ref.read(transactionListProvider.notifier).loadMore(),
                    style: TextButton.styleFrom(foregroundColor: Colors.teal),
                    child: Text(
                      results.loadMoreFailed ? 'Try again' : 'Load more',
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}
