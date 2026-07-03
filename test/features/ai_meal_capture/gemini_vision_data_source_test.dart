import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:opennutritracker/features/ai_meal_capture/data/data_source/gemini_vision_data_source.dart';
import 'package:opennutritracker/features/ai_meal_capture/data/data_source/meal_image_resizer.dart';
import 'package:opennutritracker/features/ai_meal_capture/domain/entity/ai_meal_capture_error.dart';

/// Resizer that skips the platform image codec and returns the bytes as-is so
/// the data source can be exercised in a plain unit test.
class _PassthroughResizer extends MealImageResizer {
  @override
  Future<Uint8List> resizeToJpeg(Uint8List imageBytes) async => imageBytes;
}

/// Wraps [text] in a minimal Gemini `generateContent` response envelope.
String _responseWithText(String text) => jsonEncode({
  'candidates': [
    {
      'content': {
        'parts': [
          {'text': text},
        ],
      },
    },
  ],
});

const _validInnerJson =
    '{"items":[{"name":"apple","quantity":1,"unit":"piece",'
    '"calories_kcal":95,"protein_g":0.5,"carbs_g":25,"fat_g":0.3,'
    '"confidence":0.8}],"notes":"one apple"}';

void main() {
  final bytes = Uint8List.fromList([1, 2, 3]);

  group('mapStatusCode', () {
    test('400/401/403 -> invalidKey', () {
      expect(GeminiVisionDataSource.mapStatusCode(400), AiMealCaptureError.invalidKey);
      expect(GeminiVisionDataSource.mapStatusCode(401), AiMealCaptureError.invalidKey);
      expect(GeminiVisionDataSource.mapStatusCode(403), AiMealCaptureError.invalidKey);
    });
    test('429 -> rateLimited', () {
      expect(GeminiVisionDataSource.mapStatusCode(429), AiMealCaptureError.rateLimited);
    });
    test('other -> unknown', () {
      expect(GeminiVisionDataSource.mapStatusCode(500), AiMealCaptureError.unknown);
    });
  });

  group('buildEndpoint', () {
    test('targets generateContent for the given model', () {
      final uri = GeminiVisionDataSource.buildEndpoint('gemini-2.5-flash');
      expect(uri.toString(), contains('gemini-2.5-flash:generateContent'));
      expect(uri.host, 'generativelanguage.googleapis.com');
      // The API key must never travel in the URL.
      expect(uri.query, isEmpty);
    });
  });

  group('extractJsonObject (defensive)', () {
    test('extracts JSON surrounded by prose', () {
      final map = GeminiVisionDataSource.extractJsonObject('Here is your estimate: {"items":[]} hope it helps!');
      expect(map['items'], isEmpty);
    });

    test('extracts JSON wrapped in code fences', () {
      final map = GeminiVisionDataSource.extractJsonObject('```json\n{"items":[],"notes":"x"}\n```');
      expect(map['notes'], 'x');
    });

    test('extracts JSON with trailing commentary', () {
      final map = GeminiVisionDataSource.extractJsonObject('{"a":1}\n\nNote: values are approximate.');
      expect(map['a'], 1);
    });

    test('throws malformed when there is no object', () {
      expect(
        () => GeminiVisionDataSource.extractJsonObject('no json here'),
        throwsA(isA<AiMealCaptureException>().having((e) => e.error, 'error', AiMealCaptureError.malformed)),
      );
    });
  });

  group('extractTextFromResponse', () {
    test('reads the text part, ignoring a leading non-text part', () {
      final body = jsonEncode({
        'candidates': [
          {
            'content': {
              'parts': [
                {'inlineData': 'ignored'},
                {'text': 'hello'},
              ],
            },
          },
        ],
      });
      expect(GeminiVisionDataSource.extractTextFromResponse(body), 'hello');
    });

    test('throws malformed when the body is not JSON', () {
      expect(() => GeminiVisionDataSource.extractTextFromResponse('<html>'), throwsA(isA<AiMealCaptureException>()));
    });

    test('throws malformed when there are no candidates (e.g. safety block)', () {
      final body = jsonEncode({'candidates': <dynamic>[]});
      expect(() => GeminiVisionDataSource.extractTextFromResponse(body), throwsA(isA<AiMealCaptureException>()));
    });
  });

  group('parseResponseBody', () {
    test('parses a valid response into a DTO', () {
      final dto = GeminiVisionDataSource.parseResponseBody(_responseWithText(_validInnerJson));
      expect(dto.items, hasLength(1));
      expect(dto.items!.first.name, 'apple');
      expect(dto.items!.first.caloriesKcal, 95);
      expect(dto.notes, 'one apple');
    });

    test('throws malformed on a text part without JSON', () {
      expect(
        () => GeminiVisionDataSource.parseResponseBody(_responseWithText('sorry, I could not read the image')),
        throwsA(isA<AiMealCaptureException>().having((e) => e.error, 'error', AiMealCaptureError.malformed)),
      );
    });
  });

  group('buildRequestBody', () {
    test('puts the image part before the text part', () {
      final body = GeminiVisionDataSource.buildRequestBody('BASE64');
      final parts = (body['contents'] as List).first['parts'] as List;
      expect(parts.first.containsKey('inline_data'), isTrue);
      expect(parts.last.containsKey('text'), isTrue);
      expect(parts.first['inline_data']['data'], 'BASE64');
    });

    test('requests a JSON response mime type', () {
      final body = GeminiVisionDataSource.buildRequestBody('BASE64');
      expect(body['generationConfig']['responseMimeType'], 'application/json');
    });
  });

  group('estimateMeal', () {
    test('returns a DTO on a 200 response and passes the key in the header', () async {
      final client = MockClient((req) async {
        expect(req.headers['x-goog-api-key'], 'my-key');
        expect(req.url.toString(), contains('gemini-2.5-flash:generateContent'));
        return http.Response(_responseWithText(_validInnerJson), 200);
      });
      final ds = GeminiVisionDataSource(_PassthroughResizer(), client: client);
      final dto = await ds.estimateMeal(imageBytes: bytes, apiKey: 'my-key', model: 'gemini-2.5-flash');
      expect(dto.items!.first.name, 'apple');
    });

    test('maps 400 to invalidKey', () async {
      final client = MockClient((req) async => http.Response('bad key', 400));
      final ds = GeminiVisionDataSource(_PassthroughResizer(), client: client);
      await expectLater(
        ds.estimateMeal(imageBytes: bytes, apiKey: 'bad', model: 'gemini-2.5-flash'),
        throwsA(isA<AiMealCaptureException>().having((e) => e.error, 'error', AiMealCaptureError.invalidKey)),
      );
    });

    test('maps 429 to rateLimited', () async {
      final client = MockClient((req) async => http.Response('slow', 429));
      final ds = GeminiVisionDataSource(_PassthroughResizer(), client: client);
      await expectLater(
        ds.estimateMeal(imageBytes: bytes, apiKey: 'k', model: 'gemini-2.5-flash'),
        throwsA(isA<AiMealCaptureException>().having((e) => e.error, 'error', AiMealCaptureError.rateLimited)),
      );
    });

    test('maps a timeout to a network error', () async {
      final client = MockClient((req) async => throw TimeoutException('slow'));
      final ds = GeminiVisionDataSource(_PassthroughResizer(), client: client);
      await expectLater(
        ds.estimateMeal(imageBytes: bytes, apiKey: 'k', model: 'gemini-2.5-flash'),
        throwsA(isA<AiMealCaptureException>().having((e) => e.error, 'error', AiMealCaptureError.network)),
      );
    });

    test('rejects an empty API key before any request', () async {
      var called = false;
      final client = MockClient((req) async {
        called = true;
        return http.Response('', 200);
      });
      final ds = GeminiVisionDataSource(_PassthroughResizer(), client: client);
      await expectLater(
        ds.estimateMeal(imageBytes: bytes, apiKey: '  ', model: 'm'),
        throwsA(isA<AiMealCaptureException>().having((e) => e.error, 'error', AiMealCaptureError.invalidKey)),
      );
      expect(called, isFalse);
    });
  });
}
