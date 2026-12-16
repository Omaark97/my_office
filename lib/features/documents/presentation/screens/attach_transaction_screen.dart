import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../transactions/domain/transaction_status.dart';
import '../../../transactions/presentation/load_error_message.dart';
import '../../../transactions/presentation/transaction_icons.dart';
import '../../../transactions/presentation/transaction_providers.dart';
import '../../../transactions/presentation/transaction_status_style.dart';
import '../../../transactions/presentation/widgets/transaction_search_bar.dart';

const _scope = TransactionListScope.attachPicker;

class AttachTransactionScreen extends ConsumerWidget {
  const AttachTransactionScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final results = ref.watch(transactionListFamily(_scope));

    return Scaffold(
      appBar: AppBar(title: const Text('Attach to Transaction')),
      body: Column(
        children: [
          const SizedBox(height: 12),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 23),
            child: TransactionSearchField(scope: _scope),
          ),
          const SizedBox(height: 8),
          const TransactionFilterBar(scope: _scope),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(23, 8, 23, 16),
              child: Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: results.when(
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
                            'No matching transactions',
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
                              return Center(
                                child: TextButton(
                                  onPressed: results.isLoadingMore
                                      ? null
                                      : () => ref
                                            .read(
                                              transactionListFamily(
                                                _scope,
                                              ).notifier,
                                            )
                                            .loadMore(),
                                  style: TextButton.styleFrom(
                                    foregroundColor: Colors.teal,
                                  ),
                                  child: Text(
                                    results.loadMoreFailed
                                        ? 'Try again'
                                        : 'Load more',
                                  ),
                                ),
                              );
                            }
                            final transaction = results.transactions[index];
                            final cancelled =
                                transaction.status ==
                                TransactionStatus.cancelled;
                            return ListTile(
                              enabled: !cancelled,
                              leading: Icon(
                                transaction.type.icon,
                                color: cancelled ? Colors.grey : Colors.teal,
                              ),
                              title: Text(transaction.clientName),
                              subtitle: Text(
                                cancelled
                                    ? '${statusLine(transaction)} • '
                                          'cannot receive documents'
                                    : statusLine(transaction),
                              ),
                              trailing: Icon(
                                transaction.status.icon,
                                color: transaction.status.iconColor,
                              ),
                              onTap: () => context.pop(transaction),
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
