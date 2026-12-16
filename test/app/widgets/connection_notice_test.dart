import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_office/app/widgets/connection_notice.dart';

void main() {
  late Completer<String> save;
  Object? caught;
  String? result;

  Future<void> pumpButton(WidgetTester tester) async {
    save = Completer<String>();
    caught = null;
    result = null;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () async {
                try {
                  result = await withConnectionNotice(
                    ScaffoldMessenger.of(context),
                    () => save.future,
                  );
                } catch (error) {
                  caught = error;
                }
              },
              child: const Text('Save'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Save'));
    await tester.pump();
  }

  final notice = find.text(waitingToSaveMessage);

  testWidgets('a slow save shows the message after 3 seconds', (tester) async {
    await pumpButton(tester);

    await tester.pump(const Duration(milliseconds: 2900));
    expect(notice, findsNothing);

    await tester.pump(const Duration(milliseconds: 200));
    await tester.pump(const Duration(milliseconds: 500));
    expect(notice, findsOneWidget);

    save.complete('saved');
    await tester.pumpAndSettle();
    expect(notice, findsNothing);
    expect(result, 'saved');
  });

  testWidgets('a quick save never shows the message', (tester) async {
    await pumpButton(tester);

    save.complete('saved');
    await tester.pump();
    await tester.pump(const Duration(seconds: 5));

    expect(notice, findsNothing);
    expect(result, 'saved');
  });

  testWidgets('a failed save removes the message and passes the error on', (
    tester,
  ) async {
    await pumpButton(tester);
    await tester.pump(const Duration(seconds: 4));
    expect(notice, findsOneWidget);

    save.completeError(StateError('refused'));
    await tester.pumpAndSettle();

    expect(notice, findsNothing);
    expect(caught, isA<StateError>());
  });
}
