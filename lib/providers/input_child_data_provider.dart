import 'dart:math';

import 'package:capstone_app/models/analysis_history.dart';
import 'package:capstone_app/models/child_profile.dart';
import 'package:capstone_app/services/tf_lite_service.dart';
import 'package:capstone_app/utils/ui_state.dart';
import 'package:flutter/material.dart';

import '../models/lms_data.dart';
import '../utils/lms_boy_constants.dart';
import '../utils/lms_girl_constants.dart';

class InputChildDataProvider extends ChangeNotifier {
  final TFLiteService _tfLiteService;
  final ChildProfile? childProfile;

  InputChildDataProvider(this._tfLiteService, {this.childProfile}) {
    if (childProfile != null) {
      _selectedGender = childProfile!.gender == 'Perempuan' ? 1 : 0;
    }
  }

  bool _isAgeInputValid = false;

  bool get isAgeInputValid => _isAgeInputValid;

  bool _isFormCompleted = false;

  bool get isFormCompleted => _isFormCompleted;

  int? _selectedGender;

  int? get selectedGender => _selectedGender;

  bool? _is3t;

  bool? get is3t => _is3t;

  UiState<AnalysisHistory> _uiState = UiNoneState();

  UiState<AnalysisHistory> get uiState => _uiState;

  void changeSelectedGender(int value) {
    _selectedGender = value;
    notifyListeners();
  }

  void changeIs3t(bool value) {
    _is3t = value;
    notifyListeners();
  }

  void changeIsAgeInputValid(bool value) {
    _isAgeInputValid = value;
    notifyListeners();
  }

  void changeFormCompletionStatus(bool status) {
    _isFormCompleted = status;
    notifyListeners();
  }

  Future<void> startAnalyze(
    String name,
    String ageInMonth,
    String height,
  ) async {
    _uiState = UiLoadingState();
    notifyListeners();

    try {
      final selectedGender = _selectedGender;
      final is3t = _is3t;
      if (selectedGender == null || is3t == null) {
        throw const FormatException(
          'Pilih jenis kelamin dan status daerah 3T terlebih dahulu.',
        );
      }

      final age = int.parse(ageInMonth);
      final heightInCm = double.parse(height.replaceAll(',', '.'));

      await _tfLiteService.loadModel();
      final inferenceResult = await _tfLiteService.predict(
        ageIntMonth: age,
        gender: selectedGender,
        height: heightInCm,
      );

      final zScore = _calculateZScore(
        ageInMonth: age,
        gender: selectedGender,
        height: heightInCm,
      );

      final analysisHistory = AnalysisHistory(
        childId: childProfile?.id,
        name: childProfile?.name ?? name.trim(),
        gender: selectedGender == 0 ? 'Laki - Laki' : 'Perempuan',
        ageInMonth: age,
        height: heightInCm,
        weight: 0,
        date: DateTime.now(),
        zScore: zScore,
        zScoreCategory: inferenceResult,
        is3t: is3t,
        recommendation: null,
        nutritionalStatus: inferenceResult.toNutritionalStatus(),
        isNewData: true,
      );

      _uiState = UiSuccessState(analysisHistory);
    } catch (e) {
      _uiState = UiErrorState('Terjadi Kesalahan', e.toString());
    } finally {
      notifyListeners();
    }
  }

  void resetState() {
    _uiState = UiNoneState();
    notifyListeners();
  }

  double _calculateZScore({
    required int ageInMonth,
    required int gender,
    required double height,
  }) {
    final selectedLmsDataJson = gender == 0 ? lmsBoys : lmsGirls;
    final lmsData = selectedLmsDataJson
        .map((data) => LmsData.fromJson(data))
        .toList();

    final LmsData matchingLmsData = lmsData.firstWhere(
      (data) => data.month == ageInMonth,
    );

    final double L = matchingLmsData.l;
    final double M = matchingLmsData.m;
    final double S = matchingLmsData.s;

    double zScore;

    if (L != 0) {
      zScore = (pow(height / M, L) - 1) / (L * S);
    } else {
      zScore = log(height / M) / S;
    }

    return double.parse(zScore.toStringAsFixed(2));
  }
}
