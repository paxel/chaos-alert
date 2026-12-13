import 'model.dart';
import 'words.dart';

/// The night between the first nag (or "I'm in bed") and the end of the
/// night.
class OpenNight {
  OpenNight({
    required this.plannedBedtime,
    this.expectedWake,
    this.lastNag,
    this.bedtime,
    this.asleep,
    this.awake,
    this.firstRing,
    this.word,
    this.list,
    this.nagSnoozedUntil,
    this.options,
    this.rounds,
    this.shown,
    this.solved = 0,
    this.typing = false,
    this.typedOff,
    List<String>? wrongPicks,
    this.nagLine,
  }) : wrongPicks = wrongPicks ?? [];

  factory OpenNight.fromJson(Map<String, Object?> json) => OpenNight(
    plannedBedtime: _time(json['plannedBedtime'])!,
    expectedWake: _time(json['expectedWake']),
    lastNag: _time(json['lastNag']),
    bedtime: _time(json['bedtime']),
    // Before asleep was kept apart, the word came with the bedtime.
    asleep:
        _time(json['asleep']) ??
        (json['word'] == null ? null : _time(json['bedtime'])),
    awake: _time(json['awake']),
    firstRing: _time(json['firstRing']),
    word: json['word'] as String?,
    list: switch (json['list']) {
      final String name => WordList.values.asNameMap()[name],
      _ => null,
    },
    nagSnoozedUntil: _time(json['nagSnoozedUntil']),
    options: (json['options'] as List?)?.cast<String>().toList(),
    rounds: (json['rounds'] as List?)
        ?.map((r) => (r as List).cast<String>().toList())
        .toList(),
    shown: (json['shown'] as List?)?.cast<int>().toList(),
    solved: json['solved'] as int? ?? 0,
    typing: json['typing'] as bool? ?? false,
    typedOff: json['typedOff'] as int?,
    wrongPicks: (json['wrongPicks'] as List?)?.cast<String>().toList(),
    nagLine: json['nagLine'] as String?,
  );

  final DateTime plannedBedtime;

  /// The first wake-up ring of the morning this night was opened for.
  final DateTime? expectedWake;

  /// When the nag was last shown.
  DateTime? lastNag;

  /// When the user said they were in bed; null until then.
  DateTime? bedtime;

  /// When the word was shown; null until then.
  DateTime? asleep;

  /// When the quiz was answered with "I'm awake"; the night then waits for
  /// up.
  DateTime? awake;

  /// After [awake]: when the morning's first wake-up alarm started ringing,
  /// up for a morning that timed out.
  DateTime? firstRing;

  /// The word shown at [asleep].
  String? word;

  /// The list [word] came from; null for a word shown before the lists
  /// could be pooled.
  WordList? list;

  /// When the snoozed nag comes back.
  DateTime? nagSnoozedUntil;

  /// The night's four word quiz or broken teeth quiz options, fixed once
  /// first shown.
  List<String>? options;

  /// The night's letter quiz rounds, fixed once first shown; null on a
  /// word quiz night.
  List<List<String>>? rounds;

  /// The letter positions the broken teeth quiz shows, fixed once first
  /// shown; null on other nights.
  List<int>? shown;

  /// How many letter quiz rounds were answered right.
  int solved;

  /// Whether the night's quiz is the typing quiz, fixed once first shown.
  bool typing;

  /// After the typing quiz: how many typos the typed word had.
  int? typedOff;

  /// The options already picked wrongly; they are not shown again.
  final List<String> wrongPicks;

  /// The line on the nag last shown, kept while that nag shows again.
  String? nagLine;

  /// The bedtime the night records: confirmed, else the last nag.
  DateTime get effectiveBedtime => bedtime ?? lastNag ?? plannedBedtime;

  /// The asleep the night records: the word, else the last nag, but never
  /// before the bedtime.
  DateTime get effectiveAsleep {
    final asleep = this.asleep;
    if (asleep != null) return asleep;
    final nag = lastNag;
    final bed = effectiveBedtime;
    return nag != null && nag.isAfter(bed) ? nag : bed;
  }

  Map<String, Object?> toJson() => {
    'plannedBedtime': plannedBedtime.toIso8601String(),
    'expectedWake': expectedWake?.toIso8601String(),
    'lastNag': lastNag?.toIso8601String(),
    'bedtime': bedtime?.toIso8601String(),
    'asleep': asleep?.toIso8601String(),
    'awake': awake?.toIso8601String(),
    'firstRing': firstRing?.toIso8601String(),
    'word': word,
    'list': list?.name,
    'nagSnoozedUntil': nagSnoozedUntil?.toIso8601String(),
    'options': options,
    'rounds': rounds,
    'shown': shown,
    'solved': solved,
    'typing': typing,
    'typedOff': typedOff,
    'wrongPicks': wrongPicks,
    'nagLine': nagLine,
  };
}

/// What the engine remembers between events.
class EngineState {
  EngineState({
    this.night,
    Map<int, DateTime>? alarmSnoozes,
    Map<int, DateTime>? lastRing,
    Map<WordList, WordDeck>? decks,
    WordDeck? lineDeck,
    this.setupDone = false,
    this.overlayAsked = false,
    this.pendingHint = false,
  }) : alarmSnoozes = alarmSnoozes ?? {},
       lastRing = lastRing ?? {},
       decks = decks ?? {},
       lineDeck = lineDeck ?? WordDeck();

  factory EngineState.fromJson(Map<String, Object?> json) {
    final night = json['night'] as Map<String, Object?>?;
    return EngineState(
      night: night == null ? null : OpenNight.fromJson(night),
      alarmSnoozes: _times(json['alarmSnoozes']),
      lastRing: _times(json['lastRing']),
      decks: _decks(json),
      lineDeck: _deck(json['lineDeck']),
      setupDone: json['setupDone'] as bool? ?? false,
      overlayAsked: json['overlayAsked'] as bool? ?? false,
      pendingHint: json['pendingHint'] as bool? ?? false,
    );
  }

  OpenNight? night;

  /// Alarm id to the moment its snooze rings again.
  final Map<int, DateTime> alarmSnoozes;

  /// Alarm id to the moment it last started ringing.
  final Map<int, DateTime> lastRing;

  /// Each word list's own deck, made on first use.
  final Map<WordList, WordDeck> decks;

  /// The deck of [list].
  WordDeck deck(WordList list) => decks.putIfAbsent(list, WordDeck.new);

  /// The nag lines, worked through like the words.
  final WordDeck lineDeck;

  /// Whether the first-start setup was walked through.
  bool setupDone;

  /// Whether the setup asked for "Display over other apps". A setup done
  /// before that step existed asks for it once more.
  bool overlayAsked;

  /// The hint is due but no page showed it: the streak's fifth failure
  /// ended in a timeout. The main screen shows it once.
  bool pendingHint;

  Map<String, Object?> toJson() => {
    'night': night?.toJson(),
    'alarmSnoozes': {
      for (final e in alarmSnoozes.entries)
        '${e.key}': e.value.toIso8601String(),
    },
    'lastRing': {
      for (final e in lastRing.entries) '${e.key}': e.value.toIso8601String(),
    },
    'decks': {
      for (final e in decks.entries)
        e.key.name: {'order': e.value.order, 'cursor': e.value.cursor},
    },
    'lineDeck': {'order': lineDeck.order, 'cursor': lineDeck.cursor},
    'setupDone': setupDone,
    'overlayAsked': overlayAsked,
    'pendingHint': pendingHint,
  };
}

/// The decks by list; before the lists were pooled, the less common deck
/// was "deck" and the simple one "simpleDeck".
Map<WordList, WordDeck> _decks(Map<String, Object?> json) {
  final names = WordList.values.asNameMap();
  return {
    WordList.lessCommon: ?_deck(json['deck']),
    WordList.simple: ?_deck(json['simpleDeck']),
    for (final e
        in ((json['decks'] as Map<String, Object?>?) ?? const {}).entries)
      ?names[e.key]: ?_deck(e.value),
  };
}

WordDeck? _deck(Object? value) {
  final deck = value as Map<String, Object?>?;
  return deck == null
      ? null
      : WordDeck(
          order: (deck['order'] as List).cast<int>().toList(),
          cursor: deck['cursor'] as int,
        );
}

DateTime? _time(Object? value) =>
    value == null ? null : DateTime.parse(value as String);

Map<int, DateTime> _times(Object? value) => {
  for (final e in ((value as Map?) ?? const {}).entries)
    int.parse(e.key as String): DateTime.parse(e.value as String),
};
