import 'package:equatable/equatable.dart';
import 'package:opennutritracker/features/ai_meal_capture/domain/entity/ai_food_item_entity.dart';

/// The full structured estimate returned for one meal photo: the detected
/// [items], any free-text [notes] from the model (assumptions, uncertainty,
/// "no food detected"), and running totals computed from the current items so
/// they stay correct as the user edits the list on the review screen.
class AiMealEstimateEntity extends Equatable {
  final List<AiFoodItemEntity> items;
  final String? notes;

  const AiMealEstimateEntity({required this.items, this.notes});

  double get totalKcal => items.fold(0, (sum, item) => sum + item.kcal);

  double get totalCarbsG => items.fold(0, (sum, item) => sum + item.carbsG);

  double get totalFatG => items.fold(0, (sum, item) => sum + item.fatG);

  double get totalProteinG => items.fold(0, (sum, item) => sum + item.proteinG);

  bool get isEmpty => items.isEmpty;

  AiMealEstimateEntity copyWith({List<AiFoodItemEntity>? items, String? notes}) {
    return AiMealEstimateEntity(items: items ?? this.items, notes: notes ?? this.notes);
  }

  @override
  List<Object?> get props => [items, notes];
}
