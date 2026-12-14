import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../transactions/domain/transaction_status.dart';
import '../../../transactions/presentation/load_error_message.dart';
import '../../../transactions/presentation/transaction_providers.dart';
import '../../domain/price_record_draft.dart';
import '../price_record_providers.dart';
import 'price_record_form_screen.dart';

class EditPriceRecordScreen extends ConsumerWidget {
  const EditPriceRecordScreen({super.key, required this.recordId});

  final String recordId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ref
        .watch(priceRecordProvider(recordId))
        .when(
          loading: () =>
              const _MessageScaffold(child: CircularProgressIndicator()),
          error: (error, stackTrace) => _MessageScaffold(
            child: Text(
              loadErrorMessage(error, fallback: 'Could not load the record'),
              textAlign: TextAlign.center,
            ),
          ),
          data: (record) => record == null
              ? const _MessageScaffold(child: Text('Price record not found'))
              : PriceRecordFormScreen(
                  key: ValueKey(record.id),
                  initial: record,
                ),
        );
  }
}

class OfficePriceRecordScreen extends ConsumerWidget {
  const OfficePriceRecordScreen({super.key, required this.transactionId});

  final String transactionId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ref
        .watch(transactionProvider(transactionId))
        .when(
          loading: () =>
              const _MessageScaffold(child: CircularProgressIndicator()),
          error: (error, stackTrace) => _MessageScaffold(
            child: Text(
              loadErrorMessage(
                error,
                fallback: 'Could not load the transaction',
              ),
              textAlign: TextAlign.center,
            ),
          ),
          data: (transaction) {
            if (transaction == null) {
              return const _MessageScaffold(
                child: Text('Transaction not found'),
              );
            }
            if (!isEligibleForPriceRecord(transaction.type) ||
                transaction.status != TransactionStatus.completed) {
              return const _MessageScaffold(
                child: Text(
                  'Only completed private car registrations and ownership '
                  'transfers get a price record.',
                  textAlign: TextAlign.center,
                ),
              );
            }
            return PriceRecordFormScreen(
              key: ValueKey('office-${transaction.id}'),
              transactionId: transaction.id,
              canSkip: true,
            );
          },
        );
  }
}

class _MessageScaffold extends StatelessWidget {
  const _MessageScaffold({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Price Record')),
      body: Center(
        child: Padding(padding: const EdgeInsets.all(16), child: child),
      ),
    );
  }
}
