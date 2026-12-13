import 'package:chaos_alert/l10n/app_localizations.dart';
import 'package:chaos_alert/src/results.dart';
import 'package:chaos_core/chaos_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

NightRecord night(DateTime morning, NightResult result, {int wrong = 0}) =>
    NightRecord(
      plannedBedtime: morning.subtract(const Duration(hours: 8)),
      bedtime: morning.subtract(const Duration(hours: 8)),
      bedtimeAssumed: false,
      end: morning.add(const Duration(hours: 7)),
      result: result,
      wrongPicks: wrong,
    );

void main() {
  final nights = [
    night(DateTime(2026, 9, 30), NightResult.success),
    night(DateTime(2026, 10, 1), NightResult.failure, wrong: 2),
    night(DateTime(2026, 10, 5), NightResult.success),
    night(DateTime(2026, 10, 6), NightResult.failure, wrong: 1),
    night(DateTime(2026, 10, 7), NightResult.missed),
  ];

  Widget app() => MaterialApp(
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: ResultsScreen(nights: nights, today: DateTime(2026, 10, 8, 12)),
  );

  /// The column of [key]'s cell, 0 for Monday.
  int column(WidgetTester tester, String key) {
    final cell = tester.getTopLeft(find.byKey(ValueKey(key)));
    final row = tester.getTopLeft(
      find.byKey(const ValueKey('day-5-success-0')),
    );
    final width = tester.getSize(find.byKey(const ValueKey('day-5-success-0')));
    return ((cell.dx - row.dx) / (width.width + 3)).round();
  }

  testWidgets('the streak, the totals and this month, Mondays in one '
      'column', (tester) async {
    await tester.pumpWidget(app());
    expect(find.text('Results'), findsOneWidget);
    expect(find.text('1 miss in a row'), findsOneWidget);
    expect(find.text('2 right, 2 wrong in total'), findsOneWidget);
    expect(find.text('October 2026'), findsOneWidget);
    expect(find.text('Mon'), findsOneWidget);
    // 1 October 2026 is a Thursday; 5 October a Monday.
    expect(column(tester, 'day-1-failure-2'), 3);
    expect(column(tester, 'day-5-success-0'), 0);
    expect(column(tester, 'day-7-missed-0'), 2);
    expect(find.byKey(const ValueKey('day-12')), findsOneWidget);
    expect(find.text('31'), findsOneWidget);
  });

  testWidgets('earlier months are one tap away', (tester) async {
    await tester.pumpWidget(app());
    await tester.tap(find.byIcon(Icons.chevron_left));
    await tester.pumpAndSettle();
    expect(find.text('September 2026'), findsOneWidget);
    expect(find.byKey(const ValueKey('day-30-success-0')), findsOneWidget);
    expect(find.text('31'), findsNothing);
  });
}
