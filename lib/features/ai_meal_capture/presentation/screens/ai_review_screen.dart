import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:opennutritracker/core/domain/entity/intake_type_entity.dart';
import 'package:opennutritracker/core/utils/locator.dart';
import 'package:opennutritracker/core/utils/navigation_options.dart';
import 'package:opennutritracker/features/ai_meal_capture/domain/entity/ai_food_item_entity.dart';
import 'package:opennutritracker/features/ai_meal_capture/domain/entity/ai_meal_estimate_entity.dart';
import 'package:opennutritracker/features/ai_meal_capture/presentation/bloc/ai_meal_capture_bloc.dart';
import 'package:opennutritracker/features/ai_meal_capture/presentation/utils/ai_error_message.dart';
import 'package:opennutritracker/features/ai_meal_capture/presentation/widgets/ai_item_edit_dialog.dart';
import 'package:opennutritracker/features/diary/presentation/bloc/calendar_day_bloc.dart';
import 'package:opennutritracker/features/diary/presentation/bloc/diary_bloc.dart';
import 'package:opennutritracker/features/home/presentation/bloc/home_bloc.dart';
import 'package:opennutritracker/generated/l10n.dart';

/// The mandatory human-in-the-loop review screen. Renders every estimated item
/// in an editable list, recomputes the running total on any edit, lets the user
/// add/remove items, pick the meal type and date, and only then save to the
/// diary. Nothing is ever auto-saved.
class AiReviewScreen extends StatefulWidget {
  final AiMealEstimateEntity estimate;
  final DateTime day;

  const AiReviewScreen({super.key, required this.estimate, required this.day});

  @override
  State<AiReviewScreen> createState() => _AiReviewScreenState();
}

class _AiReviewScreenState extends State<AiReviewScreen> {
  late List<AiFoodItemEntity> _items;
  late IntakeTypeEntity _selectedType;
  late DateTime _selectedDate;

  @override
  void initState() {
    super.initState();
    _items = List.of(widget.estimate.items);
    _selectedType = IntakeTypeEntity.breakfast;
    _selectedDate = widget.day;
  }

  double get _totalKcal => _items.fold(0, (sum, i) => sum + i.kcal);
  double get _totalCarbs => _items.fold(0, (sum, i) => sum + i.carbsG);
  double get _totalFat => _items.fold(0, (sum, i) => sum + i.fatG);
  double get _totalProtein => _items.fold(0, (sum, i) => sum + i.proteinG);

  String _mealTypeLabel(BuildContext context, IntakeTypeEntity type) {
    switch (type) {
      case IntakeTypeEntity.breakfast:
        return S.of(context).breakfastLabel;
      case IntakeTypeEntity.lunch:
        return S.of(context).lunchLabel;
      case IntakeTypeEntity.dinner:
        return S.of(context).dinnerLabel;
      case IntakeTypeEntity.snack:
        return S.of(context).snackLabel;
    }
  }

  Future<void> _editItem(int index) async {
    final edited = await showAiItemEditDialog(context, item: _items[index]);
    if (edited != null) setState(() => _items[index] = edited);
  }

  Future<void> _addItem() async {
    final added = await showAiItemEditDialog(context);
    if (added != null) setState(() => _items.add(added));
  }

  void _removeItem(int index) => setState(() => _items.removeAt(index));

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 1)),
    );
    if (picked != null) setState(() => _selectedDate = picked);
  }

  void _onSave() {
    if (_items.isEmpty) return;
    final estimate = AiMealEstimateEntity(items: _items, notes: widget.estimate.notes);
    context.read<AiMealCaptureBloc>().add(AiSaveRequested(estimate, _selectedType, _selectedDate));
  }

  void _onSaved() {
    locator<HomeBloc>().add(const LoadItemsEvent());
    locator<DiaryBloc>().add(const LoadDiaryYearEvent());
    locator<CalendarDayBloc>().add(const RefreshCalendarDayEvent());
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(S.of(context).aiReviewSavedSnack)));
    Navigator.of(context).popUntil(ModalRoute.withName(NavigationOptions.mainRoute));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(S.of(context).aiReviewTitle)),
      body: BlocConsumer<AiMealCaptureBloc, AiMealCaptureState>(
        listenWhen: (prev, curr) => curr is AiCaptureSaved || curr is AiCaptureError,
        listener: (context, state) {
          if (state is AiCaptureSaved) {
            _onSaved();
          } else if (state is AiCaptureError) {
            ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(aiErrorMessage(context, state.error))));
          }
        },
        builder: (context, state) {
          final saving = state is AiCaptureSaving;
          return Stack(
            children: [
              ListView(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
                children: [
                  _buildBanner(context),
                  const SizedBox(height: 16),
                  _buildMealTypeSelector(context),
                  const SizedBox(height: 8),
                  _buildDateTile(context),
                  const Divider(),
                  Text(S.of(context).aiReviewItemsLabel, style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: 8),
                  ..._buildItemCards(context),
                  const SizedBox(height: 8),
                  Semantics(
                    identifier: 'ai-review-add-item',
                    child: OutlinedButton.icon(
                      onPressed: _addItem,
                      icon: const Icon(Icons.add),
                      label: Text(S.of(context).aiReviewAddItem),
                    ),
                  ),
                  const SizedBox(height: 16),
                  _buildTotalCard(context),
                  if (widget.estimate.notes != null && widget.estimate.notes!.trim().isNotEmpty) ...[
                    const SizedBox(height: 16),
                    _buildNotes(context),
                  ],
                ],
              ),
              if (saving)
                const Positioned.fill(
                  child: ColoredBox(
                    color: Color(0x66000000),
                    child: Center(child: CircularProgressIndicator()),
                  ),
                ),
            ],
          );
        },
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Semantics(
            identifier: 'ai-review-save',
            child: FilledButton.icon(
              onPressed: _items.isEmpty ? null : _onSave,
              icon: const Icon(Icons.save_outlined),
              label: Text(S.of(context).aiReviewSaveButton),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBanner(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: colorScheme.tertiaryContainer, borderRadius: BorderRadius.circular(12)),
      child: Row(
        children: [
          Icon(Icons.warning_amber_outlined, color: colorScheme.onTertiaryContainer),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              S.of(context).aiReviewBanner,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: colorScheme.onTertiaryContainer),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMealTypeSelector(BuildContext context) {
    return SegmentedButton<IntakeTypeEntity>(
      segments: IntakeTypeEntity.values
          .map(
            (type) => ButtonSegment<IntakeTypeEntity>(
              value: type,
              label: Text(_mealTypeLabel(context, type)),
              icon: Icon(type.getIconData()),
            ),
          )
          .toList(),
      selected: {_selectedType},
      showSelectedIcon: false,
      onSelectionChanged: (selection) => setState(() => _selectedType = selection.first),
    );
  }

  Widget _buildDateTile(BuildContext context) {
    return Semantics(
      identifier: 'ai-review-date',
      child: ListTile(
        contentPadding: EdgeInsets.zero,
        leading: const Icon(Icons.calendar_today_outlined),
        title: Text(S.of(context).aiReviewDateLabel),
        subtitle: Text(MaterialLocalizations.of(context).formatFullDate(_selectedDate)),
        trailing: const Icon(Icons.edit_outlined),
        onTap: _pickDate,
      ),
    );
  }

  List<Widget> _buildItemCards(BuildContext context) {
    if (_items.isEmpty) {
      return [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 16),
          child: Text(S.of(context).aiReviewNoItemsLabel, style: Theme.of(context).textTheme.bodyMedium),
        ),
      ];
    }
    return List.generate(_items.length, (index) {
      final item = _items[index];
      return Card(
        margin: const EdgeInsets.symmetric(vertical: 4),
        child: ListTile(
          title: Text(item.name),
          subtitle: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${_fmt(item.quantity)} ${item.unit} · '
                '${_fmt(item.kcal)} ${S.of(context).aiReviewItemKcalLabel}',
              ),
              Text(
                'P ${_fmt(item.proteinG)}  ·  '
                'C ${_fmt(item.carbsG)}  ·  F ${_fmt(item.fatG)}',
              ),
              if (item.isLowConfidence)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Row(
                    children: [
                      Icon(Icons.help_outline, size: 16, color: Theme.of(context).colorScheme.error),
                      const SizedBox(width: 4),
                      Text(
                        S.of(context).aiReviewLowConfidenceLabel,
                        style: TextStyle(color: Theme.of(context).colorScheme.error, fontSize: 12),
                      ),
                    ],
                  ),
                ),
            ],
          ),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Semantics(
                identifier: 'ai-review-edit-item',
                child: IconButton(icon: const Icon(Icons.edit_outlined), onPressed: () => _editItem(index)),
              ),
              Semantics(
                identifier: 'ai-review-delete-item',
                child: IconButton(icon: const Icon(Icons.delete_outline), onPressed: () => _removeItem(index)),
              ),
            ],
          ),
          onTap: () => _editItem(index),
        ),
      );
    });
  }

  Widget _buildTotalCard(BuildContext context) {
    return Card(
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(S.of(context).aiReviewTotalLabel, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            Text(
              '${_fmt(_totalKcal)} ${S.of(context).aiReviewItemKcalLabel}',
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 4),
            Text(
              'P ${_fmt(_totalProtein)}  ·  '
              'C ${_fmt(_totalCarbs)}  ·  F ${_fmt(_totalFat)}',
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildNotes(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(S.of(context).aiReviewNotesLabel, style: Theme.of(context).textTheme.labelLarge),
          const SizedBox(height: 4),
          Text(widget.estimate.notes!.trim()),
        ],
      ),
    );
  }

  static String _fmt(double value) {
    if (value == value.roundToDouble()) return value.toInt().toString();
    return value.toStringAsFixed(1);
  }
}
