import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/widgets/connection_notice.dart';
import '../../../../app/widgets/option_sheet.dart';
import '../../../transactions/domain/received_date.dart';
import '../../../transactions/presentation/formatters.dart';
import '../../../transactions/presentation/load_error_message.dart';
import '../../../transactions/presentation/transaction_providers.dart';
import '../../../transactions/presentation/widgets/confirm_dialog.dart';
import '../../domain/price_record.dart';
import '../../domain/price_record_choices.dart';
import '../../domain/price_record_draft.dart';
import '../price_formatting.dart';
import '../price_record_providers.dart';

final _englishCarCharacters = FilteringTextInputFormatter.allow(
  RegExp(r'[A-Za-z0-9 ./&()+-]'),
);

class PriceRecordFormScreen extends ConsumerStatefulWidget {
  const PriceRecordFormScreen({
    super.key,
    this.initial,
    this.transactionId,
    this.canSkip = false,
  });

  final PriceRecord? initial;
  final String? transactionId;
  final bool canSkip;

  @override
  ConsumerState<PriceRecordFormScreen> createState() =>
      _PriceRecordFormScreenState();
}

class _PriceRecordFormScreenState extends ConsumerState<PriceRecordFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _makeKey = GlobalKey<FormFieldState<CarMake>>();
  final _cylindersKey = GlobalKey<FormFieldState<CylinderCount>>();
  final _bodyTypeKey = GlobalKey<FormFieldState<BodyType>>();
  final _lastRegistrationKey = GlobalKey<FormFieldState<DateTime>>();
  late final TextEditingController _makeOtherController;
  late final TextEditingController _modelController;
  late final TextEditingController _yearController;
  late final TextEditingController _entryYearController;
  late final TextEditingController _priceController;
  final _modelFocus = FocusNode();
  CarMake? _make;
  late bool _fullOption;
  late RegistrationStatus _status;
  late DateTime _dateRegisteredDay;
  bool _saving = false;

  bool get _isEditing => widget.initial != null;

  DateTime get _today => calendarDay(ref.read(clockProvider)());

  @override
  void initState() {
    super.initState();
    final initial = widget.initial;
    _make = initial?.make;
    _makeOtherController = TextEditingController(text: initial?.makeOther);
    _modelController = TextEditingController(text: initial?.model);
    _yearController = TextEditingController(text: initial?.year.toString());
    _entryYearController = TextEditingController(
      text: initial?.entryYear?.toString(),
    );
    _priceController = TextEditingController(
      text: initial?.priceUsd.toString(),
    );
    _fullOption = initial?.fullOption ?? false;
    _status = initial?.registrationStatus ?? RegistrationStatus.newImport;
    _dateRegisteredDay = initial != null
        ? calendarDay(initial.dateRegistered)
        : _today;
  }

  @override
  void dispose() {
    _makeOtherController.dispose();
    _modelController.dispose();
    _yearController.dispose();
    _entryYearController.dispose();
    _priceController.dispose();
    _modelFocus.dispose();
    super.dispose();
  }

  int? get _manufacturingYear => int.tryParse(_yearController.text);

  Future<DateTime?> _pickDay(DateTime? current) {
    final today = _today;
    final earliest = DateTime(earliestManufacturingYear);
    final start = current == null || current.isAfter(today)
        ? today
        : (current.isBefore(earliest) ? earliest : current);
    return showDatePicker(
      context: context,
      initialDate: start,
      firstDate: earliest,
      lastDate: today,
    );
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final draft = PriceRecordDraft(
      make: _makeKey.currentState!.value!,
      makeOther: _makeOtherController.text,
      model: _modelController.text,
      year: _manufacturingYear!,
      cylinders: _cylindersKey.currentState!.value!,
      bodyType: _bodyTypeKey.currentState!.value!,
      fullOption: _fullOption,
      registrationStatus: _status,
      entryYear: int.tryParse(_entryYearController.text),
      lastRegistrationDate: _lastRegistrationKey.currentState?.value == null
          ? null
          : receivedDateFor(_lastRegistrationKey.currentState!.value!),
      priceUsd: int.parse(_priceController.text),
      dateRegistered: receivedDateFor(_dateRegisteredDay),
    );
    if (priceNeedsConfirmation(draft.priceUsd)) {
      final confirmed = await showConfirmDialog(
        context,
        title: 'Check the price',
        message:
            'You entered ${formatUsd(draft.priceUsd)}. '
            'Is that the right registration price?',
        confirmLabel: 'Save anyway',
        confirmColor: Colors.teal,
      );
      if (!confirmed || !mounted) return;
    }

    final notifier = ref.read(priceRecordListProvider.notifier);
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _saving = true);
    try {
      final initial = widget.initial;
      await withConnectionNotice(messenger, () async {
        if (initial != null) {
          await notifier.updateRecord(initial.id, draft);
        } else {
          await notifier.addRecord(draft, transactionId: widget.transactionId);
        }
      });
      if (!mounted) return;
      messenger.showSnackBar(
        const SnackBar(content: Text('Price record saved')),
      );
      context.pop();
    } catch (error) {
      if (!mounted) return;
      setState(() => _saving = false);
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            loadErrorMessage(
              error,
              fallback: 'Could not save the price record. Please try again.',
            ),
          ),
        ),
      );
    }
  }

  Future<void> _delete() async {
    final initial = widget.initial;
    if (initial == null) return;
    final confirmed = await showConfirmDialog(
      context,
      title: 'Delete this price record?',
      message: 'It will be removed from the price data.',
      confirmLabel: 'Delete',
      confirmColor: Colors.red.shade600,
    );
    if (!confirmed || !mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _saving = true);
    try {
      final notifier = ref.read(priceRecordListProvider.notifier);
      await withConnectionNotice(
        messenger,
        () => notifier.deleteRecord(initial.id),
      );
      if (!mounted) return;
      messenger.showSnackBar(
        const SnackBar(content: Text('Price record deleted')),
      );
      context.pop();
    } catch (error) {
      if (!mounted) return;
      setState(() => _saving = false);
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            loadErrorMessage(
              error,
              fallback: 'Could not delete the price record. Please try again.',
            ),
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final make = _make;
    final suggestions = make == null || make == CarMake.other
        ? const <String>[]
        : ref.watch(modelSuggestionsProvider(make)).value ?? const <String>[];

    return Scaffold(
      appBar: AppBar(
        title: Text(_isEditing ? 'Edit Price Record' : 'Price Record'),
        actions: [
          if (_isEditing)
            IconButton(
              icon: Icon(Icons.delete_outline, color: Colors.red.shade600),
              tooltip: 'Delete',
              onPressed: _saving ? null : _delete,
            ),
        ],
      ),
      body: Form(
        key: _formKey,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _SectionCard(
                title: 'CAR',
                children: [
                  _PickerField<CarMake>(
                    fieldKey: _makeKey,
                    label: 'Make',
                    initialValue: widget.initial?.make,
                    emptyText: 'Choose a make',
                    emptyError: 'Choose the make',
                    labelOf: (make) => make.label,
                    enabled: !_saving,
                    onChanged: (make) => setState(() => _make = make),
                    pick: (current) => showOptionSheet<CarMake>(
                      context,
                      title: 'MAKE',
                      selected: current,
                      options: [
                        for (final make in CarMake.values)
                          SheetOption(make, make.label),
                      ],
                    ),
                  ),
                  if (make == CarMake.other) ...[
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _makeOtherController,
                      enabled: !_saving,
                      textCapitalization: TextCapitalization.characters,
                      inputFormatters: [
                        _englishCarCharacters,
                        LengthLimitingTextInputFormatter(maxMakeOtherLength),
                      ],
                      decoration: const InputDecoration(
                        labelText: 'Make name (as on the papers)',
                      ),
                      validator: (value) => validateCarText(
                        value,
                        emptyMessage: 'Enter the make name',
                        maxLength: maxMakeOtherLength,
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),
                  RawAutocomplete<String>(
                    textEditingController: _modelController,
                    focusNode: _modelFocus,
                    optionsBuilder: (value) {
                      final typed = carTextKey(value.text);
                      return suggestions.where(
                        (model) =>
                            typed.isEmpty ||
                            (carTextKey(model).startsWith(typed) &&
                                carTextKey(model) != typed),
                      );
                    },
                    fieldViewBuilder: (context, controller, focusNode, _) =>
                        TextFormField(
                          controller: controller,
                          focusNode: focusNode,
                          enabled: !_saving,
                          textCapitalization: TextCapitalization.characters,
                          inputFormatters: [
                            _englishCarCharacters,
                            LengthLimitingTextInputFormatter(maxModelLength),
                          ],
                          decoration: const InputDecoration(
                            labelText: 'Model (as on the papers)',
                          ),
                          validator: (value) => validateCarText(
                            value,
                            emptyMessage: 'Enter the model',
                            maxLength: maxModelLength,
                          ),
                        ),
                    optionsViewBuilder: (context, onSelected, options) =>
                        _SuggestionList(
                          options: options.toList(),
                          onSelected: onSelected,
                        ),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _yearController,
                    enabled: !_saving,
                    keyboardType: TextInputType.number,
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                      LengthLimitingTextInputFormatter(4),
                    ],
                    decoration: const InputDecoration(
                      labelText: 'Manufacturing year',
                    ),
                    onChanged: (_) => setState(() {}),
                    validator: (value) => validateManufacturingYear(
                      int.tryParse(value ?? ''),
                      today: _today,
                    ),
                  ),
                  const SizedBox(height: 12),
                  _PickerField<CylinderCount>(
                    fieldKey: _cylindersKey,
                    label: 'Cylinders',
                    initialValue: widget.initial?.cylinders,
                    emptyText: 'Choose',
                    emptyError: 'Choose the number of cylinders',
                    labelOf: (cylinders) => cylinders.label,
                    enabled: !_saving,
                    pick: (current) => showOptionSheet<CylinderCount>(
                      context,
                      title: 'CYLINDERS',
                      selected: current,
                      options: [
                        for (final cylinders in CylinderCount.values)
                          SheetOption(cylinders, cylinders.label),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  _PickerField<BodyType>(
                    fieldKey: _bodyTypeKey,
                    label: 'Body type',
                    initialValue: widget.initial?.bodyType,
                    emptyText: 'Choose',
                    emptyError: 'Choose the body type',
                    labelOf: (bodyType) => bodyType.label,
                    enabled: !_saving,
                    pick: (current) => showOptionSheet<BodyType>(
                      context,
                      title: 'BODY TYPE',
                      selected: current,
                      options: [
                        for (final bodyType in BodyType.values)
                          SheetOption(bodyType, bodyType.label),
                      ],
                    ),
                  ),
                  const SizedBox(height: 4),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    activeThumbColor: Colors.teal,
                    title: const Text('Full option'),
                    value: _fullOption,
                    onChanged: _saving
                        ? null
                        : (value) => setState(() => _fullOption = value),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              _SectionCard(
                title: 'REGISTRATION',
                children: [
                  SizedBox(
                    width: double.infinity,
                    child: SegmentedButton<RegistrationStatus>(
                      segments: [
                        for (final status in RegistrationStatus.values)
                          ButtonSegment(
                            value: status,
                            label: Text(status.label),
                          ),
                      ],
                      selected: {_status},
                      showSelectedIcon: false,
                      onSelectionChanged: _saving
                          ? null
                          : (selection) =>
                                setState(() => _status = selection.single),
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (_status == RegistrationStatus.newImport)
                    TextFormField(
                      key: const ValueKey('entryYear'),
                      controller: _entryYearController,
                      enabled: !_saving,
                      keyboardType: TextInputType.number,
                      inputFormatters: [
                        FilteringTextInputFormatter.digitsOnly,
                        LengthLimitingTextInputFormatter(4),
                      ],
                      decoration: const InputDecoration(
                        labelText: 'Entry year',
                      ),
                      validator: (value) => validateEntryYear(
                        int.tryParse(value ?? ''),
                        manufacturingYear: _manufacturingYear,
                        today: _today,
                      ),
                    )
                  else
                    FormField<DateTime>(
                      key: _lastRegistrationKey,
                      initialValue: widget.initial?.lastRegistrationDate == null
                          ? null
                          : calendarDay(widget.initial!.lastRegistrationDate!),
                      validator: (date) => validateLastRegistrationDate(
                        date,
                        manufacturingYear: _manufacturingYear,
                        today: _today,
                      ),
                      builder: (field) => _TapRow(
                        label: 'Last registration date',
                        icon: Icons.history,
                        text: field.value == null
                            ? 'Choose a date'
                            : formatDate(field.value!),
                        errorText: field.errorText,
                        onTap: _saving
                            ? null
                            : () async {
                                final picked = await _pickDay(field.value);
                                if (picked != null) field.didChange(picked);
                              },
                      ),
                    ),
                  const SizedBox(height: 12),
                  _TapRow(
                    label: 'Date registered',
                    icon: Icons.calendar_today,
                    text: formatDate(_dateRegisteredDay),
                    onTap: _saving
                        ? null
                        : () async {
                            final picked = await _pickDay(_dateRegisteredDay);
                            if (picked != null) {
                              setState(() => _dateRegisteredDay = picked);
                            }
                          },
                  ),
                ],
              ),
              const SizedBox(height: 16),
              _SectionCard(
                title: 'PRICE',
                children: [
                  TextFormField(
                    controller: _priceController,
                    enabled: !_saving,
                    keyboardType: TextInputType.number,
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                      LengthLimitingTextInputFormatter(7),
                    ],
                    decoration: const InputDecoration(
                      labelText: 'Price at registration (USD)',
                      prefixText: '\$ ',
                    ),
                    validator: (value) =>
                        validatePriceUsd(int.tryParse(value ?? '')),
                  ),
                ],
              ),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _saving ? null : _save,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.teal,
                    foregroundColor: Colors.white,
                    disabledBackgroundColor: Colors.teal.shade200,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    elevation: 0,
                  ),
                  child: _saving
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Text(
                          'Save Price Record',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                ),
              ),
              if (widget.canSkip) ...[
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton(
                    onPressed: _saving ? null : () => context.pop(),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.grey.shade800,
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      side: BorderSide(color: Colors.grey.shade300),
                    ),
                    child: const Text(
                      'Skip for now',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }
}

class _PickerField<T> extends StatelessWidget {
  const _PickerField({
    required this.fieldKey,
    required this.label,
    required this.initialValue,
    required this.emptyText,
    required this.emptyError,
    required this.labelOf,
    required this.pick,
    required this.enabled,
    this.onChanged,
  });

  final GlobalKey<FormFieldState<T>> fieldKey;
  final String label;
  final T? initialValue;
  final String emptyText;
  final String emptyError;
  final String Function(T value) labelOf;
  final Future<T?> Function(T? current) pick;
  final bool enabled;
  final ValueChanged<T>? onChanged;

  @override
  Widget build(BuildContext context) {
    return FormField<T>(
      key: fieldKey,
      initialValue: initialValue,
      validator: (value) => value == null ? emptyError : null,
      builder: (field) {
        final value = field.value;
        return _TapRow(
          label: label,
          text: value == null ? emptyText : labelOf(value),
          isPlaceholder: value == null,
          errorText: field.errorText,
          onTap: enabled
              ? () async {
                  final picked = await pick(value);
                  if (picked == null) return;
                  field.didChange(picked);
                  onChanged?.call(picked);
                }
              : null,
        );
      },
    );
  }
}

class _TapRow extends StatelessWidget {
  const _TapRow({
    required this.label,
    required this.text,
    this.icon,
    this.errorText,
    this.isPlaceholder = false,
    this.onTap,
  });

  final String label;
  final String text;
  final IconData? icon;
  final String? errorText;
  final bool isPlaceholder;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(4),
      onTap: onTap,
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          prefixIcon: icon == null ? null : Icon(icon, color: Colors.teal),
          suffixIcon: const Icon(Icons.expand_more),
          errorText: errorText,
        ),
        child: Text(
          text,
          style: isPlaceholder ? TextStyle(color: Colors.grey.shade500) : null,
        ),
      ),
    );
  }
}

class _SuggestionList extends StatelessWidget {
  const _SuggestionList({required this.options, required this.onSelected});

  final List<String> options;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.topLeft,
      child: Material(
        color: Colors.white,
        elevation: 4,
        borderRadius: BorderRadius.circular(12),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxHeight: 220, maxWidth: 320),
          child: ListView(
            padding: EdgeInsets.zero,
            shrinkWrap: true,
            children: [
              for (final option in options)
                ListTile(
                  dense: true,
                  title: Text(option),
                  onTap: () => onSelected(option),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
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
          Text(
            title,
            style: const TextStyle(
              fontSize: 12,
              color: Colors.grey,
              letterSpacing: 1.2,
            ),
          ),
          const SizedBox(height: 16),
          ...children,
        ],
      ),
    );
  }
}
