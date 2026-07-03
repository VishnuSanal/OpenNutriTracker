part of 'ai_meal_capture_bloc.dart';

abstract class AiMealCaptureState extends Equatable {
  const AiMealCaptureState();

  @override
  List<Object?> get props => [];
}

/// No image chosen yet.
class AiCaptureIdle extends AiMealCaptureState {
  const AiCaptureIdle();
}

/// An image is chosen and ready to be analyzed.
class AiCaptureImageReady extends AiMealCaptureState {
  final Uint8List imageBytes;

  const AiCaptureImageReady(this.imageBytes);

  @override
  List<Object?> get props => [imageBytes];
}

/// The image is being analyzed by the vision API (cancellable).
class AiCaptureAnalyzing extends AiMealCaptureState {
  final Uint8List imageBytes;

  const AiCaptureAnalyzing(this.imageBytes);

  @override
  List<Object?> get props => [imageBytes];
}

/// The estimate is ready for the user to review and edit.
class AiCaptureReview extends AiMealCaptureState {
  final AiMealEstimateEntity estimate;
  final Uint8List imageBytes;

  const AiCaptureReview(this.estimate, this.imageBytes);

  @override
  List<Object?> get props => [estimate, imageBytes];
}

/// The reviewed items are being written to the diary.
class AiCaptureSaving extends AiMealCaptureState {
  final AiMealEstimateEntity estimate;

  const AiCaptureSaving(this.estimate);

  @override
  List<Object?> get props => [estimate];
}

/// All items saved successfully.
class AiCaptureSaved extends AiMealCaptureState {
  const AiCaptureSaved();
}

/// A typed failure occurred; [imageBytes] is kept so the user can retry.
class AiCaptureError extends AiMealCaptureState {
  final AiMealCaptureError error;
  final Uint8List? imageBytes;

  const AiCaptureError(this.error, this.imageBytes);

  @override
  List<Object?> get props => [error, imageBytes];
}
