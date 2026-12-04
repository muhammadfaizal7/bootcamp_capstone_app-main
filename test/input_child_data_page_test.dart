import 'package:capstone_app/providers/input_child_data_provider.dart';
import 'package:capstone_app/screens/input_child_data/input_child_data_page.dart';
import 'package:capstone_app/services/tf_lite_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

void main() {
  Widget createPage() {
    return ChangeNotifierProvider(
      create: (_) => InputChildDataProvider(TFLiteService()),
      child: const MaterialApp(home: InputChildDataPage()),
    );
  }

  testWidgets('requires explicit selections and accepts decimal height', (
    tester,
  ) async {
    await tester.pumpWidget(createPage());

    final analysisButton = find.widgetWithText(TextButton, 'Analisis');
    expect(tester.widget<TextButton>(analysisButton).onPressed, isNull);

    await tester.enterText(find.byType(TextField).at(0), 'Nama Anak');
    await tester.enterText(find.byType(TextField).at(1), '24');
    await tester.enterText(find.byType(TextField).at(2), '82,5');
    await tester.ensureVisible(find.text('Perempuan'));
    await tester.tap(find.text('Perempuan'));
    await tester.ensureVisible(find.text('Tidak'));
    await tester.tap(find.text('Tidak'));
    await tester.pump();

    expect(tester.widget<TextButton>(analysisButton).onPressed, isNotNull);
  });

  testWidgets('rejects zero height and explains the required value', (
    tester,
  ) async {
    await tester.pumpWidget(createPage());

    await tester.enterText(find.byType(TextField).at(0), 'Nama Anak');
    await tester.enterText(find.byType(TextField).at(1), '24');
    await tester.enterText(find.byType(TextField).at(2), '0');
    await tester.ensureVisible(find.text('Laki - Laki'));
    await tester.tap(find.text('Laki - Laki'));
    await tester.ensureVisible(find.text('Ya'));
    await tester.tap(find.text('Ya'));
    await tester.pump();

    final analysisButton = find.widgetWithText(TextButton, 'Analisis');
    expect(tester.widget<TextButton>(analysisButton).onPressed, isNull);
    expect(find.text('Tinggi badan harus lebih dari 0 cm'), findsOneWidget);
  });
}
