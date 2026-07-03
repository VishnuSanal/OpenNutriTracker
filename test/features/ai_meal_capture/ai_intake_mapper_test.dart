import 'package:flutter_test/flutter_test.dart';
import 'package:opennutritracker/core/domain/entity/intake_type_entity.dart';
import 'package:opennutritracker/features/add_meal/domain/entity/meal_entity.dart';
import 'package:opennutritracker/features/ai_meal_capture/domain/ai_intake_mapper.dart';
import 'package:opennutritracker/features/ai_meal_capture/domain/entity/ai_food_item_entity.dart';

void main() {
  group('AiIntakeMapper.toIntake', () {
    test('diary totals equal the item macros for a gram portion', () {
      const item = AiFoodItemEntity(
        name: 'chicken',
        quantity: 150,
        unit: 'g',
        kcal: 248,
        carbsG: 0,
        fatG: 5.4,
        proteinG: 46.5,
        confidence: 0.6,
      );
      final intake = AiIntakeMapper.toIntake(item, IntakeTypeEntity.lunch, DateTime(2026, 7, 2));

      expect(intake.amount, 150);
      expect(intake.unit, 'g');
      expect(intake.type, IntakeTypeEntity.lunch);
      expect(intake.meal.source, MealSourceEntity.custom);
      // amount x per100 / 100 must recover the original item macros.
      expect(intake.totalKcal, closeTo(248, 0.001));
      expect(intake.totalProteinsGram, closeTo(46.5, 0.001));
      expect(intake.totalFatsGram, closeTo(5.4, 0.001));
      expect(intake.totalCarbsGram, closeTo(0, 0.001));
    });

    test('non-gram unit still recovers the item macros', () {
      const item = AiFoodItemEntity(
        name: 'soup',
        quantity: 2,
        unit: 'cup',
        kcal: 300,
        carbsG: 30,
        fatG: 10,
        proteinG: 12,
      );
      final intake = AiIntakeMapper.toIntake(item, IntakeTypeEntity.dinner, DateTime(2026, 7, 2));
      expect(intake.amount, 2);
      expect(intake.unit, 'cup');
      expect(intake.totalKcal, closeTo(300, 0.001));
      expect(intake.totalCarbsGram, closeTo(30, 0.001));
    });

    test('zero quantity falls back to a 100 g portion carrying the macros', () {
      const item = AiFoodItemEntity(
        name: 'mystery',
        quantity: 0,
        unit: '',
        kcal: 120,
        carbsG: 20,
        fatG: 4,
        proteinG: 3,
      );
      final intake = AiIntakeMapper.toIntake(item, IntakeTypeEntity.snack, DateTime(2026, 7, 2));
      expect(intake.amount, 100);
      expect(intake.unit, 'g');
      expect(intake.totalKcal, closeTo(120, 0.001));
      expect(intake.totalProteinsGram, closeTo(3, 0.001));
    });
  });
}
