import 'dart:typed_data';

import 'package:opennutritracker/features/ai_meal_capture/data/repository/ai_meal_capture_repository.dart';
import 'package:opennutritracker/features/ai_meal_capture/domain/entity/ai_meal_estimate_entity.dart';

/// Estimates the nutrition of a meal from a photo. Delegates to the repository
/// and returns the domain estimate, or throws an
/// [AiMealCaptureException] carrying a typed error for the caller to translate.
class EstimateMealFromPhotoUsecase {
  final AiMealCaptureRepository _repository;

  EstimateMealFromPhotoUsecase(this._repository);

  Future<AiMealEstimateEntity> estimateMealFromPhoto(Uint8List imageBytes) {
    return _repository.estimateMealFromPhoto(imageBytes);
  }
}
