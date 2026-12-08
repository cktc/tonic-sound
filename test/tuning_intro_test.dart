import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tonic_sound/features/onboarding/tuning/screens/tuning_intro_screen.dart';

void main() {
  testWidgets('intro waits for the listener to choose a sound action', (
    tester,
  ) async {
    var actions = <String>[];
    await tester.pumpWidget(
      MaterialApp(
        home: TuningIntroScreen(
          onPreview: () => actions.add('preview'),
          onPlay: () => actions.add('play'),
        ),
      ),
    );
    await tester.pump(const Duration(seconds: 4));
    expect(actions, isEmpty);
    await tester.tap(find.text('Compare sounds'));
    expect(actions, ['preview']);
    await tester.tap(find.text('Play pink noise now'));
    expect(actions, ['preview', 'play']);
  });
}
