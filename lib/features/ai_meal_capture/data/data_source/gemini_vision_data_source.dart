import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:logging/logging.dart';
import 'package:opennutritracker/features/ai_meal_capture/data/data_source/meal_image_resizer.dart';
import 'package:opennutritracker/features/ai_meal_capture/data/dto/ai_meal_estimate_dto.dart';
import 'package:opennutritracker/features/ai_meal_capture/domain/entity/ai_meal_capture_error.dart';

/// Calls the Google Gemini `generateContent` API to turn one meal photo into a
/// structured [AiMealEstimateDTO]. The user's API key is passed per call in the
/// `x-goog-api-key` header (never in the URL) and is NEVER logged or reported.
/// Errors are mapped to a typed [AiMealCaptureException] so the UI can show a
/// friendly message.
class GeminiVisionDataSource {
  static const _endpointBase = 'https://generativelanguage.googleapis.com/v1beta/models';
  static const _timeout = Duration(seconds: 60);

  final _log = Logger('GeminiVisionDataSource');
  final MealImageResizer _resizer;
  final http.Client _client;

  GeminiVisionDataSource(this._resizer, {http.Client? client}) : _client = client ?? http.Client();

  static const _systemPrompt = '''
You are a nutrition-estimation assistant. You receive one photo of food and
return a structured estimate of what it contains.

Rules:
- Identify each visually distinct food/drink item.
- Estimate portion size from visual cues (plate/bowl size, utensils, hand, packaging).
- For each item give: name, quantity, unit, calories (kcal), protein (g), carbs (g), fat (g),
  and a confidence from 0 to 1.
- Be honest about uncertainty: use lower confidence and explain assumptions in "notes".
- If the image contains no food, return an empty "items" array and explain in "notes".
- Output ONLY a single valid JSON object with this shape:
  {"items":[{"name":string,"quantity":number,"unit":string,"calories_kcal":number,
  "protein_g":number,"carbs_g":number,"fat_g":number,"confidence":number}],"notes":string}
  No markdown, no commentary, no code fences.''';

  static const _userPrompt = 'Analyze this meal photo and return the JSON estimate.';

  /// Resizes [imageBytes], sends it to `generateContent` using [apiKey] and
  /// [model], and returns the parsed estimate. Throws [AiMealCaptureException]
  /// on any failure.
  Future<AiMealEstimateDTO> estimateMeal({
    required Uint8List imageBytes,
    required String apiKey,
    required String model,
  }) async {
    if (apiKey.trim().isEmpty) {
      throw const AiMealCaptureException(AiMealCaptureError.invalidKey);
    }

    final Uint8List jpegBytes;
    try {
      jpegBytes = await _resizer.resizeToJpeg(imageBytes);
    } catch (e) {
      _log.warning('Image resize failed');
      throw const AiMealCaptureException(AiMealCaptureError.unknown, 'resize failed');
    }

    final body = buildRequestBody(base64Encode(jpegBytes));

    http.Response response;
    try {
      response = await _client
          .post(
            buildEndpoint(model),
            headers: {'content-type': 'application/json', 'x-goog-api-key': apiKey},
            body: jsonEncode(body),
          )
          .timeout(_timeout);
    } on TimeoutException {
      _log.warning('Gemini request timed out');
      throw const AiMealCaptureException(AiMealCaptureError.network, 'timeout');
    } on SocketException {
      _log.warning('Gemini request network error');
      throw const AiMealCaptureException(AiMealCaptureError.network, 'socket');
    } catch (e) {
      _log.warning('Gemini request failed to send');
      throw const AiMealCaptureException(AiMealCaptureError.network);
    }

    if (response.statusCode != 200) {
      // Log only the status code — never the body, which may echo the request.
      _log.warning('Gemini API returned ${response.statusCode}');
      throw AiMealCaptureException(mapStatusCode(response.statusCode));
    }

    return parseResponseBody(response.body);
  }

  /// Builds the `generateContent` endpoint URI for [model]. The API key travels
  /// in the `x-goog-api-key` header, not the query string, so it never lands in
  /// a URL that could be logged by a proxy.
  static Uri buildEndpoint(String model) {
    return Uri.parse('$_endpointBase/$model:generateContent');
  }

  /// Builds the `generateContent` request body. The image part comes before the
  /// text part, and `responseMimeType: application/json` asks Gemini to emit a
  /// bare JSON object (we still parse defensively in case it doesn't).
  static Map<String, dynamic> buildRequestBody(String base64Jpeg) {
    return {
      'system_instruction': {
        'parts': [
          {'text': _systemPrompt},
        ],
      },
      'contents': [
        {
          'role': 'user',
          'parts': [
            {
              'inline_data': {'mime_type': 'image/jpeg', 'data': base64Jpeg},
            },
            {'text': _userPrompt},
          ],
        },
      ],
      'generationConfig': {'temperature': 0, 'responseMimeType': 'application/json'},
    };
  }

  /// Maps an HTTP status code to a typed error. Gemini answers 400
  /// (`API_KEY_INVALID`) or 403 (`PERMISSION_DENIED`) for key problems,
  /// 429 (`RESOURCE_EXHAUSTED`) when rate limited, everything else → unknown.
  static AiMealCaptureError mapStatusCode(int statusCode) {
    switch (statusCode) {
      case 400:
      case 401:
      case 403:
        return AiMealCaptureError.invalidKey;
      case 429:
        return AiMealCaptureError.rateLimited;
      default:
        return AiMealCaptureError.unknown;
    }
  }

  /// Parses a successful `generateContent` response body into a DTO. Pulls the
  /// candidate text, defensively extracts the outermost JSON object, and decodes
  /// it. Throws [AiMealCaptureException.malformed] when nothing usable is found.
  static AiMealEstimateDTO parseResponseBody(String responseBody) {
    final text = extractTextFromResponse(responseBody);
    final jsonMap = extractJsonObject(text);
    try {
      return AiMealEstimateDTO.fromJson(jsonMap);
    } catch (_) {
      throw const AiMealCaptureException(AiMealCaptureError.malformed, 'schema');
    }
  }

  /// Concatenates every `text` part of the first candidate in a
  /// `generateContent` response. Does NOT index `parts[0]` blindly — a candidate
  /// can lead with other part types. A response with no candidates (e.g. a
  /// safety block) is treated as malformed.
  static String extractTextFromResponse(String responseBody) {
    final Map<String, dynamic> decoded;
    try {
      decoded = jsonDecode(responseBody) as Map<String, dynamic>;
    } catch (_) {
      throw const AiMealCaptureException(AiMealCaptureError.malformed, 'not json');
    }
    final candidates = decoded['candidates'];
    if (candidates is! List || candidates.isEmpty) {
      throw const AiMealCaptureException(AiMealCaptureError.malformed, 'no candidates');
    }
    final first = candidates.first;
    final content = first is Map ? first['content'] : null;
    final parts = content is Map ? content['parts'] : null;
    if (parts is! List) {
      throw const AiMealCaptureException(AiMealCaptureError.malformed, 'no parts');
    }
    final buffer = StringBuffer();
    for (final part in parts) {
      if (part is Map && part['text'] is String) {
        buffer.write(part['text'] as String);
      }
    }
    final text = buffer.toString();
    if (text.trim().isEmpty) {
      throw const AiMealCaptureException(AiMealCaptureError.malformed, 'empty text');
    }
    return text;
  }

  /// Defensively extracts the outermost JSON object from arbitrary model text:
  /// locate the first `{` and the last `}` and decode what's between them. This
  /// survives stray prose, code fences, or trailing commentary around the JSON.
  static Map<String, dynamic> extractJsonObject(String text) {
    final start = text.indexOf('{');
    final end = text.lastIndexOf('}');
    if (start == -1 || end == -1 || end < start) {
      throw const AiMealCaptureException(AiMealCaptureError.malformed, 'no object');
    }
    final jsonSlice = text.substring(start, end + 1);
    try {
      final decoded = jsonDecode(jsonSlice);
      if (decoded is Map<String, dynamic>) return decoded;
      throw const AiMealCaptureException(AiMealCaptureError.malformed, 'not object');
    } on FormatException {
      throw const AiMealCaptureException(AiMealCaptureError.malformed, 'decode');
    }
  }
}
