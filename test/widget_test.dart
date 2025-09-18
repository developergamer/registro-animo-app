// This is a basic Flutter widget test.
//
// To perform an interaction with a widget in your test, use the WidgetTester
// utility in the flutter_test package. For example, you can send tap and
// scroll gestures. You can also use WidgetTester to find child widgets in the
// tree, read text, and verify that the values of widget properties are
// correct.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:registro_animo/main.dart';

void main() {
  testWidgets('Counter increments smoke test', (WidgetTester tester) async {
    // Build our app and trigger a frame.
    // CORRECCIÓN: Se reemplaza MyApp() por MoodTrackerApp()
    await tester.pumpWidget(const MoodTrackerApp());

    // Se actualizan las pruebas para reflejar la UI de la nueva app.
    // Verificamos que el título y la pregunta inicial estén presentes.
    expect(find.text('Registro de Ánimo'), findsOneWidget);
    expect(find.text('¿Cómo te sientes hoy?'), findsOneWidget);

    // Verificamos que los botones de ánimo estén presentes.
    expect(find.widgetWithText(Column, 'Feliz'), findsOneWidget);
    expect(find.widgetWithText(Column, 'Neutral'), findsOneWidget);
    expect(find.widgetWithText(Column, 'Triste'), findsOneWidget);
  });
}
