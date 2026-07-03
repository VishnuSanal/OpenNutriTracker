import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mockito/annotations.dart';
import 'package:mockito/mockito.dart';
import 'package:opennutritracker/core/domain/entity/app_theme_entity.dart';
import 'package:opennutritracker/core/domain/entity/config_entity.dart';
import 'package:opennutritracker/core/domain/usecase/get_config_usecase.dart';
import 'package:opennutritracker/core/presentation/widgets/add_item_bottom_sheet.dart';
import 'package:opennutritracker/core/utils/locator.dart';
import 'package:opennutritracker/features/ai_meal_capture/data/data_source/ai_api_key_data_source.dart';
import 'package:opennutritracker/generated/l10n.dart';

import 'ai_capture_entry_point_test.mocks.dart';

@GenerateNiceMocks([MockSpec<GetConfigUsecase>(), MockSpec<AiApiKeyDataSource>()])
void main() {
  late MockGetConfigUsecase config;
  late MockAiApiKeyDataSource apiKey;

  ConfigEntity configWith({bool consent = false}) =>
      ConfigEntity(false, false, false, AppThemeEntity.system, aiConsentGiven: consent);

  setUp(() {
    config = MockGetConfigUsecase();
    apiKey = MockAiApiKeyDataSource();
    if (locator.isRegistered<GetConfigUsecase>()) {
      locator.unregister<GetConfigUsecase>();
    }
    if (locator.isRegistered<AiApiKeyDataSource>()) {
      locator.unregister<AiApiKeyDataSource>();
    }
    locator.registerSingleton<GetConfigUsecase>(config);
    locator.registerSingleton<AiApiKeyDataSource>(apiKey);
  });

  tearDown(() {
    locator.unregister<GetConfigUsecase>();
    locator.unregister<AiApiKeyDataSource>();
  });

  Widget wrap() => MaterialApp(
    localizationsDelegates: const [S.delegate],
    supportedLocales: S.delegate.supportedLocales,
    home: Scaffold(body: AddItemBottomSheet(day: DateTime(2026, 7, 2))),
  );

  testWidgets('hidden when consent given but no API key', (tester) async {
    when(config.getConfig()).thenAnswer((_) async => configWith(consent: true));
    when(apiKey.hasApiKey()).thenAnswer((_) async => false);

    await tester.pumpWidget(wrap());
    await tester.pumpAndSettle();

    expect(find.text(S.current.addItemAiCaptureLabel), findsNothing);
    // The regular meal tiles still render.
    expect(find.text(S.current.breakfastLabel), findsOneWidget);
  });

  testWidgets('hidden when key present but consent not given', (tester) async {
    when(config.getConfig()).thenAnswer((_) async => configWith(consent: false));
    when(apiKey.hasApiKey()).thenAnswer((_) async => true);

    await tester.pumpWidget(wrap());
    await tester.pumpAndSettle();

    expect(find.text(S.current.addItemAiCaptureLabel), findsNothing);
  });

  testWidgets('shown when both consent and API key are present', (tester) async {
    when(config.getConfig()).thenAnswer((_) async => configWith(consent: true));
    when(apiKey.hasApiKey()).thenAnswer((_) async => true);

    await tester.pumpWidget(wrap());
    await tester.pumpAndSettle();

    expect(find.text(S.current.addItemAiCaptureLabel), findsOneWidget);
  });
}
