import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:mockito/annotations.dart';
import 'package:mockito/mockito.dart';
import 'package:opennutritracker/core/domain/entity/app_theme_entity.dart';
import 'package:opennutritracker/core/domain/entity/config_entity.dart';
import 'package:opennutritracker/core/domain/usecase/get_config_usecase.dart';
import 'package:opennutritracker/features/ai_meal_capture/data/data_source/ai_api_key_data_source.dart';
import 'package:opennutritracker/features/ai_meal_capture/data/data_source/gemini_vision_data_source.dart';
import 'package:opennutritracker/features/ai_meal_capture/data/dto/ai_food_item_dto.dart';
import 'package:opennutritracker/features/ai_meal_capture/data/dto/ai_meal_estimate_dto.dart';
import 'package:opennutritracker/features/ai_meal_capture/data/repository/ai_meal_capture_repository.dart';
import 'package:opennutritracker/features/ai_meal_capture/domain/entity/ai_meal_capture_error.dart';

import 'ai_meal_capture_repository_test.mocks.dart';

@GenerateNiceMocks([MockSpec<GeminiVisionDataSource>(), MockSpec<AiApiKeyDataSource>(), MockSpec<GetConfigUsecase>()])
void main() {
  late MockGeminiVisionDataSource vision;
  late MockAiApiKeyDataSource apiKey;
  late MockGetConfigUsecase config;
  late AiMealCaptureRepository repository;

  final bytes = Uint8List.fromList([1, 2, 3]);

  setUp(() {
    vision = MockGeminiVisionDataSource();
    apiKey = MockAiApiKeyDataSource();
    config = MockGetConfigUsecase();
    repository = AiMealCaptureRepository(vision, apiKey, config);
    when(config.getConfig()).thenAnswer((_) async => const ConfigEntity(false, false, false, AppThemeEntity.system));
  });

  AiMealEstimateDTO dtoWith(List<AiFoodItemDTO> items) => AiMealEstimateDTO(items: items, notes: null);

  test('throws invalidKey when no key is stored (no API call made)', () async {
    when(apiKey.getApiKey()).thenAnswer((_) async => null);

    await expectLater(
      repository.estimateMealFromPhoto(bytes),
      throwsA(isA<AiMealCaptureException>().having((e) => e.error, 'error', AiMealCaptureError.invalidKey)),
    );
    verifyNever(
      vision.estimateMeal(imageBytes: anyNamed('imageBytes'), apiKey: anyNamed('apiKey'), model: anyNamed('model')),
    );
  });

  test('throws noFood when the estimate has no items', () async {
    when(apiKey.getApiKey()).thenAnswer((_) async => 'sk-key');
    when(
      vision.estimateMeal(imageBytes: anyNamed('imageBytes'), apiKey: anyNamed('apiKey'), model: anyNamed('model')),
    ).thenAnswer((_) async => dtoWith([]));

    await expectLater(
      repository.estimateMealFromPhoto(bytes),
      throwsA(isA<AiMealCaptureException>().having((e) => e.error, 'error', AiMealCaptureError.noFood)),
    );
  });

  test('returns the mapped entity on success, using the configured model', () async {
    when(apiKey.getApiKey()).thenAnswer((_) async => 'sk-key');
    when(
      vision.estimateMeal(imageBytes: anyNamed('imageBytes'), apiKey: anyNamed('apiKey'), model: anyNamed('model')),
    ).thenAnswer(
      (_) async => dtoWith([
        AiFoodItemDTO(
          name: 'banana',
          quantity: 120,
          unit: 'g',
          caloriesKcal: 105,
          proteinG: 1.3,
          carbsG: 27,
          fatG: 0.4,
          confidence: 0.7,
        ),
      ]),
    );

    final result = await repository.estimateMealFromPhoto(bytes);

    expect(result.items, hasLength(1));
    expect(result.items.first.name, 'banana');
    verify(
      vision.estimateMeal(imageBytes: anyNamed('imageBytes'), apiKey: 'sk-key', model: ConfigEntity.defaultAiModel),
    ).called(1);
  });
}
