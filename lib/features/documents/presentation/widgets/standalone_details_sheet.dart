import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../app/widgets/option_sheet.dart';
import '../../../transactions/domain/document_category.dart';
import '../../../transactions/presentation/transaction_icons.dart';
import '../../domain/standalone_document.dart';

Future<StandaloneDetails?> showStandaloneDetailsSheet(
  BuildContext context, {
  required String title,
  required String saveLabel,
  required StandaloneDetails initial,
  bool canChangeCategory = false,
}) {
  return showModalBottomSheet<StandaloneDetails>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
    ),
    builder: (sheetContext) => _StandaloneDetailsForm(
      title: title,
      saveLabel: saveLabel,
      initial: initial,
      canChangeCategory: canChangeCategory,
    ),
  );
}

class _StandaloneDetailsForm extends StatefulWidget {
  const _StandaloneDetailsForm({
    required this.title,
    required this.saveLabel,
    required this.initial,
    required this.canChangeCategory,
  });

  final String title;
  final String saveLabel;
  final StandaloneDetails initial;
  final bool canChangeCategory;

  @override
  State<_StandaloneDetailsForm> createState() => _StandaloneDetailsFormState();
}

class _StandaloneDetailsFormState extends State<_StandaloneDetailsForm> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _note;
  late DocumentCategory _category;

  @override
  void initState() {
    super.initState();
    _name = TextEditingController(text: widget.initial.clientName);
    _note = TextEditingController(text: widget.initial.note ?? '');
    _category = widget.initial.category;
  }

  @override
  void dispose() {
    _name.dispose();
    _note.dispose();
    super.dispose();
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;
    Navigator.of(context).pop(
      StandaloneDetails(
        clientName: _name.text,
        note: _note.text,
        category: _category,
      ).cleaned(),
    );
  }

  Future<void> _pickCategory() async {
    final picked = await showOptionSheet<DocumentCategory>(
      context,
      title: 'DOCUMENT CATEGORY',
      selected: _category,
      options: [
        for (final category in DocumentCategory.values)
          SheetOption(category, category.label, icon: category.icon),
      ],
    );
    if (picked != null) setState(() => _category = picked);
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.title,
                  style: const TextStyle(
                    fontSize: 12,
                    color: Colors.grey,
                    letterSpacing: 1.2,
                  ),
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _name,
                  autofocus: widget.initial.clientName.isEmpty,
                  textCapitalization: TextCapitalization.words,
                  inputFormatters: [
                    LengthLimitingTextInputFormatter(
                      maxStandaloneClientNameLength,
                    ),
                  ],
                  decoration: const InputDecoration(labelText: 'Client name'),
                  validator: validateStandaloneClientName,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _note,
                  minLines: 1,
                  maxLines: 3,
                  inputFormatters: [
                    LengthLimitingTextInputFormatter(maxStandaloneNoteLength),
                  ],
                  decoration: const InputDecoration(
                    labelText: 'Note (optional)',
                  ),
                  validator: validateStandaloneNote,
                ),
                if (widget.canChangeCategory) ...[
                  const SizedBox(height: 12),
                  InkWell(
                    onTap: _pickCategory,
                    child: InputDecorator(
                      decoration: InputDecoration(
                        labelText: 'Category',
                        prefixIcon: Icon(_category.icon, color: Colors.teal),
                        suffixIcon: const Icon(Icons.expand_more),
                      ),
                      child: Text(_category.label),
                    ),
                  ),
                ],
                const SizedBox(height: 24),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: _save,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.teal,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      elevation: 0,
                    ),
                    child: Text(
                      widget.saveLabel,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
