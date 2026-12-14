import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/routes.dart';
import '../../../transactions/presentation/load_error_message.dart';
import '../price_formatting.dart';
import '../price_record_providers.dart';

class PriceRecordListScreen extends ConsumerWidget {
  const PriceRecordListScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final records = ref.watch(priceRecordListProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Price Records'),
        actions: [
          IconButton(
            icon: const Icon(Icons.add, color: Colors.teal),
            tooltip: 'Add price record',
            onPressed: () => context.push(AppRoutes.newPriceRecord),
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
          ),
          child: records.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (error, stackTrace) => Center(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  loadErrorMessage(
                    error,
                    fallback: 'Could not load price records',
                  ),
                  textAlign: TextAlign.center,
                ),
              ),
            ),
            data: (records) => records.isEmpty
                ? Center(
                    child: Text(
                      'No price records yet',
                      style: TextStyle(color: Colors.grey.shade500),
                    ),
                  )
                : ListView.builder(
                    itemCount: records.length,
                    itemBuilder: (context, index) {
                      final record = records[index];
                      return ListTile(
                        leading: const Icon(
                          Icons.directions_car,
                          color: Colors.teal,
                        ),
                        title: Text(priceRecordTitle(record)),
                        subtitle: Text(priceRecordSubtitle(record)),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () =>
                            context.push(AppRoutes.editPriceRecord(record.id)),
                      );
                    },
                  ),
          ),
        ),
      ),
    );
  }
}
