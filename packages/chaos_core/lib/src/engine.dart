import 'dart:math';

import 'model.dart';
import 'nights.dart';
import 'schedule.dart';
import 'state.dart';
import 'store.dart';
import 'words.dart';

/// How long before bedtime the "I'm in bed" button appears.
const inBedWindow = Duration(hours: 6);

/// How long a shown word waits for a wake-up alarm before it expires.
const wordLifetime = Duration(hours: 24);

/// How long before the first wake-up alarm "I'm awake" appears.
const awakeWindow = Duration(hours: 6);

/// How long before the first wake-up alarm the silent "I'm awake" notice
/// appears.
const awakeNoticeLead = Duration(hours: 1);

/// How many nags and how many rings per alarm the plan looks ahead, so
/// Android keeps nagging and ringing on days the app never runs.
const planAhead = 3;

/// What the platform has to schedule next.
class Plan {
  const Plan({
    this.nags = const [],
    this.rings = const [],
    this.awake = const [],
  });

  /// When the bedtime nag pops up, earliest first; a time in the past
  /// means now.
  final List<DateTime> nags;

  /// The coming rings of every alarm, snoozes included, earliest first.
  final List<PlannedRing> rings;

  /// The coming mornings' first wake-up rings, for the silent "I'm awake"
  /// notice an hour before each.
  final List<DateTime> awake;

  DateTime? get nextNag => nags.isEmpty ? null : nags.first;
}

class PlannedRing {
  const PlannedRing(this.alarmId, this.at);

  final int alarmId;
  final DateTime at;
}

/// What a ringing alarm shows.
class RingScreen {
  const RingScreen.quiz(this.options, {this.letters = false, this.shown})
    : quiz = true,
      typing = false;
  const RingScreen.typing()
    : quiz = true,
      typing = true,
      letters = false,
      shown = null,
      options = const [];
  const RingScreen.dismiss()
    : quiz = false,
      typing = false,
      letters = false,
      shown = null,
      options = const [];

  /// Whether turning it off takes the quiz; else a plain dismiss button.
  final bool quiz;

  /// Whether the quiz is the typing quiz: a field to type the word into,
  /// no options.
  final bool typing;

  /// Whether the options are the word's first letters (the letter quiz)
  /// rather than whole words.
  final bool letters;

  /// On the broken teeth quiz, the letter positions shown of every option;
  /// the others are gaps.
  final List<int>? shown;
  final List<String> options;

  /// Whether the quiz never shows the word whole, so it is revealed after
  /// the right answer.
  bool get hidesWord => letters || shown != null || typing;
}

/// How a quiz answer went.
class QuizOutcome {
  /// A wrong pick: the quiz goes on without it, and the alarm keeps
  /// ringing.
  const QuizOutcome.wrong()
    : correct = false,
      next = false,
      wrongPicks = 0,
      word = null,
      stats = null,
      typed = null,
      typedOff = null;

  /// A right letter quiz round with more rounds to come; the alarm goes on
  /// ringing.
  const QuizOutcome.next()
    : correct = true,
      next = true,
      wrongPicks = 0,
      word = null,
      stats = null,
      typed = null,
      typedOff = null;

  const QuizOutcome.right({
    required this.wrongPicks,
    required String this.word,
    required QuizStats this.stats,
  }) : correct = true,
       next = false,
       typed = null,
       typedOff = null;

  /// The one try of the typing quiz: right with up to [typosAllowed]
  /// typos, else failed; either way the quiz is over.
  const QuizOutcome.typed({
    required String this.word,
    required String this.typed,
    required int this.typedOff,
    required QuizStats this.stats,
  }) : correct = typedOff <= typosAllowed,
       next = false,
       wrongPicks = 0;

  final bool correct;

  /// Whether the quiz goes on with the next letter quiz round.
  final bool next;

  /// After the right pick: how many wrong ones came first.
  final int wrongPicks;

  /// After the right pick: the word, and the statistics including tonight.
  final String? word;
  final QuizStats? stats;

  /// On the typing quiz: what was typed, and how many typos it had.
  final String? typed;
  final int? typedOff;

  /// Whether the night failed although the word was found in the end.
  bool get failed => correct && wrongPicks > 0;

  /// Whether the quiz is over: the right answer, or the typing quiz's one
  /// try; a wrong pick on the other quizzes lets it go on.
  bool get over => (correct && !next) || typed != null;
}

/// Every rule of the night. Each event reads the store, applies the rule
/// and writes the store back, so the engine holds no state of its own and
/// can be rebuilt whenever the app starts.
///
/// Events Android saw while the app was not running arrive later with the
/// moment they happened as `at`; everything else happens now.
class Engine {
  Engine({
    required this.store,
    required this.lists,
    this.nagLines = const [],
    required this.clock,
    Random? random,
  }) : _random = random ?? Random();

  final Store store;

  /// The words of each list the "Words" setting can select; a list that
  /// is missing or empty is never drawn from.
  final Map<WordList, List<String>> lists;

  /// What a nag says above its question; a nag without lines says nothing.
  final List<String> nagLines;
  final DateTime Function() clock;
  final Random _random;

  DateTime get _now => clock();

  /// What to schedule now.
  Plan plan() {
    final now = _now;
    final state = _load(now);
    final alarms = store.loadAlarms();
    final vacations = store.loadVacations();
    final settings = store.loadSettings();

    final nags = <DateTime>[];
    final night = state.night;
    final skipUntil = night?.expectedWake;
    // Until the word is shown, the open night still nags: again after a
    // snooze, or at the planned bedtime when "I'm in bed" came before it.
    final pending = night == null || night.word != null
        ? null
        : night.nagSnoozedUntil ??
              (night.lastNag == null ? night.plannedBedtime : null);
    if (pending != null && (skipUntil == null || pending.isBefore(skipUntil))) {
      nags.add(pending);
    }
    var cursor = now;
    for (var i = 0; nags.length < planAhead && i < planAhead + 1; i++) {
      final m = nextMorning(
        cursor,
        alarms,
        vacations,
        settings,
        lastRing: state.lastRing,
      );
      if (m == null) break;
      cursor = m.firstWakeUp;
      // The open night already had its nag.
      if (skipUntil != null && !m.firstWakeUp.isAfter(skipUntil)) continue;
      nags.add(m.bedtime);
    }

    final byId = {for (final a in alarms) a.id: a};
    state.alarmSnoozes.removeWhere((id, _) => !byId.containsKey(id));
    final rings = <PlannedRing>[];
    for (final a in alarms) {
      final last = state.lastRing[a.id];
      var after = last != null && last.isAfter(now) ? last : now;
      for (var i = 0; i < planAhead; i++) {
        final at = nextRingOf(a, after, vacations);
        if (at == null) break;
        rings.add(PlannedRing(a.id, at));
        after = at;
      }
      final snooze = state.alarmSnoozes[a.id];
      if (snooze != null) rings.add(PlannedRing(a.id, snooze));
    }
    rings.sort((a, b) => a.at.compareTo(b.at));
    final awake = <DateTime>[];
    // No notice for a morning whose quiz was taken already, nor while the
    // word waits to be fetched, where its turn-off would end the night and
    // the morning's alarms.
    final skipNotice =
        night != null &&
        (night.awake != null || (night.bedtime != null && night.word == null));
    final awakeUntil = skipNotice ? night.expectedWake : null;
    var after = now;
    for (var i = 0; awake.length < planAhead && i < planAhead + 1; i++) {
      final next = _firstWakeUpAfter(after, state, days: 8);
      if (next == null) break;
      if (awakeUntil == null || next.isAfter(awakeUntil)) awake.add(next);
      after = DateTime(next.year, next.month, next.day + 1);
    }
    _save(state);
    return Plan(nags: nags, rings: rings, awake: awake);
  }

  /// The first wake-up ring after [t] that has not rung or been cancelled
  /// yet, vacations respected, within the next [days] days.
  DateTime? _firstWakeUpAfter(DateTime t, EngineState state, {int days = 2}) {
    final alarms = store.loadAlarms();
    final vacations = store.loadVacations();
    DateTime? first;
    for (var d = 0; d <= days; d++) {
      final day = DateTime(t.year, t.month, t.day + d);
      for (final r in ringsOn(day, alarms, vacations)) {
        final done = state.lastRing[r.alarm.id];
        if (!r.alarm.wakeUp || !r.at.isAfter(t)) continue;
        if (done != null && !done.isBefore(r.at)) continue;
        if (first == null || r.at.isBefore(first)) first = r.at;
      }
      if (first != null) return first;
    }
    return null;
  }

  /// Whether the main screen offers "I'm awake" now: within [awakeWindow]
  /// before the next wake-up ring or while a wake-up alarm is snoozed,
  /// unless the quiz was taken already or the word still waits to be
  /// fetched, where its plain turn-off would end the night and the
  /// morning's alarms.
  bool get canSayAwake {
    final now = _now;
    final state = _load(now);
    if (state.night?.awake != null) return false;
    final current = _current(state, now);
    if (current != null && current.bedtime != null && current.word == null) {
      return false;
    }
    // After a snooze the morning's ring has rung, so the next one may be
    // tomorrow's; the snoozed alarm still waits to be answered.
    if (_snoozedWakeUp(state)) return true;
    final next = _firstWakeUpAfter(now, state);
    return next != null && !now.isBefore(next.subtract(awakeWindow));
  }

  /// Whether a wake-up alarm is snoozed and rings again.
  bool _snoozedWakeUp(EngineState state) =>
      state.alarmSnoozes.keys.any(_isWakeUp);

  /// Drops the snoozes of the wake-up alarms; reminder alarms still ring.
  void _dropWakeUpSnoozes(EngineState state) =>
      state.alarmSnoozes.removeWhere((id, _) => _isWakeUp(id));

  /// Whether the main screen offers "I'm up": after the "I'm awake" quiz,
  /// until the night ends.
  bool get canSayUp => _load(_now).night?.awake != null;

  /// What "I'm awake" shows: the night's quiz, or a plain turn-off.
  RingScreen awakeScreen() => _quiz();

  /// [picked] was chosen on the "I'm awake" quiz. The right word marks
  /// awake; the night waits for up, and the morning's wake-up alarm still
  /// rings with a plain dismiss. While a wake-up alarm is snoozed, it ends
  /// the night instead and cancels the snooze. A wrong one drops the word
  /// and makes the night a failure; a snooze keeps its time.
  QuizOutcome? awakeAnswer(String picked) {
    final t = _now;
    final state = _load(t);
    final night = state.night;
    final word = night?.word;
    if (night == null || word == null) return null;
    _fixForm(night, word);
    if (night.typing) {
      return _typedAnswer(
        state,
        night,
        word,
        picked,
        t,
        ends: _snoozedWakeUp(state),
      );
    }
    if (!_isRight(night, word, picked)) {
      if (!night.wrongPicks.contains(picked)) night.wrongPicks.add(picked);
      _save(state);
      return const QuizOutcome.wrong();
    }
    if (_nextRound(state, night)) return const QuizOutcome.next();
    // After a snooze the alarm already woke the user: the snooze is
    // cancelled and up is now.
    if (_snoozedWakeUp(state)) {
      _dropWakeUpSnoozes(state);
      return _found(state, night, word, t);
    }
    night.awake = t;
    _save(state);
    final wrong = night.wrongPicks.length;
    return QuizOutcome.right(
      wrongPicks: wrong,
      word: word,
      // Tonight counts already, although up is still to come.
      stats: QuizStats.of([
        ...store.loadRecords(),
        _record(night, _resultOf(night), t),
      ]),
    );
  }

  /// "I'm up" after the "I'm awake" quiz: the night ends with the quiz's
  /// result, and the rest of the morning's wake-up rings are cancelled.
  void up() {
    final t = _now;
    final state = _load(t);
    final night = state.night;
    if (night == null || night.awake == null) return;
    // Only the night's own morning: after a ring was snoozed, the next
    // wake-up ring after now may already be tomorrow's.
    final morning = night.expectedWake ?? _firstWakeUpAfter(t, state);
    if (morning != null) {
      for (final r in ringsOn(
        morning,
        store.loadAlarms(),
        store.loadVacations(),
      )) {
        if (!r.alarm.wakeUp) continue;
        state.alarmSnoozes.remove(r.alarm.id);
        final done = state.lastRing[r.alarm.id];
        if (!r.at.isAfter(t) || (done != null && !done.isBefore(r.at))) {
          continue;
        }
        state.lastRing[r.alarm.id] = r.at;
        if (r.alarm.oneTime) store.saveAlarm(r.alarm.copyWith(enabled: false));
      }
    }
    _end(state, night, _resultOf(night), t);
  }

  /// The result of a night whose quiz is over: on the typing quiz by the
  /// typos, else by the wrong picks before the word was found.
  NightResult _resultOf(OpenNight night) => switch (night.typedOff) {
    final off? when off > typosAllowed => NightResult.failure,
    null when night.wrongPicks.isNotEmpty => NightResult.failure,
    _ => NightResult.success,
  };

  /// The one try of the typing quiz. When [ends], the night ends with it
  /// and a waiting snooze is dropped; else, before the alarm on "I'm
  /// awake", it marks awake and the night waits for up.
  QuizOutcome _typedAnswer(
    EngineState state,
    OpenNight night,
    String word,
    String typed,
    DateTime t, {
    required bool ends,
  }) {
    final off = night.typedOff = typos(typed, word);
    final List<NightRecord> records;
    if (ends) {
      _dropWakeUpSnoozes(state);
      _end(state, night, _resultOf(night), t);
      records = store.loadRecords();
    } else {
      night.awake = t;
      _save(state);
      records = [...store.loadRecords(), _record(night, _resultOf(night), t)];
    }
    return QuizOutcome.typed(
      word: word,
      typed: typed.trim(),
      typedOff: off,
      stats: QuizStats.of(records),
    );
  }

  /// "I'm awake" without a word: the night ends as "no word", or nothing is
  /// recorded when there was no night; the morning's alarms are cancelled.
  void awakeDismiss() {
    final t = _now;
    final state = _load(t);
    // After a snooze the next wake-up ring after now may be tomorrow's.
    if (_snoozedWakeUp(state)) {
      _dropWakeUpSnoozes(state);
    } else {
      _cancelMorning(state, t);
    }
    final night = state.night;
    if (night != null) {
      _end(state, night, NightResult.noWord, t);
    } else {
      _save(state);
    }
  }

  /// Cancels the rest of the coming morning's wake-up rings; reminder
  /// alarms still ring.
  void _cancelMorning(EngineState state, DateTime t) {
    final next = _firstWakeUpAfter(t, state);
    if (next == null) return;
    for (final r in ringsOn(next, store.loadAlarms(), store.loadVacations())) {
      if (!r.alarm.wakeUp || r.at.isBefore(next)) continue;
      state.lastRing[r.alarm.id] = r.at;
      state.alarmSnoozes.remove(r.alarm.id);
      if (r.alarm.oneTime) store.saveAlarm(r.alarm.copyWith(enabled: false));
    }
  }

  /// Whether the main screen offers "I'm in bed" now.
  bool get canSayInBed {
    final now = _now;
    final state = _load(now);
    final night = _current(state, now);
    if (night != null) return night.bedtime == null;
    final morning = _nextMorning(state, now);
    if (morning == null) return false;
    return !now.isBefore(morning.bedtime.subtract(inBedWindow));
  }

  /// Whether the main screen offers the word now: in bed, without it yet.
  bool get canFetchWord {
    final now = _now;
    final night = _current(_load(now), now);
    return night != null && night.bedtime != null && night.word == null;
  }

  /// Whether a nag still belongs to a night: from the "I'm in bed" window
  /// on until that night's morning. Outside it, a nag left open is stale.
  bool get isBedtime {
    final now = _now;
    final state = _load(now);
    if (_current(state, now) != null) return true;
    final morning = _nextMorning(state, now);
    return morning != null &&
        !now.isBefore(morning.bedtime.subtract(inBedWindow));
  }

  /// The nag popped up. Outside bedtime, a nag that fired late is dropped.
  void nagShown({DateTime? at}) {
    final t = at ?? _now;
    final state = _load(t);
    final night = _bedtimeNight(state, t);
    if (night == null) return;
    night
      ..lastNag = t
      ..nagSnoozedUntil = null
      ..nagLine = nagLines.isEmpty
          ? null
          : state.lineDeck.next(nagLines, _random);
    _save(state);
  }

  /// The line on the nag last shown tonight; null without one.
  String? get nagLine {
    final now = _now;
    return _current(_load(now), now)?.nagLine;
  }

  /// "I'm in bed" on the main screen: marks in bed, without the word; the
  /// nag still comes and asks for it. Returns whether it counted; outside
  /// bedtime or once in bed nothing changes.
  bool inBed() {
    final t = _now;
    final state = _load(t);
    final night = _bedtimeNight(state, t);
    if (night == null || night.bedtime != null) return false;
    night.bedtime = t;
    _save(state);
    return true;
  }

  /// Yes on the nag, or the word button once in bed: shows the word and
  /// marks asleep, and in bed too when it was not given before. Returns the
  /// word to remember; null outside bedtime or when tonight's word was
  /// already shown, and then nothing changes.
  String? wordNow() {
    final t = _now;
    final state = _load(t);
    final night = _bedtimeNight(state, t);
    if (night == null || night.word != null) return null;
    // A random selected list, every list as likely, then that list's next
    // word.
    final selected = _filled(store.loadSettings().words);
    final list = selected.length == 1
        ? selected.single
        : selected[_random.nextInt(selected.length)];
    final word = state.deck(list).next(lists[list]!, _random);
    night
      ..bedtime ??= t
      ..asleep = t
      ..word = word
      ..list = list
      ..nagSnoozedUntil = null;
    _save(state);
    return word;
  }

  /// The nag was snoozed for [length]; ignored outside bedtime.
  void snoozeNag(Duration length) {
    final t = _now;
    final state = _load(t);
    final night = _bedtimeNight(state, t);
    if (night == null) return;
    night.nagSnoozedUntil = t.add(length);
    _save(state);
  }

  /// Alarm [alarmId] started ringing.
  void ring(int alarmId, {DateTime? at}) {
    final t = at ?? _now;
    final state = _load(t);
    state.lastRing[alarmId] = t;
    state.alarmSnoozes.remove(alarmId);
    final night = state.night;
    if (night != null &&
        night.awake != null &&
        night.firstRing == null &&
        _isWakeUp(alarmId)) {
      night.firstRing = t;
    }
    final alarm = _alarm(alarmId);
    if (alarm != null && alarm.oneTime && alarm.enabled) {
      store.saveAlarm(alarm.copyWith(enabled: false));
    }
    _save(state);
  }

  /// What the ringing alarm [alarmId] shows: the quiz on a wake-up alarm
  /// while the night's word waits, else a plain dismiss button, also after
  /// the "I'm awake" quiz.
  RingScreen screenFor(int alarmId) {
    final alarm = _alarm(alarmId);
    if (alarm == null || !alarm.wakeUp) return const RingScreen.dismiss();
    if (_load(_now).night?.awake != null) return const RingScreen.dismiss();
    return _quiz();
  }

  /// The quiz for the night's word: the same options all night, minus the
  /// ones already picked wrongly; a plain dismiss without a word.
  ///
  /// The form, letter quiz, word quiz or broken teeth quiz, follows the
  /// settings when the quiz first shows and stays for the night.
  RingScreen _quiz() {
    final state = _load(_now);
    final night = state.night;
    final word = night?.word;
    if (night == null || word == null) return const RingScreen.dismiss();
    _fixForm(night, word);
    _save(state);
    if (night.typing) return const RingScreen.typing();
    final rounds = night.rounds;
    final options = rounds == null ? night.options! : rounds[night.solved];
    return RingScreen.quiz(
      [
        for (final o in options)
          if (!night.wrongPicks.contains(o)) o,
      ],
      letters: rounds != null,
      shown: night.shown,
    );
  }

  /// Settles the night's quiz form and options the first time they are
  /// needed.
  void _fixForm(OpenNight night, String word) {
    if (night.options != null || night.rounds != null || night.typing) {
      return;
    }
    // The wrong options come from the word's own list.
    final words = _listOf(night, word);
    switch (store.loadSettings().quiz) {
      case QuizForm.word:
        night.options = quizOptions(word, words, _random);
      case QuizForm.letters:
        night.rounds = letterRounds(word, words, _random);
      case QuizForm.brokenTeeth:
        final shown = night.shown = brokenTeethShown(word.length, _random);
        night.options = brokenTeethOptions(word, shown, words, _random);
      case QuizForm.typing:
        night.typing = true;
    }
  }

  /// Whether [picked] is right on the quiz as it stands: the word, or on
  /// the letter quiz the word's beginning one letter past what was found.
  bool _isRight(OpenNight night, String word, String picked) =>
      night.rounds == null
      ? picked == word
      : picked == word.substring(0, night.solved + 1);

  /// After a right pick: whether a letter quiz round follows, counting this
  /// one as solved.
  bool _nextRound(EngineState state, OpenNight night) {
    final rounds = night.rounds;
    if (rounds == null || night.solved + 1 >= rounds.length) return false;
    night.solved++;
    _save(state);
    return true;
  }

  /// Alarm [alarmId] was snoozed, on its screen or, while the app was not
  /// running, from its notification; it rings again after the alarm
  /// snooze.
  void snoozeAlarm(int alarmId, {DateTime? at}) {
    final t = at ?? _now;
    final state = _load(t);
    state.alarmSnoozes[alarmId] = t.add(store.loadSettings().alarmSnooze);
    _save(state);
  }

  /// [picked] was chosen on the quiz of alarm [alarmId]. The right word
  /// ends the night; a wrong one drops that word from the quiz and makes
  /// the night a failure, while the alarm keeps ringing.
  QuizOutcome? answer(int alarmId, String picked) {
    final t = _now;
    final state = _load(t);
    state.alarmSnoozes.remove(alarmId);
    final night = state.night;
    final word = night?.word;
    if (night == null || word == null) {
      _save(state);
      return null;
    }
    _fixForm(night, word);
    if (night.typing) {
      return _typedAnswer(state, night, word, picked, t, ends: true);
    }
    if (!_isRight(night, word, picked)) {
      if (!night.wrongPicks.contains(picked)) night.wrongPicks.add(picked);
      _save(state);
      return const QuizOutcome.wrong();
    }
    if (_nextRound(state, night)) return const QuizOutcome.next();
    return _found(state, night, word, t);
  }

  /// The right word ends the night: a success, or a failure graded by the
  /// wrong picks before it.
  QuizOutcome _found(
    EngineState state,
    OpenNight night,
    String word,
    DateTime t,
  ) {
    final wrong = night.wrongPicks.length;
    _end(state, night, _resultOf(night), t);
    return QuizOutcome.right(
      wrongPicks: wrong,
      word: word,
      stats: QuizStats.of(store.loadRecords()),
    );
  }

  /// Whether the main screen shows the hint card.
  bool get pendingHint => _load(_now).pendingHint;

  /// The hint card was read.
  void dismissHint() {
    final state = _load(_now)..pendingHint = false;
    _save(state);
  }

  /// Alarm [alarmId] was turned off with the plain dismiss button. On a
  /// wake-up alarm that ends the night: as up after the "I'm awake" quiz,
  /// or after a night without a word.
  void dismiss(int alarmId) {
    final t = _now;
    final state = _load(t);
    state.alarmSnoozes.remove(alarmId);
    final night = state.night;
    if (night != null && _isWakeUp(alarmId) && night.awake != null) {
      _end(state, night, _resultOf(night), t);
    } else if (night != null && night.word == null && _isWakeUp(alarmId)) {
      _end(state, night, NightResult.noWord, t);
    } else {
      _save(state);
    }
  }

  /// Alarm [alarmId] rang unanswered until its timeout. When no other
  /// wake-up alarm of the morning is left, the night ends: missed, or a
  /// failure when a wrong word was already picked; after the "I'm awake"
  /// quiz with its result, up when the first ring started.
  void timeout(int alarmId, {DateTime? at}) {
    final t = at ?? _now;
    final state = _load(t);
    state.alarmSnoozes.remove(alarmId);
    final night = state.night;
    final otherSnoozed = state.alarmSnoozes.keys.any(_isWakeUp);
    final laterToday = wakeUpLaterToday(
      t,
      store.loadAlarms(),
      store.loadVacations(),
      exceptAlarmId: alarmId,
    );
    if (night != null && _isWakeUp(alarmId) && !otherSnoozed && !laterToday) {
      // The quiz page showed the result and any hint already.
      if (night.awake != null) {
        return _end(state, night, _resultOf(night), night.firstRing ?? t);
      }
      final failed = night.wrongPicks.isNotEmpty;
      _end(state, night, failed ? NightResult.failure : NightResult.missed, t);
      // No page follows a timeout: a due hint waits for the main screen.
      if (failed && QuizStats.of(store.loadRecords()).showHint) {
        final after = _load(t)..pendingHint = true;
        _save(after);
      }
    } else {
      _save(state);
    }
  }

  /// The lists of [wanted] that have words, else every list that has.
  List<WordList> _filled(Set<WordList> wanted) {
    bool filled(WordList l) => lists[l]?.isNotEmpty ?? false;
    final selected = [
      for (final l in WordList.values)
        if (wanted.contains(l) && filled(l)) l,
    ];
    if (selected.isNotEmpty) return selected;
    final any = [
      for (final l in WordList.values)
        if (filled(l)) l,
    ];
    if (any.isEmpty) throw StateError('no word list has words');
    return any;
  }

  /// The words of the list [word] came from; for a night from before the
  /// lists were pooled, the first list holding it, else the selected ones.
  List<String> _listOf(OpenNight night, String word) {
    if (lists[night.list] case final words? when words.isNotEmpty) {
      return words;
    }
    for (final l in WordList.values) {
      if (lists[l]?.contains(word) ?? false) return lists[l]!;
    }
    return [for (final l in _filled(store.loadSettings().words)) ...lists[l]!];
  }

  /// The list tonight's word came from; null before the word was shown.
  WordList? tonightsList() => _load(_now).night?.list;

  /// The state as of [t]: a word nobody was asked about within a day is
  /// gone, and the night with it.
  EngineState _load(DateTime t) {
    final state = store.loadState();
    final night = state.night;
    if (night != null &&
        state.alarmSnoozes.isEmpty &&
        t.difference(night.effectiveBedtime) > wordLifetime) {
      state.night = null;
    }
    return state;
  }

  /// The open night, unless its morning is over: a new evening's nag or
  /// "I'm in bed" after that morning starts a new night.
  OpenNight? _current(EngineState state, DateTime t) {
    final night = state.night;
    final wake = night?.expectedWake;
    if (night == null || (wake != null && t.isAfter(wake))) return null;
    return night;
  }

  /// The night a bedtime action at [t] belongs to: the open one, else a new
  /// one from the "I'm in bed" window on; null outside bedtime, so a stray
  /// action after the morning started cannot open the next night early.
  OpenNight? _bedtimeNight(EngineState state, DateTime t) {
    final current = _current(state, t);
    if (current != null) return current;
    final morning = _nextMorning(state, t);
    if (morning == null || t.isBefore(morning.bedtime.subtract(inBedWindow))) {
      return null;
    }
    return state.night = OpenNight(
      plannedBedtime: morning.bedtime,
      expectedWake: morning.firstWakeUp,
    );
  }

  void _save(EngineState state) => store.saveState(state);

  void _end(
    EngineState state,
    OpenNight night,
    NightResult result,
    DateTime t,
  ) {
    store.addRecord(_record(night, result, t));
    state.night = null;
    _save(state);
  }

  /// What [night] records when it ends at [t].
  NightRecord _record(OpenNight night, NightResult result, DateTime t) =>
      NightRecord(
        plannedBedtime: night.plannedBedtime,
        bedtime: night.effectiveBedtime,
        bedtimeAssumed: night.bedtime == null,
        asleep: night.effectiveAsleep,
        asleepAssumed: night.asleep == null,
        awake: night.awake,
        end: t,
        result: result,
        word: night.word,
        wrongPicks: night.wrongPicks.length,
        typedOff: night.typedOff,
      );

  Morning? _nextMorning(EngineState state, DateTime t) => nextMorning(
    t,
    store.loadAlarms(),
    store.loadVacations(),
    store.loadSettings(),
    lastRing: state.lastRing,
  );

  Alarm? _alarm(int id) {
    for (final a in store.loadAlarms()) {
      if (a.id == id) return a;
    }
    return null;
  }

  bool _isWakeUp(int alarmId) => _alarm(alarmId)?.wakeUp ?? false;
}
