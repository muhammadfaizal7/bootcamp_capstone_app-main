import 'package:capstone_app/models/analysis_history.dart';
import 'package:capstone_app/models/child_profile.dart';
import 'package:capstone_app/screens/children/widgets/child_growth_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('profile serializes and reads its stable identifier', () {
    final profile = ChildProfile(
      id: 'child-1',
      name: 'Ayu',
      gender: 'Perempuan',
      createdAt: DateTime(2026, 12, 6),
      isSynced: false,
    );

    final restored = ChildProfile.fromJson(profile.toJson(), profile.id);

    expect(restored.id, 'child-1');
    expect(restored.name, 'Ayu');
    expect(restored.gender, 'Perempuan');
    expect(restored.isSynced, isTrue);
  });

  test('legacy analysis documents remain readable without childId', () {
    final legacyData = {
      'name': 'Ayu',
      'gender': 'Perempuan',
      'ageInMonth': 24,
      'height': 80.5,
      'weight': 0.0,
      'date': DateTime(2026, 12, 6).toIso8601String(),
      'zScore': -1.0,
      'zScoreCategory': 'Normal',
      'is3t': false,
      'recommendation': null,
      'nutritionalStatus': 'Normal',
      'isNewData': false,
    };

    final history = AnalysisHistory.fromJson(legacyData, 'legacy-id');

    expect(history.childId, isNull);
    expect(history.name, 'Ayu');
  });

  testWidgets('growth chart exposes a summary and paints measurement data', (
    tester,
  ) async {
    final measurements = [
      AnalysisHistory(
        childId: 'child-1',
        name: 'Ayu',
        gender: 'Perempuan',
        ageInMonth: 12,
        height: 72,
        weight: 0,
        date: DateTime(2026, 1, 1),
        zScore: -1.2,
        zScoreCategory: 'Normal',
        nutritionalStatus: NutritionalStatus.normal,
      ),
      AnalysisHistory(
        childId: 'child-1',
        name: 'Ayu',
        gender: 'Perempuan',
        ageInMonth: 24,
        height: 80.5,
        weight: 0,
        date: DateTime(2026, 12, 1),
        zScore: -0.8,
        zScoreCategory: 'Normal',
        nutritionalStatus: NutritionalStatus.normal,
      ),
    ];

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: ChildGrowthChart(measurements: measurements)),
      ),
    );

    expect(
      find.descendant(
        of: find.byType(ChildGrowthChart),
        matching: find.byType(CustomPaint),
      ),
      findsOneWidget,
    );
    expect(
      find.bySemanticsLabel(
        'Grafik tren Z-Score tinggi badan menurut usia, 2 pengukuran',
      ),
      findsOneWidget,
    );
  });
}
