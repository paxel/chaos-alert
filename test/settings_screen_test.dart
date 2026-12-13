import 'dart:math';

import 'package:chaos_alert/l10n/app_localizations.dart';
import 'package:chaos_alert/src/controller.dart';
import 'package:chaos_alert/src/settings_screen.dart';
import 'package:chaos_core/chaos_core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fake_platform.dart';

void main() {
  late MemoryStore store;
  late FakePlatform platform;
  late Controller controller;

  setUp(() {
    store = MemoryStore();
    platform = FakePlatform();
    controller = Controller(
      store: store,
      platform: platform,
      lists: {
        WordList.lessCommon: const ['verdict', 'venture', 'harbour', 'lantern'],
      },
      clock: () => DateTime(2026, 10, 5, 12),
      random: Random(1),
    );
    store.saveAlarm(
      const Alarm(id: 0, time: ClockTime(6, 30), weekdays: {1, 2, 3, 4, 5}),
    );
  });

  Widget app() => MaterialApp(
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: SettingsScreen(controller: controller),
  );

  Future<void> tap(WidgetTester tester, String key) async {
    final row = find.byKey(ValueKey(key));
    // A row scrolled far up is no longer built; drag back to it.
    if (row.evaluate().isEmpty) {
      await tester.dragUntilVisible(
        row,
        find.byType(ListView),
        const Offset(0, 100),
      );
    }
    await tester.ensureVisible(row);
    await tester.tap(find.byKey(ValueKey(key)));
    await tester.pumpAndSettle();
  }

  String value(String key) =>
      (find.byKey(ValueKey('$key-value')).evaluate().single.widget as Text)
          .data!;

  testWidgets('the sleep length moves the bedtime', (tester) async {
    await tester.pumpWidget(app());
    expect(value('sleep'), '8 h 0 min');
    await tap(tester, 'sleep-more');
    expect(value('sleep'), '8 h 15 min');
    expect(
      store.loadSettings().sleepLength,
      const Duration(hours: 8, minutes: 15),
    );
    expect(platform.nag, DateTime(2026, 10, 5, 22, 15));
  });

  testWidgets('snoozes and the timeout change in minutes', (tester) async {
    await tester.pumpWidget(app());
    await tap(tester, 'nagSnooze-less');
    await tap(tester, 'alarmSnooze-more');
    await tap(tester, 'timeout-more');
    final s = store.loadSettings();
    expect(s.nagSnooze, const Duration(minutes: 5));
    expect(s.alarmSnooze, const Duration(minutes: 10));
    expect(s.alarmTimeout, const Duration(minutes: 11));
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('nagSnooze-less')),
      -200,
    );
    expect(
      tester
          .widget<IconButton>(find.byKey(const ValueKey('nagSnooze-less')))
          .onPressed,
      isNull,
    );
  });

  testWidgets('volumes change in 5 % steps and the start stays below', (
    tester,
  ) async {
    await tester.pumpWidget(app());
    await tap(tester, 'low-more');
    expect(value('low'), '25 %');
    await tap(tester, 'medium-less');
    expect(value('medium'), '45 %');
    for (var i = 0; i < 4; i++) {
      await tap(tester, 'low-more');
    }
    expect(value('low'), '45 %');
    expect(
      tester
          .widget<IconButton>(find.byKey(const ValueKey('low-more')))
          .onPressed,
      isNull,
    );
    expect(platform.rings.first.lowVolume, 0.45);
    expect(platform.rings.first.mediumVolume, 0.45);
  });

  testWidgets('the chime can be switched off', (tester) async {
    await tester.pumpWidget(app());
    await tester.ensureVisible(find.text('Chime at bedtime'));
    await tester.tap(find.text('Chime at bedtime'));
    await tester.pumpAndSettle();
    expect(store.loadSettings().chime, isFalse);
    expect(platform.chime, isFalse);
  });

  testWidgets('the words are the less common ones until others are '
      'checked, and the last checked list stays', (tester) async {
    await tester.pumpWidget(app());
    await tester.scrollUntilVisible(find.text('Latin'), 200);
    await tester.pumpAndSettle();
    expect(store.loadSettings().words, {WordList.lessCommon});
    await tester.tap(find.text('Latin'));
    await tester.pumpAndSettle();
    expect(store.loadSettings().words, {WordList.lessCommon, WordList.latin});
    await tester.scrollUntilVisible(find.text('English, less common'), -200);
    await tester.pumpAndSettle();
    await tester.tap(find.text('English, less common'));
    await tester.pumpAndSettle();
    expect(store.loadSettings().words, {WordList.latin});
    await tester.scrollUntilVisible(find.text('Latin'), 200);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Latin'));
    await tester.pumpAndSettle();
    expect(store.loadSettings().words, {WordList.latin});
  });

  testWidgets('the quiz is the letter quiz until another is picked', (
    tester,
  ) async {
    await tester.pumpWidget(app());
    await tester.scrollUntilVisible(find.text('Broken teeth'), 200);
    await tester.ensureVisible(find.text('Broken teeth'));
    await tester.pumpAndSettle();
    expect(store.loadSettings().quiz, QuizForm.letters);
    await tester.tap(find.text('Broken teeth'));
    await tester.pumpAndSettle();
    expect(store.loadSettings().quiz, QuizForm.brokenTeeth);
    await tester.tap(find.text('Whole word'));
    await tester.pumpAndSettle();
    expect(store.loadSettings().quiz, QuizForm.word);
    await tester.scrollUntilVisible(find.text('Type it'), 200);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Type it'));
    await tester.pumpAndSettle();
    expect(store.loadSettings().quiz, QuizForm.typing);
  });

  testWidgets('the sounds row opens the sounds and warns when all are off', (
    tester,
  ) async {
    await tester.pumpWidget(app());
    expect(find.text('Where the alarm sounds come from'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('sounds')));
    await tester.pumpAndSettle();
    expect(find.text('Generated sounds'), findsOneWidget);
    await controller.saveSettings(
      const Settings(
        alarmSounds: false,
        notificationSounds: false,
        songs: false,
        generated: false,
      ),
    );
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(
      find.text(
        "Every source is off. Only the phone's default alarm sound will ring.",
      ),
      findsOneWidget,
    );
  });
}
