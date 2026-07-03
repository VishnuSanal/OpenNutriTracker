/// Typed failure categories for the AI meal capture flow. Each maps to a
/// specific, user-friendly message on the UI (see the l10n strings) rather
/// than surfacing a raw exception or crashing.
enum AiMealCaptureError {
  /// Missing or invalid API key (HTTP 401 / 403, or no key stored).
  invalidKey,

  /// Rate limited by the API (HTTP 429).
  rateLimited,

  /// Network error, timeout, or the device is offline.
  network,

  /// The request succeeded but the model detected no food in the photo.
  noFood,

  /// The response could not be parsed into a valid estimate.
  malformed,

  /// Any other unexpected failure.
  unknown,
}

/// Thrown by the AI meal capture data/domain layers carrying a typed
/// [AiMealCaptureError] so the presentation layer can pick the right message.
/// Never carries the API key or image bytes — safe to log.
class AiMealCaptureException implements Exception {
  final AiMealCaptureError error;
  final String? debugMessage;

  const AiMealCaptureException(this.error, [this.debugMessage]);

  @override
  String toString() => 'AiMealCaptureException(${error.name}${debugMessage != null ? ': $debugMessage' : ''})';
}
