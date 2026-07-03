import 'dart:typed_data';

import 'package:flutter_image_compress/flutter_image_compress.dart';

/// Resizes and re-encodes a captured/picked photo before it is sent to the
/// vision API. Keeping the long edge ≤ [maxLongEdge] px at [jpegQuality] keeps
/// token count, latency, and cost down — the API auto-downscales larger images
/// anyway, so sending anything bigger only wastes bandwidth.
class MealImageResizer {
  static const int maxLongEdge = 1568;
  static const int jpegQuality = 80;

  /// Pure helper: given a source image's [width] × [height], returns the target
  /// dimensions scaled so the long edge is ≤ [maxEdge], preserving aspect ratio
  /// and never upscaling. Extracted for unit testing without a platform codec.
  static ({int width, int height}) computeTargetDimensions(int width, int height, {int maxEdge = maxLongEdge}) {
    if (width <= 0 || height <= 0) return (width: width, height: height);
    final longEdge = width > height ? width : height;
    if (longEdge <= maxEdge) return (width: width, height: height);
    final scale = maxEdge / longEdge;
    // Round and clamp to at least 1px so a very tall/wide image never
    // collapses an edge to zero.
    final scaledW = (width * scale).round().clamp(1, width);
    final scaledH = (height * scale).round().clamp(1, height);
    return (width: scaledW, height: scaledH);
  }

  /// Resizes [imageBytes] so its long edge is ≤ [maxLongEdge] and re-encodes it
  /// as JPEG at [jpegQuality]. `flutter_image_compress` preserves aspect ratio
  /// and only downscales when a dimension exceeds the bound.
  Future<Uint8List> resizeToJpeg(Uint8List imageBytes) async {
    return FlutterImageCompress.compressWithList(
      imageBytes,
      minWidth: maxLongEdge,
      minHeight: maxLongEdge,
      quality: jpegQuality,
      format: CompressFormat.jpeg,
    );
  }
}
