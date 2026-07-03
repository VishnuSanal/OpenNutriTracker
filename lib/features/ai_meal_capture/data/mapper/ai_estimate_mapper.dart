import 'package:opennutritracker/features/ai_meal_capture/data/dto/ai_food_item_dto.dart';
import 'package:opennutritracker/features/ai_meal_capture/data/dto/ai_meal_estimate_dto.dart';
import 'package:opennutritracker/features/ai_meal_capture/domain/entity/ai_food_item_entity.dart';
import 'package:opennutritracker/features/ai_meal_capture/domain/entity/ai_meal_estimate_entity.dart';

/// Maps the vision response DTO into the domain estimate. Items without a usable
/// name are dropped; missing numbers default to 0 so a partial item never
/// crashes the UI.
class AiEstimateMapper {
  static AiMealEstimateEntity fromDto(AiMealEstimateDTO dto) {
    final items = (dto.items ?? []).map(mapItem).whereType<AiFoodItemEntity>().toList();
    return AiMealEstimateEntity(items: items, notes: dto.notes);
  }

  static AiFoodItemEntity? mapItem(AiFoodItemDTO item) {
    final name = item.name?.trim();
    if (name == null || name.isEmpty) return null;
    return AiFoodItemEntity(
      name: name,
      quantity: item.quantity ?? 0,
      unit: (item.unit?.trim().isNotEmpty ?? false) ? item.unit!.trim() : 'g',
      kcal: item.caloriesKcal ?? 0,
      carbsG: item.carbsG ?? 0,
      fatG: item.fatG ?? 0,
      proteinG: item.proteinG ?? 0,
      confidence: item.confidence,
    );
  }
}
