import 'package:flutter_test/flutter_test.dart';
import 'package:opennutritracker/features/ai_meal_capture/data/dto/ai_food_item_dto.dart';
import 'package:opennutritracker/features/ai_meal_capture/data/dto/ai_meal_estimate_dto.dart';
import 'package:opennutritracker/features/ai_meal_capture/data/mapper/ai_estimate_mapper.dart';

AiFoodItemDTO _item({
  String? name = 'chicken',
  double? quantity = 150,
  String? unit = 'g',
  double? kcal = 248,
  double? protein = 46.5,
  double? carbs = 0,
  double? fat = 5.4,
  double? confidence = 0.6,
}) {
  return AiFoodItemDTO(
    name: name,
    quantity: quantity,
    unit: unit,
    caloriesKcal: kcal,
    proteinG: protein,
    carbsG: carbs,
    fatG: fat,
    confidence: confidence,
  );
}

void main() {
  group('AiEstimateMapper.fromDto', () {
    test('maps a valid DTO to a domain entity preserving values', () {
      final dto = AiMealEstimateDTO(items: [_item()], notes: 'estimated');
      final entity = AiEstimateMapper.fromDto(dto);

      expect(entity.items, hasLength(1));
      final item = entity.items.first;
      expect(item.name, 'chicken');
      expect(item.quantity, 150);
      expect(item.unit, 'g');
      expect(item.kcal, 248);
      expect(item.proteinG, 46.5);
      expect(item.confidence, 0.6);
      expect(entity.notes, 'estimated');
      expect(entity.totalKcal, 248);
    });

    test('drops items with no usable name', () {
      final dto = AiMealEstimateDTO(
        items: [
          _item(name: null),
          _item(name: '   '),
          _item(name: 'rice'),
        ],
        notes: null,
      );
      final entity = AiEstimateMapper.fromDto(dto);
      expect(entity.items, hasLength(1));
      expect(entity.items.first.name, 'rice');
    });

    test('defaults missing numbers to 0 and missing unit to g', () {
      final dto = AiMealEstimateDTO(
        items: [_item(quantity: null, unit: null, kcal: null, protein: null, carbs: null, fat: null, confidence: null)],
        notes: null,
      );
      final entity = AiEstimateMapper.fromDto(dto);
      final item = entity.items.first;
      expect(item.quantity, 0);
      expect(item.unit, 'g');
      expect(item.kcal, 0);
      expect(item.proteinG, 0);
      expect(item.confidence, isNull);
    });

    test('an empty items list yields an empty estimate', () {
      final dto = AiMealEstimateDTO(items: [], notes: 'no food');
      final entity = AiEstimateMapper.fromDto(dto);
      expect(entity.isEmpty, isTrue);
      expect(entity.notes, 'no food');
    });

    test('marks low-confidence items', () {
      final dto = AiMealEstimateDTO(items: [_item(confidence: 0.3), _item(confidence: 0.9)], notes: null);
      final entity = AiEstimateMapper.fromDto(dto);
      expect(entity.items[0].isLowConfidence, isTrue);
      expect(entity.items[1].isLowConfidence, isFalse);
    });
  });
}
