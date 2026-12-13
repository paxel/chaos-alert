import 'dart:math';

import 'package:chaos_alert/l10n/app_localizations.dart';
import 'package:chaos_alert/src/controller.dart';
import 'package:chaos_alert/src/timeline_screen.dart';
import 'package:chaos_core/chaos_core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fake_platform.dart';

NightRecord night(DateTime morning, {int bedHour = 23, bool assumed = false}) =>
    NightRecord(
      plannedBedtime: DateTime(
        morning.year,
        morning.month,
        morning.day - 1,
        22,
        30,
      ),
      bedtime: DateTime(morning.year, morning.month, morning.day - 1, bedHour),
      bedtimeAssumed: assumed,
      end: DateTime(morning.year, morning.month, morning.day, 7),
      result: NightResult.success,
    );

void main() {
  late MemoryStore store;
  late Controller controller;

  setUp(() {
    store = MemoryStore();
    controller = Controller(
      store: store,
      platform: FakePlatform(),
      lists: {
        WordList.lessCommon: const ['verdict', 'venture', 'harbour', 'lantern'],
      },
      // Thursday 8 October 2026.
      clock: () => DateTime(2026, 10, 8, 12),
      random: Random(1),
    );
  });

  Widget app() => MaterialApp(
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: TimelineScreen(controller: controller),
  );

  /// Shows the timeline over what the store holds now.
  Future<void> pumpApp(WidgetTester tester) async {
    await controller.reschedule();
    await tester.pumpWidget(app());
  }

  NightRecord? recordOf(WidgetTester tester, int month, int day) => tester
      .widget<NightBar>(find.byKey(ValueKey('night-2026-$month-$day')))
      .record;

  group('axis', () {
    NightRecord sleep(DateTime bed, DateTime end, {DateTime? planned}) =>
        NightRecord(
          plannedBedtime: planned ?? bed,
          bedtime: bed,
          bedtimeAssumed: false,
          end: end,
          result: NightResult.success,
        );

    test('without nights it runs from 20:00 to noon', () {
      final axis = TimeAxis.fit(const []);
      final morning = DateTime(2026, 10, 6);
      expect(axis.position(morning, DateTime(2026, 10, 5, 20)), 0);
      expect(axis.position(morning, DateTime(2026, 10, 6, 4)), 0.5);
      expect(axis.position(morning, DateTime(2026, 10, 6, 12)), 1);
      expect(axis.labels.first, const ClockTime(20, 0));
      expect(axis.labels.last, const ClockTime(12, 0));
    });

    test('runs exactly from the earliest bedtime to the latest end', () {
      final axis = TimeAxis.fit([
        sleep(DateTime(2026, 10, 5, 23, 10), DateTime(2026, 10, 6, 6, 40)),
        sleep(DateTime(2026, 10, 7, 0, 20), DateTime(2026, 10, 7, 7, 10)),
      ]);
      expect(axis.labels, const [ClockTime(23, 10), ClockTime(7, 10)]);
      final morning = DateTime(2026, 10, 6);
      expect(axis.position(morning, DateTime(2026, 10, 5, 23, 10)), 0);
      expect(axis.position(morning, DateTime(2026, 10, 6, 3, 10)), 0.5);
      expect(axis.position(morning, DateTime(2026, 10, 6, 7, 10)), 1);
    });

    test('a single night fills the whole width', () {
      final axis = TimeAxis.fit([
        sleep(DateTime(2026, 10, 5, 22, 45), DateTime(2026, 10, 6, 6, 15)),
      ]);
      expect(axis.labels, const [ClockTime(22, 45), ClockTime(6, 15)]);
    });

    test('the reference lines mark the latest bedtime and the earliest '
        'end', () {
      final axis = TimeAxis.fit([
        sleep(DateTime(2026, 10, 5, 23, 10), DateTime(2026, 10, 6, 6, 40)),
        sleep(DateTime(2026, 10, 7, 0, 20), DateTime(2026, 10, 7, 7, 10)),
      ]);
      // 00:20 and 06:40, counted from the morning's midnight.
      expect(axis.references, const [20, 400]);
      expect(TimeAxis.fit(const []).references, isEmpty);
    });

    test('an earlier planned bedtime widens the window', () {
      final axis = TimeAxis.fit([
        sleep(
          DateTime(2026, 10, 6, 1),
          DateTime(2026, 10, 6, 7),
          planned: DateTime(2026, 10, 5, 22, 30),
        ),
      ]);
      expect(axis.labels.first, const ClockTime(22, 30));
      // The reference stays at the real bedtime.
      expect(axis.references.first, 60);
    });

    test('day sleepers get a daytime window', () {
      final axis = TimeAxis.fit([
        sleep(DateTime(2026, 10, 6, 8), DateTime(2026, 10, 6, 16)),
        sleep(DateTime(2026, 10, 7, 9), DateTime(2026, 10, 7, 15, 30)),
      ]);
      expect(axis.labels, const [ClockTime(8, 0), ClockTime(16, 0)]);
      final morning = DateTime(2026, 10, 6);
      expect(axis.position(morning, DateTime(2026, 10, 6, 12)), 0.5);
    });

    test('is never wider than a day', () {
      final axis = TimeAxis.fit([
        sleep(DateTime(2026, 10, 5, 14), DateTime(2026, 10, 6, 7)),
        sleep(DateTime(2026, 10, 7, 2), DateTime(2026, 10, 7, 21)),
      ]);
      expect(axis.minutes, 24 * 60);
      expect(axis.labels, const [ClockTime(14, 0), ClockTime(14, 0)]);
      final morning = DateTime(2026, 10, 7);
      expect(axis.position(morning, DateTime(2026, 10, 7, 21)), 1);
    });
  });

  group('bar parts', () {
    final morning = DateTime(2026, 10, 6);
    // 21:00 to 07:00, ten hours.
    const axis = TimeAxis(-180, 600);

    test('an older night is one asleep stretch', () {
      final parts = barParts(
        axis,
        morning,
        NightRecord(
          plannedBedtime: DateTime(2026, 10, 5, 21),
          bedtime: DateTime(2026, 10, 5, 21),
          bedtimeAssumed: false,
          end: DateTime(2026, 10, 6, 7),
          result: NightResult.success,
        ),
      );
      expect(parts, const [BarPart(0, 1)]);
    });

    test('awake in bed at both ends is dimmed apart from the sleep', () {
      final parts = barParts(
        axis,
        morning,
        NightRecord(
          plannedBedtime: DateTime(2026, 10, 5, 22),
          bedtime: DateTime(2026, 10, 5, 21),
          bedtimeAssumed: false,
          asleep: DateTime(2026, 10, 5, 22),
          awake: DateTime(2026, 10, 6, 5),
          end: DateTime(2026, 10, 6, 7),
          result: NightResult.success,
        ),
      );
      expect(parts, const [
        BarPart(0, 0.1, awake: true),
        BarPart(0.1, 0.8),
        BarPart(0.8, 1, awake: true),
      ]);
    });
  });

  testWidgets('the summary shows the average asleep apart from in bed', (
    tester,
  ) async {
    store.addRecord(
      NightRecord(
        plannedBedtime: DateTime(2026, 10, 5, 22),
        bedtime: DateTime(2026, 10, 5, 21),
        bedtimeAssumed: false,
        asleep: DateTime(2026, 10, 5, 22),
        awake: DateTime(2026, 10, 6, 5),
        end: DateTime(2026, 10, 6, 7),
        result: NightResult.success,
      ),
    );
    await pumpApp(tester);
    expect(find.text('Average in bed: 10 h 0 min'), findsOneWidget);
    expect(find.text('Average asleep: 7 h 0 min'), findsOneWidget);
    expect(find.text('Average bedtime: 9:00 PM'), findsOneWidget);
  });

  testWidgets('the top line shows only the start and the end', (tester) async {
    store.addRecord(
      NightRecord(
        plannedBedtime: DateTime(2026, 10, 5, 22, 50),
        bedtime: DateTime(2026, 10, 5, 22, 50),
        bedtimeAssumed: false,
        end: DateTime(2026, 10, 6, 6, 35),
        result: NightResult.success,
      ),
    );
    await pumpApp(tester);
    expect(find.text('10:50 PM'), findsOneWidget);
    expect(find.text('6:35 AM'), findsOneWidget);
    expect(find.textContaining(':00 '), findsNothing);
  });

  testWidgets('the week shows seven rows with this week\'s nights', (
    tester,
  ) async {
    store
      ..addRecord(night(DateTime(2026, 10, 6)))
      ..addRecord(night(DateTime(2026, 10, 7), bedHour: 1 + 24, assumed: true))
      ..addRecord(night(DateTime(2026, 10, 1)));
    await pumpApp(tester);
    expect(find.byType(NightBar), findsNWidgets(7));
    expect(recordOf(tester, 10, 5), isNull);
    expect(recordOf(tester, 10, 6), isNotNull);
    expect(recordOf(tester, 10, 7)!.bedtimeAssumed, isTrue);
    expect(find.text('Oct 5 – Oct 11, 2026'), findsOneWidget);
    // 8 h and 6 h in bed; bedtimes 23:00 and 01:00.
    expect(find.text('Average in bed: 7 h 0 min'), findsOneWidget);
    expect(find.text('Average bedtime: 12:00 AM'), findsOneWidget);
  });

  testWidgets('earlier weeks are one tap away', (tester) async {
    store.addRecord(night(DateTime(2026, 10, 1)));
    await pumpApp(tester);
    await tester.tap(find.byIcon(Icons.chevron_left));
    await tester.pumpAndSettle();
    expect(find.text('Sep 28 – Oct 4, 2026'), findsOneWidget);
    expect(recordOf(tester, 10, 1), isNotNull);
  });

  testWidgets('the month shows a row per day', (tester) async {
    store
      ..addRecord(night(DateTime(2026, 10, 1)))
      ..addRecord(night(DateTime(2026, 10, 6)));
    await pumpApp(tester);
    await tester.tap(find.text('Month'));
    await tester.pumpAndSettle();
    expect(find.text('October 2026'), findsOneWidget);
    expect(find.byType(NightBar, skipOffstage: false), findsNWidgets(31));
    expect(find.text('Average in bed: 8 h 0 min'), findsOneWidget);
  });

  testWidgets('the year shows a bar per month and averages over all its '
      'nights', (tester) async {
    store
      ..addRecord(night(DateTime(2026, 1, 10)))
      ..addRecord(night(DateTime(2026, 10, 1)))
      ..addRecord(night(DateTime(2026, 10, 6), bedHour: 1 + 24))
      ..addRecord(night(DateTime(2025, 12, 31)));
    await pumpApp(tester);
    await tester.tap(find.text('Year'));
    await tester.pumpAndSettle();
    expect(find.text('2026'), findsOneWidget);
    expect(find.byType(MonthBar, skipOffstage: false), findsNWidgets(12));
    MonthBar bar(int month) => tester.widget<MonthBar>(
      find.byKey(ValueKey('month-2026-$month'), skipOffstage: false),
    );
    // October: 8 h and 6 h in bed, bedtimes 23:00 and 01:00.
    expect(bar(10).summary.averageInBed, const Duration(hours: 7));
    expect(bar(10).summary.bedtimeMinute, 0);
    expect(bar(10).summary.endMinute, 7 * 60);
    expect(bar(2).summary.averageInBed, isNull);
    // The year: 8 h, 8 h and 6 h, not the mean of the months.
    expect(find.text('Average in bed: 7 h 20 min'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.chevron_left));
    await tester.pumpAndSettle();
    expect(find.text('2025'), findsOneWidget);
    expect(
      tester
          .widget<MonthBar>(
            find.byKey(const ValueKey('month-2025-12'), skipOffstage: false),
          )
          .summary
          .averageInBed,
      const Duration(hours: 8),
    );
  });

  testWidgets('an empty period says so', (tester) async {
    await pumpApp(tester);
    expect(find.text('No nights in this period.'), findsOneWidget);
  });
}
