import 'dart:math';

import 'package:chaos_alert/l10n/app_localizations.dart';
import 'package:chaos_alert/src/controller.dart';
import 'package:chaos_alert/src/night_screens.dart';
import 'package:chaos_alert/src/platform.dart';
import 'package:chaos_core/chaos_core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fake_platform.dart';

const words = ['verdict', 'venture', 'harbour', 'lantern', 'quarrel'];

/// A daily 06:30 wake-up alarm, the clock at Monday 22:30; the word quiz
/// unless [quiz] says otherwise.
class Setup {
  Setup({QuizForm quiz = QuizForm.word}) {
    store.saveSettings(Settings(quiz: quiz));
    controller = Controller(
      store: store,
      platform: platform,
      lists: {WordList.lessCommon: words},
      nagLines: const ['The pillow misses you.'],
      clock: () => now,
      random: Random(1),
    );
    alarm = store.saveAlarm(
      const Alarm(
        id: 0,
        time: ClockTime(6, 30),
        weekdays: {1, 2, 3, 4, 5, 6, 7},
      ),
    );
  }

  final store = MemoryStore();
  final platform = FakePlatform();
  late final Controller controller;
  late final Alarm alarm;
  DateTime now = DateTime(2026, 10, 5, 22, 30);

  /// [screen] pushed over an empty home, so popping it is visible.
  Widget app(Widget screen) => MaterialApp(
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: Builder(
      builder: (context) => Scaffold(
        body: Center(
          child: TextButton(
            onPressed: () =>
                Navigator.of(context)
                    .push(MaterialPageRoute<void>(builder: (_) => screen)),
            child: const Text('home'),
          ),
        ),
      ),
    ),
  );

  /// Opens [screen] the way the app does: Android queued the nag or the
  /// ring, the app reads the queue, then shows it.
  Future<void> open(WidgetTester tester, Widget screen) async {
    if (screen is NagScreen) platform.events.add(NagFired(now));
    if (screen is AlarmScreen) {
      platform.events.add(RingStarted(screen.alarmId, now));
    }
    await controller.refresh();
    await tester.pumpWidget(app(screen));
    await tester.tap(find.text('home'));
    await tester.pumpAndSettle();
  }
}

void main() {
  group('nag', () {
    testWidgets('Yes shows the word once and closes to home', (tester) async {
      final s = Setup();
      await s.open(tester, NagScreen(controller: s.controller));
      expect(find.text('The pillow misses you.'), findsOneWidget);
      expect(find.text('Are you in bed?'), findsOneWidget);
      await tester.tap(find.text('Yes'));
      await tester.pumpAndSettle();
      final word = words.firstWhere((w) => find.text(w).evaluate().isNotEmpty);
      expect(s.store.loadState().night!.word, word);
      expect(find.text('English'), findsOneWidget);
      await tester.tap(find.text('Good night'));
      await tester.pumpAndSettle();
      expect(find.text(word), findsNothing);
      expect(find.text('home'), findsOneWidget);
    });

    testWidgets('the default snooze uses the setting', (tester) async {
      final s = Setup();
      await s.controller.saveSettings(
        const Settings(nagSnooze: Duration(minutes: 15)),
      );
      await s.open(tester, NagScreen(controller: s.controller));
      await tester.tap(find.text('Snooze 15 min'));
      await tester.pumpAndSettle();
      expect(s.platform.nag, DateTime(2026, 10, 5, 22, 45));
      expect(find.text('home'), findsOneWidget);
    });

    testWidgets('a longer snooze is one tap', (tester) async {
      final s = Setup();
      await s.open(tester, NagScreen(controller: s.controller));
      await tester.tap(find.text('2 h'));
      await tester.pumpAndSettle();
      expect(s.platform.nag, DateTime(2026, 10, 6, 0, 30));
    });

    testWidgets('Yes on a nag left over after the bedtime was given closes '
        'without a new word', (tester) async {
      final s = Setup();
      final word = (await s.controller.wordNow())!;
      await s.open(tester, NagScreen(controller: s.controller));
      await tester.tap(find.text('Yes'));
      await tester.pumpAndSettle();
      expect(find.text('home'), findsOneWidget);
      expect(s.store.loadState().night!.word, word);
    });

    testWidgets("Android's nag event records the nag time", (tester) async {
      final s = Setup();
      await s.open(tester, NagScreen(controller: s.controller));
      expect(s.store.loadState().night!.lastNag, s.now);
    });
  });

  group('alarm', () {
    Future<String> sayInBed(Setup s) async {
      final word = (await s.controller.wordNow())!;
      s.now = DateTime(2026, 10, 6, 6, 30);
      return word;
    }

    testWidgets('a snooze from the notification closes it, and its timeout '
        'leaves the snooze alone', (tester) async {
      final s = Setup();
      await sayInBed(s);
      await s.open(
        tester,
        AlarmScreen(controller: s.controller, alarmId: s.alarm.id),
      );
      s.now = DateTime(2026, 10, 6, 6, 31);
      s.platform.events.add(RingSnoozed(s.alarm.id, s.now));
      await s.controller.refresh();
      await tester.pumpAndSettle();
      expect(find.text('home'), findsOneWidget);
      await tester.pump(const Duration(minutes: 11));
      expect(
        s.controller.alarmSnoozes[s.alarm.id],
        DateTime(2026, 10, 6, 6, 40),
      );
    });

    testWidgets('the right word closes it', (tester) async {
      final s = Setup();
      final word = await sayInBed(s);
      await s.open(
        tester,
        AlarmScreen(controller: s.controller, alarmId: s.alarm.id),
      );
      expect(find.text('Which word did you see last night?'), findsOneWidget);
      expect(find.byKey(const ValueKey('word-language')), findsNothing);
      expect(find.text('English'), findsNothing);
      await tester.tap(find.text(word));
      await tester.pump();
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      expect(find.text('home'), findsOneWidget);
      expect(s.store.loadRecords().single.result, NightResult.success);
      expect(s.platform.stops, 1);
    });

    /// Marks [word] and confirms it with OK.
    Future<void> pick(WidgetTester tester, String word) async {
      await tester.tap(find.text(word));
      await tester.pump();
      await tester.tap(find.text('OK'));
      await tester.pump();
    }

    testWidgets('a wrong word says so and the quiz goes on without it while '
        'the alarm keeps ringing; the right one then shows the tries, the '
        'streak and the month', (tester) async {
      final s = Setup();
      final word = await sayInBed(s);
      await s.open(
        tester,
        AlarmScreen(controller: s.controller, alarmId: s.alarm.id),
      );
      final wrong = words.firstWhere(
        (w) => w != word && find.text(w).evaluate().isNotEmpty,
      );
      await pick(tester, wrong);
      expect(find.text('Not this one.'), findsOneWidget);
      expect(find.text(word), findsNothing);
      expect(s.platform.stops, 0);
      expect(s.controller.alarmSnoozes, isEmpty);
      expect(s.store.loadRecords(), isEmpty);
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();
      expect(find.text('home'), findsNothing);
      expect(find.text(wrong), findsNothing);
      await pick(tester, word);
      await tester.pumpAndSettle();
      expect(s.platform.stops, 1);
      expect(find.text('Found on try 2'), findsOneWidget);
      expect(find.text(word), findsOneWidget);
      expect(find.text('1 miss in a row'), findsOneWidget);
      expect(find.text('0 right, 1 wrong in total'), findsOneWidget);
      expect(find.text('October 2026'), findsOneWidget);
      expect(find.byKey(const ValueKey('day-6-failure-1')), findsOneWidget);
      expect(s.store.loadRecords().single.wrongPicks, 1);
    });

    testWidgets('after a wrong pick the alarm keeps its timeout, and the '
        'night ends as a failure', (tester) async {
      final s = Setup();
      final word = await sayInBed(s);
      await s.open(
        tester,
        AlarmScreen(controller: s.controller, alarmId: s.alarm.id),
      );
      final wrong = words.firstWhere(
        (w) => w != word && find.text(w).evaluate().isNotEmpty,
      );
      await pick(tester, wrong);
      await tester.pump(const Duration(minutes: 10));
      await tester.pumpAndSettle();
      expect(find.text('home'), findsOneWidget);
      expect(s.store.loadRecords().single.result, NightResult.failure);
    });

    testWidgets('a tap only marks a word; OK answers, and a misclick can '
        'be fixed first', (tester) async {
      final s = Setup();
      final word = await sayInBed(s);
      await s.open(
        tester,
        AlarmScreen(controller: s.controller, alarmId: s.alarm.id),
      );
      final ok = find.widgetWithText(FilledButton, 'OK');
      expect(tester.widget<FilledButton>(ok).onPressed, isNull);

      final wrong = words.firstWhere(
        (w) => w != word && find.text(w).evaluate().isNotEmpty,
      );
      await tester.tap(find.text(wrong));
      await tester.pump();
      expect(find.byKey(ValueKey('picked-$wrong')), findsOneWidget);
      expect(s.store.loadRecords(), isEmpty);
      expect(s.platform.stops, 0);

      await tester.tap(find.text(word));
      await tester.pump();
      expect(find.byKey(ValueKey('picked-$word')), findsOneWidget);
      expect(find.byKey(ValueKey('picked-$wrong')), findsNothing);

      await tester.tap(ok);
      await tester.pumpAndSettle();
      expect(s.store.loadRecords().single.result, NightResult.success);
    });

    testWidgets('the words have room between them', (tester) async {
      final s = Setup();
      await sayInBed(s);
      await s.open(
        tester,
        AlarmScreen(controller: s.controller, alarmId: s.alarm.id),
      );
      final shown = words.where((w) => find.text(w).evaluate().isNotEmpty);
      final rects = [
        for (final w in shown)
          tester.getRect(
            find.ancestor(
              of: find.text(w),
              matching: find.bySubtype<ButtonStyleButton>(),
            ),
          ),
      ]..sort((a, b) => a.top.compareTo(b.top));
      expect(rects, hasLength(4));
      for (var i = 0; i < 3; i++) {
        expect(rects[i].height, greaterThanOrEqualTo(64));
        expect(rects[i + 1].top - rects[i].bottom, greaterThanOrEqualTo(20));
      }
    });

    testWidgets('without a word it offers a plain turn-off', (tester) async {
      final s = Setup();
      s.controller.engine.nagShown();
      s.now = DateTime(2026, 10, 6, 6, 30);
      await s.open(
        tester,
        AlarmScreen(controller: s.controller, alarmId: s.alarm.id),
      );
      expect(find.text('Which word did you see last night?'), findsNothing);
      await tester.tap(find.text('Turn off'));
      await tester.pumpAndSettle();
      expect(s.store.loadRecords().single.result, NightResult.noWord);
    });

    testWidgets('snooze closes it and rings again later', (tester) async {
      final s = Setup();
      await sayInBed(s);
      await s.open(
        tester,
        AlarmScreen(controller: s.controller, alarmId: s.alarm.id),
      );
      await tester.tap(find.text('Snooze'));
      await tester.pumpAndSettle();
      expect(find.text('home'), findsOneWidget);
      expect(s.platform.rings.first.at, DateTime(2026, 10, 6, 6, 39));
      expect(s.store.loadRecords(), isEmpty);
    });

    testWidgets('unanswered, it times out and the night is missed', (
      tester,
    ) async {
      final s = Setup();
      await sayInBed(s);
      await s.open(
        tester,
        AlarmScreen(controller: s.controller, alarmId: s.alarm.id),
      );
      await tester.pump(const Duration(minutes: 10));
      await tester.pumpAndSettle();
      expect(find.text('home'), findsOneWidget);
      expect(s.store.loadRecords().single.result, NightResult.missed);
    });
  });

  group('letter quiz', () {
    /// In bed Monday 22:30; returns the word.
    Future<String> sayInBed(Setup s) async => (await s.controller.wordNow())!;

    /// Answers with the tile showing [letters]; the tap alone does it.
    Future<void> pick(WidgetTester tester, String letters) async {
      await tester.tap(find.text('$letters…'));
      await tester.pumpAndSettle();
    }

    testWidgets('three rounds while the alarm rings, then the word shows '
        'until closed', (tester) async {
      final s = Setup(quiz: QuizForm.letters);
      final word = await sayInBed(s);
      s.now = DateTime(2026, 10, 6, 6, 30);
      await s.open(
        tester,
        AlarmScreen(controller: s.controller, alarmId: s.alarm.id),
      );
      expect(find.text("How does last night's word begin?"), findsOneWidget);
      await pick(tester, word.substring(0, 1));
      await pick(tester, word.substring(0, 2));
      expect(s.platform.stops, 0);
      await pick(tester, word.substring(0, 3));
      expect(s.platform.stops, 1);
      expect(find.text('The word was'), findsOneWidget);
      expect(find.text(word), findsOneWidget);
      expect(s.store.loadRecords().single.result, NightResult.success);
      await tester.tap(find.text('Close'));
      await tester.pumpAndSettle();
      expect(find.text('home'), findsOneWidget);
    });

    testWidgets('the letters sit two by two in big tiles, with no OK '
        'below', (tester) async {
      final s = Setup(quiz: QuizForm.letters);
      await sayInBed(s);
      s.now = DateTime(2026, 10, 6, 6, 30);
      await s.open(
        tester,
        AlarmScreen(controller: s.controller, alarmId: s.alarm.id),
      );
      final tiles = find.descendant(
        of: find.byType(FilledButton),
        matching: find.textContaining('…'),
      );
      expect(tiles, findsNWidgets(4));
      final tops = [
        for (final e in tiles.evaluate())
          tester.getCenter(find.byWidget(e.widget)).dy,
      ];
      expect(tops.toSet(), hasLength(2));
      final text = tester.widget<Text>(tiles.first);
      expect(
        DefaultTextStyle.of(tester.element(tiles.first)).style
            .merge(text.style)
            .fontSize,
        56,
      );
      expect(find.text('OK'), findsNothing);
    });

    testWidgets('the timeout counts from the ring, not from the last '
        'round', (tester) async {
      final s = Setup(quiz: QuizForm.letters);
      final word = await sayInBed(s);
      s.now = DateTime(2026, 10, 6, 6, 30);
      await s.open(
        tester,
        AlarmScreen(controller: s.controller, alarmId: s.alarm.id),
      );
      await tester.pump(const Duration(minutes: 5));
      await pick(tester, word.substring(0, 1));
      await tester.pump(const Duration(minutes: 5));
      await tester.pumpAndSettle();
      expect(find.text('home'), findsOneWidget);
      expect(s.store.loadRecords().single.result, NightResult.missed);
    });

    testWidgets("on I'm awake the word shows after the last round", (
      tester,
    ) async {
      final s = Setup(quiz: QuizForm.letters);
      final word = await sayInBed(s);
      s.now = DateTime(2026, 10, 6, 5, 50);
      await s.open(tester, AwakeScreen(controller: s.controller));
      await pick(tester, word.substring(0, 1));
      await pick(tester, word.substring(0, 2));
      expect(s.platform.awakeCleared, 0);
      await pick(tester, word.substring(0, 3));
      expect(s.platform.awakeCleared, 1);
      expect(find.text(word), findsOneWidget);
      // The night waits for up.
      expect(s.store.loadRecords(), isEmpty);
      expect(s.controller.canSayUp, isTrue);
    });
  });

  group('broken teeth quiz', () {
    /// The row of tiles showing [word].
    Finder row(String word) =>
        find.byWidgetPredicate((w) => w is BrokenTeeth && w.word == word);

    testWidgets('four rows of tiles with the same gaps, never a whole '
        'word; a row is marked, OK answers, then the word shows', (
      tester,
    ) async {
      final s = Setup(quiz: QuizForm.brokenTeeth);
      final word = (await s.controller.wordNow())!;
      s.now = DateTime(2026, 10, 6, 6, 30);
      await s.open(
        tester,
        AlarmScreen(controller: s.controller, alarmId: s.alarm.id),
      );
      final rows = tester.widgetList<BrokenTeeth>(find.byType(BrokenTeeth));
      expect(rows, hasLength(4));
      expect(rows.map((r) => r.shown.join()).toSet(), hasLength(1));
      expect(find.text(word), findsNothing);
      final shown = rows.first.shown;
      expect(find.text(word[shown.first]), findsWidgets);
      await tester.tap(row(word));
      await tester.pumpAndSettle();
      expect(s.platform.stops, 0);
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      expect(s.platform.stops, 1);
      expect(find.text('The word was'), findsOneWidget);
      expect(find.text(word), findsOneWidget);
      expect(s.store.loadRecords().single.result, NightResult.success);
    });

    testWidgets('a ten-letter word fits the row without overflow', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: FilledButton(
              onPressed: () {},
              child: const BrokenTeeth(
                word: 'lighthouse',
                shown: [0, 2, 4, 6, 8],
              ),
            ),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
      expect(find.text('l'), findsOneWidget);
      expect(find.text('i'), findsNothing);
    });
  });

  group('typing quiz', () {
    /// Types [text] into the big field and sends it with OK.
    Future<void> type(WidgetTester tester, String text) async {
      await tester.enterText(find.byKey(const ValueKey('typing')), text);
      await tester.pump();
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
    }

    testWidgets('a big field without suggestions; OK waits for a letter', (
      tester,
    ) async {
      final s = Setup(quiz: QuizForm.typing);
      await s.controller.wordNow();
      s.now = DateTime(2026, 10, 6, 6, 30);
      await s.open(
        tester,
        AlarmScreen(controller: s.controller, alarmId: s.alarm.id),
      );
      expect(find.text("Type last night's word"), findsOneWidget);
      final field = tester.widget<TextField>(
        find.byKey(const ValueKey('typing')),
      );
      expect(field.autocorrect, isFalse);
      expect(field.enableSuggestions, isFalse);
      expect(field.style!.fontSize, 40);
      final ok = find.widgetWithText(FilledButton, 'OK');
      expect(tester.widget<FilledButton>(ok).onPressed, isNull);
    });

    testWidgets('two typos pass: the alarm stops and the word shows next to '
        'the spelling', (tester) async {
      final s = Setup(quiz: QuizForm.typing);
      final word = (await s.controller.wordNow())!;
      s.now = DateTime(2026, 10, 6, 6, 30);
      await s.open(
        tester,
        AlarmScreen(controller: s.controller, alarmId: s.alarm.id),
      );
      final typed = word.substring(0, word.length - 2);
      await type(tester, typed);
      expect(s.platform.stops, 1);
      expect(find.text('Close enough'), findsOneWidget);
      expect(find.text(word), findsOneWidget);
      expect(find.byKey(const ValueKey('typed')), findsOneWidget);
      expect(s.store.loadRecords().single.result, NightResult.success);
    });

    testWidgets('three typos fail with no second try: the alarm stops and '
        'the night is a failure', (tester) async {
      final s = Setup(quiz: QuizForm.typing);
      final word = (await s.controller.wordNow())!;
      s.now = DateTime(2026, 10, 6, 6, 30);
      await s.open(
        tester,
        AlarmScreen(controller: s.controller, alarmId: s.alarm.id),
      );
      await type(tester, '${word}xyz');
      expect(s.platform.stops, 1);
      expect(find.text('Not quite'), findsOneWidget);
      expect(find.text(word), findsOneWidget);
      expect(find.text('${word}xyz'), findsOneWidget);
      expect(find.text('1 miss in a row'), findsOneWidget);
      final night = s.store.loadRecords().single;
      expect(night.result, NightResult.failure);
      expect(night.typedOff, 3);
    });

    testWidgets('Enter on the keyboard sends it too', (tester) async {
      final s = Setup(quiz: QuizForm.typing);
      final word = (await s.controller.wordNow())!;
      s.now = DateTime(2026, 10, 6, 6, 30);
      await s.open(
        tester,
        AlarmScreen(controller: s.controller, alarmId: s.alarm.id),
      );
      await tester.enterText(find.byKey(const ValueKey('typing')), word);
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      expect(find.text('Right'), findsOneWidget);
      expect(find.byKey(const ValueKey('typed')), findsNothing);
    });
  });

  group("I'm awake", () {
    /// In bed Monday 22:30, awake Tuesday 05:50 — inside the window.
    Future<String> awakeMorning(Setup s) async {
      final word = (await s.controller.wordNow())!;
      s.now = DateTime(2026, 10, 6, 5, 50);
      await s.controller.reschedule();
      return word;
    }

    testWidgets('the right word marks awake; the alarm still rings, with a '
        'plain turn-off that marks up', (tester) async {
      final s = Setup();
      final word = await awakeMorning(s);
      await s.open(tester, AwakeScreen(controller: s.controller));
      expect(find.text('Back'), findsOneWidget);
      expect(find.text('Snooze'), findsNothing);
      await tester.tap(find.text(word));
      await tester.pump();
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      expect(find.text('home'), findsOneWidget);
      expect(s.store.loadRecords(), isEmpty);
      expect(
        s.platform.rings.where((r) => r.at == DateTime(2026, 10, 6, 6, 30)),
        isNotEmpty,
      );

      s.now = DateTime(2026, 10, 6, 6, 30);
      await s.open(
        tester,
        AlarmScreen(controller: s.controller, alarmId: s.alarm.id),
      );
      expect(find.text('Which word did you see last night?'), findsNothing);
      await tester.tap(find.text('Turn off'));
      await tester.pumpAndSettle();
      final night = s.store.loadRecords().single;
      expect(night.result, NightResult.success);
      expect(night.awake, DateTime(2026, 10, 6, 5, 50));
      expect(night.end, DateTime(2026, 10, 6, 6, 30));
    });

    testWidgets('a wrong word says so and the quiz goes on without it', (
      tester,
    ) async {
      final s = Setup();
      final word = await awakeMorning(s);
      await s.open(tester, AwakeScreen(controller: s.controller));
      final wrong = words.firstWhere(
        (w) => w != word && find.text(w).evaluate().isNotEmpty,
      );
      await tester.tap(find.text(wrong));
      await tester.pump();
      await tester.tap(find.text('OK'));
      await tester.pump();
      expect(find.text('Not this one.'), findsOneWidget);
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();
      expect(find.text(wrong), findsNothing);
      expect(find.text(word), findsOneWidget);
      await tester.tap(find.text(word));
      await tester.pump();
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      expect(find.text('Found on try 2'), findsOneWidget);
    });

    testWidgets('Back changes nothing; the alarm still rings', (tester) async {
      final s = Setup();
      await awakeMorning(s);
      await s.open(tester, AwakeScreen(controller: s.controller));
      await tester.tap(find.text('Back'));
      await tester.pumpAndSettle();
      expect(find.text('home'), findsOneWidget);
      expect(s.store.loadRecords(), isEmpty);
      expect(s.platform.rings.first.at, DateTime(2026, 10, 6, 6, 30));
    });

    testWidgets('without a word it is a plain turn-off', (tester) async {
      final s = Setup();
      s.controller.engine.nagShown();
      s.now = DateTime(2026, 10, 6, 5, 50);
      await s.open(tester, AwakeScreen(controller: s.controller));
      expect(find.text('Which word did you see last night?'), findsNothing);
      await tester.tap(find.text('Turn off'));
      await tester.pumpAndSettle();
      expect(s.store.loadRecords().single.result, NightResult.noWord);
    });
  });

  testWidgets('the fifth miss in a row shows the hint', (tester) async {
    final s = Setup();
    final failures = [
      for (var i = 0; i < 5; i++)
        NightRecord(
          plannedBedtime: DateTime(2026, 9, 1 + i, 22),
          bedtime: DateTime(2026, 9, 1 + i, 22),
          bedtimeAssumed: false,
          end: DateTime(2026, 9, 2 + i, 6),
          result: NightResult.failure,
          wrongPicks: 1 + i % 3,
        ),
    ];
    await s.open(
      tester,
      SummaryScreen(
        outcome: QuizOutcome.right(
          wrongPicks: 3,
          word: 'verdict',
          stats: QuizStats.of(failures),
        ),
      ),
    );
    expect(find.text('Found on try 4'), findsOneWidget);
    expect(find.text('5 misses in a row'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.textContaining('poor sleep alone'),
      200,
    );
    expect(find.textContaining('poor sleep alone'), findsOneWidget);
    expect(find.textContaining('talking to a doctor'), findsOneWidget);
    for (final n in [1, 2, 3]) {
      expect(
        find.byWidgetPredicate(
          (w) =>
              w.key is ValueKey<String> &&
              (w.key! as ValueKey<String>).value.endsWith('-failure-$n'),
        ),
        findsWidgets,
      );
    }
  });
}
