part of 'ai_meal_capture_bloc.dart';

abstract class AiMealCaptureEvent extends Equatable {
  const AiMealCaptureEvent();

  @override
  List<Object?> get props => [];
}

/// A photo has been taken or picked and is ready to analyze.
class AiImageSelected extends AiMealCaptureEvent {
  final Uint8List imageBytes;

  const AiImageSelected(this.imageBytes);

  @override
  List<Object?> get props => [imageBytes];
}

/// The user tapped "Analyze"; send the current image to the vision API.
class AiAnalyzeRequested extends AiMealCaptureEvent {
  const AiAnalyzeRequested();
}

/// The user cancelled the in-flight analysis; return to the ready state.
class AiAnalysisCancelled extends AiMealCaptureEvent {
  const AiAnalysisCancelled();
}

/// Reset the flow back to idle (e.g. after retaking a photo from scratch).
class AiCaptureReset extends AiMealCaptureEvent {
  const AiCaptureReset();
}

/// Save the reviewed estimate to the diary under [type] on [date].
class AiSaveRequested extends AiMealCaptureEvent {
  final AiMealEstimateEntity estimate;
  final IntakeTypeEntity type;
  final DateTime date;

  const AiSaveRequested(this.estimate, this.type, this.date);

  @override
  List<Object?> get props => [estimate, type, date];
}
