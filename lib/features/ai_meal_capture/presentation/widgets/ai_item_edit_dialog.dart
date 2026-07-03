import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:opennutritracker/features/ai_meal_capture/domain/entity/ai_food_item_entity.dart';
import 'package:opennutritracker/generated/l10n.dart';

/// Opens the add/edit dialog for a single AI-estimated food item. Pass [item]
/// to edit it, or null to add a new one. Returns the edited entity, or null if
/// the user cancels.
Future<AiFoodItemEntity?> showAiItemEditDialog(BuildContext context, {AiFoodItemEntity? item}) {
  return showDialog<AiFoodItemEntity>(
    context: context,
    builder: (_) => _AiItemEditDialog(item: item),
  );
}

class _AiItemEditDialog extends StatefulWidget {
  final AiFoodItemEntity? item;

  const _AiItemEditDialog({this.item});

  @override
  State<_AiItemEditDialog> createState() => _AiItemEditDialogState();
}

class _AiItemEditDialogState extends State<_AiItemEditDialog> {
  late final TextEditingController _nameController;
  late final TextEditingController _quantityController;
  late final TextEditingController _unitController;
  late final TextEditingController _kcalController;
  late final TextEditingController _carbsController;
  late final TextEditingController _fatController;
  late final TextEditingController _proteinController;

  @override
  void initState() {
    super.initState();
    final item = widget.item;
    _nameController = TextEditingController(text: item?.name ?? '');
    _quantityController = TextEditingController(text: _formatNumber(item?.quantity));
    _unitController = TextEditingController(text: item?.unit ?? 'g');
    _kcalController = TextEditingController(text: _formatNumber(item?.kcal));
    _carbsController = TextEditingController(text: _formatNumber(item?.carbsG));
    _fatController = TextEditingController(text: _formatNumber(item?.fatG));
    _proteinController = TextEditingController(text: _formatNumber(item?.proteinG));
  }

  @override
  void dispose() {
    _nameController.dispose();
    _quantityController.dispose();
    _unitController.dispose();
    _kcalController.dispose();
    _carbsController.dispose();
    _fatController.dispose();
    _proteinController.dispose();
    super.dispose();
  }

  static String _formatNumber(double? value) {
    if (value == null) return '';
    if (value == value.roundToDouble()) return value.toInt().toString();
    return value.toString();
  }

  static double _parse(String text) {
    return double.tryParse(text.trim().replaceAll(',', '.')) ?? 0;
  }

  void _onSave() {
    final name = _nameController.text.trim();
    if (name.isEmpty) return;
    final edited = AiFoodItemEntity(
      name: name,
      quantity: _parse(_quantityController.text),
      unit: _unitController.text.trim().isEmpty ? 'g' : _unitController.text.trim(),
      kcal: _parse(_kcalController.text),
      carbsG: _parse(_carbsController.text),
      fatG: _parse(_fatController.text),
      proteinG: _parse(_proteinController.text),
      confidence: widget.item?.confidence,
    );
    Navigator.of(context).pop(edited);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.item == null ? S.of(context).aiReviewAddItem : S.of(context).aiReviewEditItem),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _textField('ai-item-name', _nameController, S.of(context).aiReviewItemNameLabel),
            Row(
              children: [
                Expanded(
                  child: _numberField('ai-item-quantity', _quantityController, S.of(context).aiReviewItemQuantityLabel),
                ),
                const SizedBox(width: 8),
                Expanded(child: _textField('ai-item-unit', _unitController, S.of(context).aiReviewItemUnitLabel)),
              ],
            ),
            _numberField('ai-item-kcal', _kcalController, S.of(context).aiReviewItemKcalLabel),
            _numberField('ai-item-carbs', _carbsController, S.of(context).aiReviewItemCarbsLabel),
            _numberField('ai-item-fat', _fatController, S.of(context).aiReviewItemFatLabel),
            _numberField('ai-item-protein', _proteinController, S.of(context).aiReviewItemProteinLabel),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(S.of(context).dialogCancelLabel)),
        Semantics(
          identifier: 'ai-item-save',
          child: FilledButton(onPressed: _onSave, child: Text(S.of(context).dialogOKLabel)),
        ),
      ],
    );
  }

  Widget _textField(String id, TextEditingController controller, String label) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Semantics(
        identifier: id,
        child: TextField(
          controller: controller,
          decoration: InputDecoration(labelText: label),
        ),
      ),
    );
  }

  Widget _numberField(String id, TextEditingController controller, String label) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Semantics(
        identifier: id,
        child: TextField(
          controller: controller,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
          decoration: InputDecoration(labelText: label),
        ),
      ),
    );
  }
}
