import 'package:capstone_app/models/analysis_history.dart';
import 'package:capstone_app/screens/personalized_recommendation/personalized_recommendation_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('shows the recommendation and follow-up chat composer', (
    tester,
  ) async {
    final history = AnalysisHistory(
      name: 'Anak',
      gender: 'Perempuan',
      ageInMonth: 24,
      height: 80,
      weight: 0,
      date: DateTime(2026, 12, 4),
      zScore: -1,
      zScoreCategory: 'Normal',
      nutritionalStatus: NutritionalStatus.normal,
    );

    await tester.pumpWidget(
      MaterialApp(
        home: PersonalizedRecommendationPage(
          recommendationContent: '<p>Rekomendasi awal</p>',
          analysisHistory: history,
        ),
      ),
    );

    expect(find.text('Rekomendasi awal'), findsOneWidget);
    expect(find.text('Tanya lanjutan'), findsOneWidget);
    expect(find.byType(TextField), findsOneWidget);
    expect(find.byTooltip('Kirim pertanyaan'), findsOneWidget);
  });
}
