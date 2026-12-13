import 'package:chaos_core/chaos_core.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';

/// The colour of a night, shared by the calendar and the timeline: green,
/// three shades of red for one, two and three wrong picks, grey without a
/// word, amber when missed.
Color nightColor(NightRecord night) => switch (night.result) {
  NightResult.success => const Color(0xFF4CAF50),
  // Failures from 0.1.0 carry no count; they were one wrong pick.
  // On the typing quiz by how far off it was: 3 typos light, 4 medium,
  // 5 or more dark.
  NightResult.failure => switch (night.typedOff ?? night.wrongPicks + 2) {
    <= 3 => const Color(0xFFEF9A9A),
    4 => const Color(0xFFE53935),
    _ => const Color(0xFFB71C1C),
  },
  NightResult.noWord => const Color(0xFF78909C),
  NightResult.missed => const Color(0xFFFFB74D),
};

String nightLabel(AppLocalizations t, NightRecord night) =>
    switch (night.result) {
      NightResult.success => t.resultSuccess,
      NightResult.failure => switch (night.typedOff) {
        final off? => t.resultTypedOff(off),
        null => t.resultWrongPicks(night.wrongPicks < 1 ? 1 : night.wrongPicks),
      },
      NightResult.noWord => t.resultNoWord,
      NightResult.missed => t.resultMissed,
    };

/// The name of a word list's [language].
String languageName(AppLocalizations t, WordLanguage language) =>
    switch (language) {
      WordLanguage.english => t.languageEnglish,
      WordLanguage.german => t.languageGerman,
      WordLanguage.latin => t.languageLatin,
      WordLanguage.french => t.languageFrench,
    };

/// The title of a calendar [month], like "October 2026".
String monthTitle(BuildContext context, DateTime month) =>
    DateFormat.yMMMM(Localizations.localeOf(context).toLanguageTag())
        .format(month);

/// One [month] as a calendar, Monday to Sunday in columns, each day
/// coloured by its night's result.
class ResultCalendar extends StatelessWidget {
  const ResultCalendar({super.key, required this.month, required this.nights});

  /// The month's first day.
  final DateTime month;

  /// Nights of any time; the month's are shown.
  final List<NightRecord> nights;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final locale = Localizations.localeOf(context).toLanguageTag();
    final style = Theme.of(context).textTheme.labelSmall;
    final byDay = {for (final n in nights) n.morning: n};
    final days = DateTime(month.year, month.month + 1, 0).day;
    final blanks = month.weekday - DateTime.monday;
    final cells = [
      for (var i = 0; i < blanks; i++) null,
      for (var d = 1; d <= days; d++) DateTime(month.year, month.month, d),
    ];
    Widget cell(DateTime? day) {
      if (day == null) return const SizedBox.shrink();
      final night = byDay[day];
      final box = Container(
        key: ValueKey(
          night == null
              ? 'day-${day.day}'
              : 'day-${day.day}-${night.result.name}-${night.wrongPicks}',
        ),
        margin: const EdgeInsets.all(1.5),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: night == null ? null : nightColor(night),
          border: night == null ? Border.all(color: Colors.white24) : null,
        ),
        child: Text('${day.day}', style: style),
      );
      return night == null
          ? box
          : Tooltip(message: nightLabel(t, night), child: box);
    }

    // 5 January 2026 is a Monday.
    final header = [
      for (var i = 0; i < 7; i++)
        DateFormat.E(locale).format(DateTime(2026, 1, 5 + i)),
    ];
    return Column(
      children: [
        Row(
          children: [
            for (final name in header)
              Expanded(
                child: Text(name, textAlign: TextAlign.center, style: style),
              ),
          ],
        ),
        for (var week = 0; week * 7 < cells.length; week++)
          Row(
            children: [
              for (var i = week * 7; i < week * 7 + 7; i++)
                Expanded(
                  child: AspectRatio(
                    aspectRatio: 1,
                    child: cell(i < cells.length ? cells[i] : null),
                  ),
                ),
            ],
          ),
      ],
    );
  }
}

/// The results of all nights: the failure streak and the totals, and a
/// calendar month by month.
class ResultsScreen extends StatefulWidget {
  const ResultsScreen({super.key, required this.nights, required this.today});

  final List<NightRecord> nights;

  /// The day the calendar opens on, at its month.
  final DateTime today;

  @override
  State<ResultsScreen> createState() => _ResultsScreenState();
}

class _ResultsScreenState extends State<ResultsScreen> {
  late DateTime _month = DateTime(widget.today.year, widget.today.month);

  void _move(int direction) =>
      setState(() => _month = DateTime(_month.year, _month.month + direction));

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final stats = QuizStats.of(widget.nights);
    return Scaffold(
      appBar: AppBar(title: Text(t.resultsTitle)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(t.failureStreak(stats.streak)),
          Text(t.failureTotals(stats.successes, stats.failures)),
          const SizedBox(height: 16),
          Row(
            children: [
              IconButton(
                tooltip: t.timelinePrevious,
                icon: const Icon(Icons.chevron_left),
                onPressed: () => _move(-1),
              ),
              Expanded(
                child: Text(
                  monthTitle(context, _month),
                  textAlign: TextAlign.center,
                ),
              ),
              IconButton(
                tooltip: t.timelineNext,
                icon: const Icon(Icons.chevron_right),
                onPressed: () => _move(1),
              ),
            ],
          ),
          ResultCalendar(month: _month, nights: widget.nights),
        ],
      ),
    );
  }
}
