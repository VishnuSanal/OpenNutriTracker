import 'package:flutter/widgets.dart';
import 'package:opennutritracker/features/ai_meal_capture/domain/entity/ai_meal_capture_error.dart';
import 'package:opennutritracker/generated/l10n.dart';

/// Maps a typed [AiMealCaptureError] to a localized, user-friendly message.
String aiErrorMessage(BuildContext context, AiMealCaptureError error) {
  final s = S.of(context);
  switch (error) {
    case AiMealCaptureError.invalidKey:
      return s.aiErrorInvalidKey;
    case AiMealCaptureError.rateLimited:
      return s.aiErrorRateLimited;
    case AiMealCaptureError.network:
      return s.aiErrorNetwork;
    case AiMealCaptureError.noFood:
      return s.aiErrorNoFood;
    case AiMealCaptureError.malformed:
      return s.aiErrorMalformed;
    case AiMealCaptureError.unknown:
      return s.aiErrorUnknown;
  }
}
