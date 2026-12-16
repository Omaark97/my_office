import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/widgets/option_sheet.dart';
import '../../domain/received_date.dart';
import '../../domain/transaction_search.dart';
import '../../domain/transaction_status.dart';
import '../formatters.dart';
import '../transaction_providers.dart';
import '../transaction_status_style.dart';
import 'transaction_type_picker.dart';

const searchTypingPause = Duration(milliseconds: 400);

class TransactionSearchField extends ConsumerStatefulWidget {
  const TransactionSearchField({
    super.key,
    this.scope = TransactionListScope.home,
  });

  final TransactionListScope scope;

  @override
  ConsumerState<TransactionSearchField> createState() =>
      _TransactionSearchFieldState();
}

class _TransactionSearchFieldState
    extends ConsumerState<TransactionSearchField> {
  late final TextEditingController _controller;
  Timer? _typingPause;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(
      text: ref.read(transactionSearchFamily(widget.scope)).clientName,
    );
  }

  @override
  void dispose() {
    _typingPause?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _onChanged(String text) {
    setState(() {});
    _typingPause?.cancel();
    _typingPause = Timer(searchTypingPause, () {
      ref
          .read(transactionSearchFamily(widget.scope).notifier)
          .setClientName(text);
    });
  }

  void _searchNow(String text) {
    _typingPause?.cancel();
    ref
        .read(transactionSearchFamily(widget.scope).notifier)
        .setClientName(text);
  }

  void _clearName() {
    _typingPause?.cancel();
    _controller.clear();
    setState(() {});
    ref.read(transactionSearchFamily(widget.scope).notifier).setClientName('');
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(transactionSearchFamily(widget.scope), (previous, next) {
      if (next.clientName.isEmpty && _controller.text.isNotEmpty) {
        _typingPause?.cancel();
        _controller.clear();
        setState(() {});
      }
    });

    return TextField(
      controller: _controller,
      onChanged: _onChanged,
      onSubmitted: _searchNow,
      onTapOutside: (_) => FocusManager.instance.primaryFocus?.unfocus(),
      textInputAction: TextInputAction.search,
      decoration: InputDecoration(
        hintText: "Search transactions...",
        hintStyle: const TextStyle(color: Colors.grey, fontSize: 14),
        prefixIcon: const Icon(Icons.search, color: Colors.teal),
        suffixIcon: _controller.text.isEmpty
            ? null
            : IconButton(
                icon: const Icon(Icons.close, color: Colors.grey),
                tooltip: 'Clear name',
                onPressed: _clearName,
              ),
        filled: true,
        fillColor: Colors.white,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(20),
          borderSide: BorderSide.none,
        ),
      ),
    );
  }
}

class TransactionFilterBar extends ConsumerWidget {
  const TransactionFilterBar({
    super.key,
    this.scope = TransactionListScope.home,
  });

  final TransactionListScope scope;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final search = ref.watch(transactionSearchFamily(scope));
    final notifier = ref.read(transactionSearchFamily(scope).notifier);
    final type = search.type;
    final status = search.status;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 23),
      child: Wrap(
        alignment: WrapAlignment.center,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 8,
        runSpacing: 4,
        children: [
          _FilterChip(
            icon: Icons.category_outlined,
            label: type?.label ?? 'Type',
            active: type != null,
            onTap: () async {
              final picked = await showTransactionTypePicker(
                context,
                selected: type,
              );
              if (picked != null) notifier.setType(picked);
            },
            onClear: () => notifier.setType(null),
          ),
          _FilterChip(
            icon: Icons.flag_outlined,
            label: status?.label ?? 'Status',
            active: status != null,
            onTap: () async {
              final picked = await showOptionSheet<TransactionStatus>(
                context,
                title: 'STATUS',
                selected: status,
                options: [
                  for (final status in TransactionStatus.values)
                    SheetOption(status, status.label, icon: status.icon),
                ],
              );
              if (picked != null) notifier.setStatus(picked);
            },
            onClear: () => notifier.setStatus(null),
          ),
          _FilterChip(
            icon: Icons.date_range,
            label: _datesLabel(search),
            active: search.fromDay != null,
            onTap: () => _pickDates(context, ref, search),
            onClear: () => notifier.setDays(null, null),
          ),
          if (search.hasFilters)
            TextButton(
              onPressed: notifier.clear,
              style: TextButton.styleFrom(foregroundColor: Colors.teal),
              child: const Text('Clear all'),
            ),
        ],
      ),
    );
  }

  static String _datesLabel(TransactionSearch search) {
    final from = search.fromDay;
    final to = search.toDay;
    if (from == null || to == null) return 'Dates';
    if (calendarDay(from) == calendarDay(to)) return formatDate(from);
    return '${formatDate(from)} to ${formatDate(to)}';
  }

  Future<void> _pickDates(
    BuildContext context,
    WidgetRef ref,
    TransactionSearch search,
  ) async {
    final today = calendarDay(ref.read(clockProvider)());
    final from = search.fromDay;
    final to = search.toDay;
    final picked = await showDateRangePicker(
      context: context,
      firstDate: earliestReceivedDay,
      lastDate: today,
      initialDateRange: from == null || to == null
          ? null
          : DateTimeRange(start: from, end: to),
    );
    if (picked == null) return;
    ref
        .read(transactionSearchFamily(scope).notifier)
        .setDays(calendarDay(picked.start), calendarDay(picked.end));
  }
}

class _FilterChip extends StatelessWidget {
  const _FilterChip({
    required this.icon,
    required this.label,
    required this.active,
    required this.onTap,
    required this.onClear,
  });

  final IconData icon;
  final String label;
  final bool active;
  final VoidCallback onTap;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    return InputChip(
      avatar: Icon(icon, size: 18, color: Colors.teal),
      label: Text(label),
      labelStyle: TextStyle(
        fontSize: 13,
        color: active ? Colors.teal.shade800 : Colors.grey.shade800,
      ),
      backgroundColor: active ? Colors.teal.shade50 : Colors.white,
      side: BorderSide.none,
      shape: const StadiumBorder(),
      onPressed: onTap,
      onDeleted: active ? onClear : null,
      deleteIcon: const Icon(Icons.close, size: 16),
      deleteButtonTooltipMessage: 'Remove filter',
    );
  }
}
