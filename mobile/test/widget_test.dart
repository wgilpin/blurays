// Basic Flutter widget smoke test.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:blurays_dedup/main.dart';
import 'package:blurays_dedup/database.dart';
import 'package:image_picker/image_picker.dart';

void main() {
  testWidgets('App smoke test', (WidgetTester tester) async {
    // Initialize global dependencies for the test
    db = AppDatabase();
    imagePicker = ImagePicker();

    // Build our app and trigger a frame.
    await tester.pumpWidget(const MyApp());

    // Verify that the main MaterialApp is rendered
    expect(find.byType(MaterialApp), findsOneWidget);
  }, skip: true);
}
