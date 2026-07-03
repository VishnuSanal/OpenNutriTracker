import 'package:flutter_test/flutter_test.dart';
import 'package:opennutritracker/features/ai_meal_capture/data/data_source/meal_image_resizer.dart';

void main() {
  group('MealImageResizer.computeTargetDimensions', () {
    test('scales a landscape image so the long edge is <= 1568', () {
      final result = MealImageResizer.computeTargetDimensions(4000, 3000);
      expect(result.width, lessThanOrEqualTo(MealImageResizer.maxLongEdge));
      expect(result.height, lessThanOrEqualTo(MealImageResizer.maxLongEdge));
      expect(result.width, 1568);
      // Aspect ratio preserved (4:3 → 1568x1176).
      expect(result.height, 1176);
    });

    test('scales a portrait image so the long edge is <= 1568', () {
      final result = MealImageResizer.computeTargetDimensions(3000, 4000);
      expect(result.height, 1568);
      expect(result.width, 1176);
      expect(result.width, lessThanOrEqualTo(MealImageResizer.maxLongEdge));
    });

    test('does not upscale an already-small image', () {
      final result = MealImageResizer.computeTargetDimensions(800, 600);
      expect(result.width, 800);
      expect(result.height, 600);
    });

    test('leaves an image exactly at the bound unchanged', () {
      final result = MealImageResizer.computeTargetDimensions(1568, 1000);
      expect(result.width, 1568);
      expect(result.height, 1000);
    });

    test('never collapses an edge below 1px for extreme aspect ratios', () {
      final result = MealImageResizer.computeTargetDimensions(10000, 3);
      expect(result.width, lessThanOrEqualTo(MealImageResizer.maxLongEdge));
      expect(result.height, greaterThanOrEqualTo(1));
    });

    test('uses JPEG quality of 80', () {
      expect(MealImageResizer.jpegQuality, 80);
    });
  });
}
