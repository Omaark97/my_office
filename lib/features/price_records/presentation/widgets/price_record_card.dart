import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/routes.dart';
import '../price_formatting.dart';
import '../price_record_providers.dart';

class PriceRecordCard extends ConsumerWidget {
  const PriceRecordCard({super.key, required this.transactionId});

  final String transactionId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final record = ref.watch(priceRecordProvider(transactionId));

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'PRICE RECORD',
            style: TextStyle(
              fontSize: 12,
              color: Colors.grey,
              letterSpacing: 1.2,
            ),
          ),
          const SizedBox(height: 12),
          record.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (error, stackTrace) => Text(
              'Could not load the price record',
              style: TextStyle(color: Colors.grey.shade600),
            ),
            data: (record) => record == null
                ? SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: () => context.push(
                        AppRoutes.officePriceRecord(transactionId),
                      ),
                      icon: const Icon(Icons.add, color: Colors.teal),
                      label: const Text('Add price record'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.teal,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        side: BorderSide(color: Colors.teal.shade100),
                      ),
                    ),
                  )
                : Row(
                    children: [
                      const Icon(Icons.sell_outlined, color: Colors.teal),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              priceRecordTitle(record),
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              priceRecordSubtitle(record),
                              style: TextStyle(
                                fontSize: 12,
                                color: Colors.grey.shade600,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        icon: Icon(
                          Icons.edit_outlined,
                          color: Colors.grey.shade600,
                        ),
                        tooltip: 'Edit price record',
                        onPressed: () =>
                            context.push(AppRoutes.editPriceRecord(record.id)),
                      ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}
