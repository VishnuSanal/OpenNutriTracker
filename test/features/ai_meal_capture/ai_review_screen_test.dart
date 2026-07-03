import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mockito/annotations.dart';
import 'package:opennutritracker/core/domain/usecase/add_intake_usecase.dart';
import 'package:opennutritracker/core/domain/usecase/add_tracked_day_usecase.dart';
import 'package:opennutritracker/core/domain/usecase/get_kcal_goal_usecase.dart';
import 'package:opennutritracker/core/domain/usecase/get_macro_goal_usecase.dart';
import 'package:opennutritracker/features/ai_meal_capture/domain/entity/ai_food_item_entity.dart';
import 'package:opennutritracker/features/ai_meal_capture/domain/entity/ai_meal_estimate_entity.dart';
import 'package:opennutritracker/features/ai_meal_capture/domain/usecase/estimate_meal_from_photo_usecase.dart';
import 'package:opennutritracker/features/ai_meal_capture/presentation/bloc/ai_meal_capture_bloc.dart';
import 'package:opennutritracker/features/ai_meal_capture/presentation/screens/ai_review_screen.dart';
import 'package:opennutritracker/generated/l10n.dart';

import 'ai_review_screen_test.mocks.dart';

@GenerateNiceMocks([
  MockSpec<EstimateMealFromPhotoUsecase>(),
  MockSpec<AddIntakeUsecase>(),
  MockSpec<AddTrackedDayUsecase>(),
  MockSpec<GetKcalGoalUsecase>(),
  MockSpec<GetMacroGoalUsecase>(),
])
void main() {
  AiMealCaptureBloc buildBloc() => AiMealCaptureBloc(
    MockEstimateMealFromPhotoUsecase(),
    MockAddIntakeUsecase(),
    MockAddTrackedDayUsecase(),
    MockGetKcalGoalUsecase(),
    MockGetMacroGoalUsecase(),
  );

  void setTallScreen(WidgetTester tester) {
    // The review screen is a long scrolling form; give the test a tall viewport
    // so the total card and notes below the fold are actually laid out.
    tester.view.physicalSize = const Size(1200, 3000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  }

  Widget wrap(AiMealEstimateEntity estimate) {
    return BlocProvider<AiMealCaptureBloc>(
      create: (_) => buildBloc(),
      child: MaterialApp(
        localizationsDelegates: const [
          S.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        supportedLocales: S.delegate.supportedLocales,
        home: AiReviewScreen(estimate: estimate, day: DateTime(2026, 7, 2)),
      ),
    );
  }

  const twoItems = AiMealEstimateEntity(
    items: [
      AiFoodItemEntity(
        name: 'grilled chicken',
        quantity: 150,
        unit: 'g',
        kcal: 200,
        carbsG: 0,
        fatG: 5,
        proteinG: 40,
        confidence: 0.8,
      ),
      AiFoodItemEntity(
        name: 'white rice',
        quantity: 100,
        unit: 'g',
        kcal: 130,
        carbsG: 28,
        fatG: 0,
        proteinG: 3,
        confidence: 0.3,
      ),
    ],
    notes: 'Portion estimated from plate size.',
  );

  testWidgets('renders each detected item and the notes', (tester) async {
    setTallScreen(tester);
    await tester.pumpWidget(wrap(twoItems));
    await tester.pumpAndSettle();

    expect(find.text('grilled chicken'), findsOneWidget);
    expect(find.text('white rice'), findsOneWidget);
    expect(find.text('Portion estimated from plate size.'), findsOneWidget);
  });

  testWidgets('surfaces low-confidence items', (tester) async {
    setTallScreen(tester);
    await tester.pumpWidget(wrap(twoItems));
    await tester.pumpAndSettle();

    // Only the 0.3-confidence rice should carry the low-confidence hint.
    expect(find.text(S.current.aiReviewLowConfidenceLabel), findsOneWidget);
  });

  testWidgets('shows the running total (330 kcal) and recomputes on delete', (tester) async {
    setTallScreen(tester);
    await tester.pumpWidget(wrap(twoItems));
    await tester.pumpAndSettle();

    // 200 + 130 = 330 kcal total.
    expect(find.text('330 ${S.current.aiReviewItemKcalLabel}'), findsOneWidget);

    // Delete the rice (130 kcal) → total becomes 200.
    await tester.tap(find.byIcon(Icons.delete_outline).last);
    await tester.pumpAndSettle();

    expect(find.text('200 ${S.current.aiReviewItemKcalLabel}'), findsOneWidget);
    expect(find.text('white rice'), findsNothing);
  });

  testWidgets('blocks saving when there are no items', (tester) async {
    setTallScreen(tester);
    const empty = AiMealEstimateEntity(items: [], notes: null);
    await tester.pumpWidget(wrap(empty));
    await tester.pumpAndSettle();

    final saveButton = tester.widget<FilledButton>(find.widgetWithText(FilledButton, S.current.aiReviewSaveButton));
    expect(saveButton.onPressed, isNull);
    expect(find.text(S.current.aiReviewNoItemsLabel), findsOneWidget);
  });
}
