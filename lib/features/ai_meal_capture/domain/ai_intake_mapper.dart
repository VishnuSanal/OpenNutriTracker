import 'package:opennutritracker/core/domain/entity/intake_entity.dart';
import 'package:opennutritracker/core/domain/entity/intake_type_entity.dart';
import 'package:opennutritracker/core/utils/id_generator.dart';
import 'package:opennutritracker/features/add_meal/domain/entity/meal_entity.dart';
import 'package:opennutritracker/features/add_meal/domain/entity/meal_nutriments_entity.dart';
import 'package:opennutritracker/features/ai_meal_capture/domain/entity/ai_food_item_entity.dart';

/// Converts a reviewed [AiFoodItemEntity] into the app's existing custom-meal
/// [IntakeEntity] so AI-captured items save through exactly the same path as a
/// manually entered custom meal (`MealSourceEntity.custom`).
///
/// Nutriments are stored per-100 units and the diary computes totals as
/// `amount × per100 / 100`. To keep the diary total equal to the AI's reported
/// per-item macros for ANY unit, we scale the per-100 values so that
/// `amount × per100 / 100 == itemMacro`:
///   * quantity > 0 → amount = quantity, per100 = itemMacro × 100 / quantity
///   * quantity ≤ 0 → amount = 100 g, per100 = itemMacro (so total = itemMacro)
class AiIntakeMapper {
  static IntakeEntity toIntake(AiFoodItemEntity item, IntakeTypeEntity type, DateTime dateTime) {
    final double amount;
    final double factor;
    final String unit;
    if (item.quantity > 0) {
      amount = item.quantity;
      factor = 100 / item.quantity;
      unit = item.unit.trim().isEmpty ? 'g' : item.unit.trim();
    } else {
      amount = 100;
      factor = 1;
      unit = 'g';
    }

    final nutriments = MealNutrimentsEntity(
      energyKcal100: item.kcal * factor,
      carbohydrates100: item.carbsG * factor,
      fat100: item.fatG * factor,
      proteins100: item.proteinG * factor,
      sugars100: null,
      saturatedFat100: null,
      fiber100: null,
    );

    final meal = MealEntity(
      code: IdGenerator.getUniqueID(),
      name: item.name,
      url: null,
      mealQuantity: amount.toString(),
      mealUnit: unit,
      servingQuantity: null,
      servingUnit: unit,
      servingSize: '',
      nutriments: nutriments,
      source: MealSourceEntity.custom,
    );

    return IntakeEntity(
      id: IdGenerator.getUniqueID(),
      unit: unit,
      amount: amount,
      type: type,
      meal: meal,
      dateTime: dateTime,
    );
  }
}
