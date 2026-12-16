import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_office/features/documents/presentation/document_providers.dart';
import 'package:my_office/features/documents/presentation/widgets/upload_widgets.dart';

Widget _box(double fraction, {int current = 1}) => MaterialApp(
  home: Scaffold(
    body: UploadProgressBox(
      progress: UploadProgress(current: current, total: 2, fraction: fraction),
    ),
  ),
);

void main() {
  final waiting = find.text(waitingToUploadMessage);

  testWidgets('steady progress never shows the waiting message', (
    tester,
  ) async {
    await tester.pumpWidget(_box(0.1));
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpWidget(_box(0.3));
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpWidget(_box(0.6, current: 2));
    await tester.pump(const Duration(seconds: 2));

    expect(waiting, findsNothing);
  });

  testWidgets('3 seconds without progress shows it, new progress hides it', (
    tester,
  ) async {
    await tester.pumpWidget(_box(0.1));
    await tester.pump(const Duration(seconds: 3));
    expect(waiting, findsOneWidget);

    await tester.pumpWidget(_box(0.2));
    expect(waiting, findsNothing);

    await tester.pump(const Duration(seconds: 3));
    expect(waiting, findsOneWidget);
  });
}
