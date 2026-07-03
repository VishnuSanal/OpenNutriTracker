import 'dart:typed_data';

import 'package:opennutritracker/core/domain/usecase/get_config_usecase.dart';
import 'package:opennutritracker/features/ai_meal_capture/data/data_source/ai_api_key_data_source.dart';
import 'package:opennutritracker/features/ai_meal_capture/data/data_source/gemini_vision_data_source.dart';
import 'package:opennutritracker/features/ai_meal_capture/data/mapper/ai_estimate_mapper.dart';
import 'package:opennutritracker/features/ai_meal_capture/domain/entity/ai_meal_capture_error.dart';
import 'package:opennutritracker/features/ai_meal_capture/domain/entity/ai_meal_estimate_entity.dart';

/// Coordinates the AI meal capture data sources: reads the stored API key and
/// the configured model, calls the vision client, and maps the response DTO to
/// the domain [AiMealEstimateEntity]. Throws [AiMealCaptureException] with a
/// typed error on any failure.
class AiMealCaptureRepository {
  final GeminiVisionDataSource _visionDataSource;
  final AiApiKeyDataSource _apiKeyDataSource;
  final GetConfigUsecase _getConfigUsecase;

  AiMealCaptureRepository(this._visionDataSource, this._apiKeyDataSource, this._getConfigUsecase);

  Future<AiMealEstimateEntity> estimateMealFromPhoto(Uint8List imageBytes) async {
    final apiKey = await _apiKeyDataSource.getApiKey();
    if (apiKey == null) {
      throw const AiMealCaptureException(AiMealCaptureError.invalidKey);
    }
    final config = await _getConfigUsecase.getConfig();

    final dto = await _visionDataSource.estimateMeal(
      imageBytes: imageBytes,
      apiKey: apiKey,
      model: config.effectiveAiModel,
    );

    final entity = AiEstimateMapper.fromDto(dto);
    if (entity.isEmpty) {
      throw const AiMealCaptureException(AiMealCaptureError.noFood);
    }
    return entity;
  }
}
