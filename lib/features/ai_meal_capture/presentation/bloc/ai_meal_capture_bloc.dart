import 'dart:typed_data';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:logging/logging.dart';
import 'package:opennutritracker/core/domain/entity/intake_entity.dart';
import 'package:opennutritracker/core/domain/entity/intake_type_entity.dart';
import 'package:opennutritracker/core/domain/usecase/add_intake_usecase.dart';
import 'package:opennutritracker/core/domain/usecase/add_tracked_day_usecase.dart';
import 'package:opennutritracker/core/domain/usecase/get_kcal_goal_usecase.dart';
import 'package:opennutritracker/core/domain/usecase/get_macro_goal_usecase.dart';
import 'package:opennutritracker/features/ai_meal_capture/domain/ai_intake_mapper.dart';
import 'package:opennutritracker/features/ai_meal_capture/domain/entity/ai_meal_capture_error.dart';
import 'package:opennutritracker/features/ai_meal_capture/domain/entity/ai_meal_estimate_entity.dart';
import 'package:opennutritracker/features/ai_meal_capture/domain/usecase/estimate_meal_from_photo_usecase.dart';

part 'ai_meal_capture_event.dart';

part 'ai_meal_capture_state.dart';

/// Drives the AI meal capture flow:
/// Idle → ImageReady → Analyzing → Review → Saving → Saved, plus Error(type).
/// The image bytes are held on the bloc so events don't have to re-thread them.
class AiMealCaptureBloc extends Bloc<AiMealCaptureEvent, AiMealCaptureState> {
  final log = Logger('AiMealCaptureBloc');

  final EstimateMealFromPhotoUsecase _estimateUsecase;
  final AddIntakeUsecase _addIntakeUsecase;
  final AddTrackedDayUsecase _addTrackedDayUsecase;
  final GetKcalGoalUsecase _getKcalGoalUsecase;
  final GetMacroGoalUsecase _getMacroGoalUsecase;

  Uint8List? _imageBytes;

  /// Monotonic token used to ignore the result of an analysis the user has
  /// cancelled or superseded (the http request itself cannot be aborted).
  int _analysisToken = 0;

  AiMealCaptureBloc(
    this._estimateUsecase,
    this._addIntakeUsecase,
    this._addTrackedDayUsecase,
    this._getKcalGoalUsecase,
    this._getMacroGoalUsecase,
  ) : super(const AiCaptureIdle()) {
    on<AiImageSelected>((event, emit) {
      _imageBytes = event.imageBytes;
      emit(AiCaptureImageReady(event.imageBytes));
    });

    on<AiAnalyzeRequested>((event, emit) async {
      final bytes = _imageBytes;
      if (bytes == null) return;
      final token = ++_analysisToken;
      emit(AiCaptureAnalyzing(bytes));
      try {
        final estimate = await _estimateUsecase.estimateMealFromPhoto(bytes);
        if (token != _analysisToken) return; // cancelled / superseded
        emit(AiCaptureReview(estimate, bytes));
      } on AiMealCaptureException catch (e) {
        if (token != _analysisToken) return;
        log.info('AI analysis failed: ${e.error.name}');
        emit(AiCaptureError(e.error, bytes));
      } catch (e) {
        if (token != _analysisToken) return;
        log.info('AI analysis failed with an unexpected error');
        emit(AiCaptureError(AiMealCaptureError.unknown, bytes));
      }
    });

    on<AiAnalysisCancelled>((event, emit) {
      _analysisToken++; // invalidate any in-flight analysis
      final bytes = _imageBytes;
      if (bytes != null) {
        emit(AiCaptureImageReady(bytes));
      } else {
        emit(const AiCaptureIdle());
      }
    });

    on<AiCaptureReset>((event, emit) {
      _imageBytes = null;
      _analysisToken++;
      emit(const AiCaptureIdle());
    });

    on<AiSaveRequested>((event, emit) async {
      emit(AiCaptureSaving(event.estimate));
      try {
        for (final item in event.estimate.items) {
          final intake = AiIntakeMapper.toIntake(item, event.type, event.date);
          await _addIntakeUsecase.addIntake(intake);
          await _updateTrackedDay(intake, event.date);
        }
        emit(const AiCaptureSaved());
      } catch (e) {
        log.warning('AI meal save failed');
        emit(AiCaptureError(AiMealCaptureError.unknown, _imageBytes));
      }
    });
  }

  /// Mirrors `MealDetailBloc._updateTrackedDay`: ensures the tracked-day row
  /// exists (creating it with the day's goals if needed) then adds the intake's
  /// calories and macros to the running totals.
  Future<void> _updateTrackedDay(IntakeEntity intake, DateTime day) async {
    final hasTrackedDay = await _addTrackedDayUsecase.hasTrackedDay(day);
    if (!hasTrackedDay) {
      final totalKcalGoal = await _getKcalGoalUsecase.getKcalGoal();
      final totalCarbsGoal = await _getMacroGoalUsecase.getCarbsGoal(totalKcalGoal);
      final totalFatGoal = await _getMacroGoalUsecase.getFatsGoal(totalKcalGoal);
      final totalProteinGoal = await _getMacroGoalUsecase.getProteinsGoal(totalKcalGoal);
      await _addTrackedDayUsecase.addNewTrackedDay(day, totalKcalGoal, totalCarbsGoal, totalFatGoal, totalProteinGoal);
    }
    await _addTrackedDayUsecase.addDayCaloriesTracked(day, intake.totalKcal);
    await _addTrackedDayUsecase.addDayMacrosTracked(
      day,
      carbsTracked: intake.totalCarbsGram,
      fatTracked: intake.totalFatsGram,
      proteinTracked: intake.totalProteinsGram,
    );
  }
}
