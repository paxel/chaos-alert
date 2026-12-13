import 'dart:math';

import 'package:chaos_core/chaos_core.dart';
import 'package:test/test.dart';

const weekdays = {
  DateTime.monday,
  DateTime.tuesday,
  DateTime.wednesday,
  DateTime.thursday,
  DateTime.friday,
};

const words = [
  'verdict',
  'venture',
  'harbour',
  'lantern',
  'quarrel',
  'nimbus',
  'ember',
  'tundra',
];

const simpleWords = [
  'window',
  'garden',
  'letter',
  'travel',
  'basket',
  'candle',
];

/// October 2026; the 5th is a Monday.
DateTime at(int day, int h, [int m = 0]) => DateTime(2026, 10, day, h, m);

/// An engine over a memory store whose clock the test moves; the word quiz
/// unless [quiz] says otherwise.
class Night {
  Night({List<String> nagLines = const [], QuizForm quiz = QuizForm.word}) {
    store.saveSettings(Settings(quiz: quiz));
    engine = Engine(
      store: store,
      lists: {WordList.lessCommon: words, WordList.simple: simpleWords},
      nagLines: nagLines,
      clock: () => now,
      random: Random(1),
    );
  }

  final store = MemoryStore();
  late final Engine engine;
  DateTime now = at(5, 12);

  Alarm alarm(
    int h,
    int m, {
    Set<int> days = weekdays,
    DateTime? date,
    bool wakeUp = true,
  }) => store.saveAlarm(
    Alarm(
      id: 0,
      time: ClockTime(h, m),
      weekdays: date == null ? days : const {},
      date: date,
      wakeUp: wakeUp,
    ),
  );

  NightRecord get last => store.loadRecords().last;

  /// The alarm rings now; returns what its screen shows.
  RingScreen ring(int alarmId) {
    engine.ring(alarmId);
    return engine.screenFor(alarmId);
  }

  /// The quiz option that is not [word].
  String wrong(RingScreen screen, String word) =>
      screen.options.firstWhere((o) => o != word);
}

void main() {
  late Night n;
  setUp(() => n = Night());

  group('nag', () {
    test('is planned at the bedtime of the next wake-up morning', () {
      n.alarm(6, 30);
      expect(n.engine.plan().nextNag, at(5, 22, 30));
    });

    test('is not planned without a wake-up alarm', () {
      n.alarm(6, 30, wakeUp: false);
      expect(n.engine.plan().nextNag, isNull);
    });

    test('is not planned again tonight once it was shown and not answered', () {
      n.alarm(6, 30);
      n.now = at(5, 22, 30);
      n.engine.nagShown();
      expect(n.engine.plan().nextNag, at(6, 22, 30));
    });

    test('comes back after a snooze', () {
      n.alarm(6, 30);
      n.now = at(5, 22, 30);
      n.engine.nagShown();
      n.engine.snoozeNag(const Duration(hours: 2));
      expect(n.engine.plan().nextNag, at(6, 0, 30));
    });

    test('a snooze past the alarm drops tonight\'s nag', () {
      n.alarm(6, 30);
      n.now = at(6, 4);
      n.engine.nagShown();
      n.engine.snoozeNag(const Duration(hours: 3));
      expect(n.engine.plan().nextNag, at(6, 22, 30));
    });

    test('stops for tonight once the user is in bed', () {
      n.alarm(6, 30);
      n.now = at(5, 22, 30);
      n.engine.nagShown();
      n.engine.wordNow();
      expect(n.engine.plan().nextNag, at(6, 22, 30));
    });

    test('shows a line from the list and keeps it while that nag shows '
        'again', () {
      n = Night(nagLines: ['one', 'two', 'three']);
      n.alarm(6, 30);
      n.now = at(5, 22, 30);
      expect(n.engine.nagLine, isNull);
      n.engine.nagShown();
      final line = n.engine.nagLine;
      expect(['one', 'two', 'three'], contains(line));
      n.now = at(5, 22, 35);
      expect(n.engine.nagLine, line);
    });

    test('every nag after a snooze gets the next line, none repeating until '
        'all were shown', () {
      n = Night(nagLines: ['one', 'two', 'three']);
      n.alarm(6, 30);
      final shown = <String?>[];
      for (var i = 0; i < 3; i++) {
        n.now = at(5, 22, 30 + 10 * i);
        n.engine.nagShown();
        shown.add(n.engine.nagLine);
        n.engine.snoozeNag(const Duration(minutes: 10));
      }
      expect(shown.toSet(), {'one', 'two', 'three'});
      n.now = at(5, 23, 0);
      n.engine.nagShown();
      expect(['one', 'two', 'three'], contains(n.engine.nagLine));
    });

    test('says nothing without lines', () {
      n.alarm(6, 30);
      n.now = at(5, 22, 30);
      n.engine.nagShown();
      expect(n.engine.nagLine, isNull);
    });

    test('a past bedtime with no night yet nags right away', () {
      n.now = at(5, 23);
      n.alarm(6, 30);
      expect(n.engine.plan().nextNag!.isAfter(n.now), isFalse);
    });
  });

  group('outside bedtime', () {
    /// Yes at 23:00, the 06:30 alarm rings and is snoozed at 06:31.
    String snoozedMorning() {
      final a = n.alarm(6, 30);
      n.now = at(5, 23);
      n.engine.nagShown();
      final word = n.engine.wordNow()!;
      n.now = at(6, 6, 30);
      n.ring(a.id);
      n.now = at(6, 6, 31);
      n.engine.snoozeAlarm(a.id);
      return word;
    }

    test("\"I'm in bed\" after the morning started gives no word and keeps "
        "the night's word", () {
      final word = snoozedMorning();
      expect(n.engine.canSayInBed, isFalse);
      expect(n.engine.wordNow(), isNull);
      expect(n.store.loadState().night!.word, word);
    });

    test('a nag firing after the morning started opens no night', () {
      final word = snoozedMorning();
      n.engine.nagShown();
      expect(n.engine.canSayInBed, isFalse);
      expect(n.store.loadState().night!.word, word);
      expect(n.engine.plan().nextNag, at(6, 22, 30));
    });

    test('a nag snoozed after the morning started is ignored', () {
      snoozedMorning();
      n.engine.snoozeNag(const Duration(minutes: 10));
      expect(n.engine.plan().nextNag, at(6, 22, 30));
    });

    test('a second "I\'m in bed" on the same night gives no word', () {
      n.alarm(6, 30);
      n.now = at(5, 23);
      final word = n.engine.wordNow()!;
      expect(n.engine.wordNow(), isNull);
      expect(n.store.loadState().night!.word, word);
    });

    test('a snooze from the notification counts from when it was tapped', () {
      final a = n.alarm(6, 30);
      n.now = at(6, 6, 30);
      n.engine.ring(a.id);
      n.now = at(6, 6, 45);
      n.engine.snoozeAlarm(a.id, at: at(6, 6, 31));
      expect(
        n.engine.plan().rings.where((r) => r.alarmId == a.id).first.at,
        at(6, 6, 40),
      );
    });
  });

  group('in bed', () {
    test('shows a word from the list', () {
      n.alarm(6, 30);
      n.now = at(5, 22, 30);
      expect(words, contains(n.engine.wordNow()));
    });

    test('the button appears six hours before bedtime', () {
      n.alarm(6, 30);
      n.now = at(5, 16, 29);
      expect(n.engine.canSayInBed, isFalse);
      n.now = at(5, 16, 30);
      expect(n.engine.canSayInBed, isTrue);
    });

    test('the button is gone once the user said so', () {
      n.alarm(6, 30);
      n.now = at(5, 21);
      expect(n.engine.inBed(), isTrue);
      expect(n.engine.canSayInBed, isFalse);
      expect(n.engine.inBed(), isFalse);
    });

    test('is the in bed moment only: no word, the word button appears and '
        'the nag still comes at the planned bedtime', () {
      n.alarm(6, 30);
      n.now = at(5, 18);
      expect(n.engine.canFetchWord, isFalse);
      n.engine.inBed();
      final night = n.store.loadState().night!;
      expect(night.bedtime, at(5, 18));
      expect(night.word, isNull);
      expect(n.engine.canFetchWord, isTrue);
      expect(n.engine.plan().nextNag, at(5, 22, 30));
    });

    test('Later on the nag asks again after the snooze', () {
      n.alarm(6, 30);
      n.now = at(5, 21);
      n.engine.inBed();
      n.now = at(5, 22, 30);
      n.engine.nagShown();
      n.engine.snoozeNag(const Duration(minutes: 10));
      expect(n.engine.plan().nextNag, at(5, 22, 40));
    });

    test('the word marks asleep, stops the nags and keeps the in bed '
        'moment', () {
      final a = n.alarm(6, 30);
      n.now = at(5, 21);
      n.engine.inBed();
      n.now = at(5, 22, 50);
      final word = n.engine.wordNow()!;
      expect(n.engine.canFetchWord, isFalse);
      expect(n.engine.plan().nextNag, at(6, 22, 30));
      n.now = at(6, 6, 30);
      n.ring(a.id);
      n.engine.answer(a.id, word);
      expect(n.last.bedtime, at(5, 21));
      expect(n.last.bedtimeAssumed, isFalse);
      expect(n.last.asleep, at(5, 22, 50));
      expect(n.last.asleepAssumed, isFalse);
      expect(n.last.inBed, const Duration(hours: 9, minutes: 30));
      expect(n.last.asleepFor, const Duration(hours: 7, minutes: 40));
    });

    test('Yes on the nag without "I\'m in bed" is in bed and asleep at '
        'once', () {
      final a = n.alarm(6, 30);
      n.now = at(5, 22, 30);
      n.engine.nagShown();
      final word = n.engine.wordNow()!;
      n.now = at(6, 6, 30);
      n.ring(a.id);
      n.engine.answer(a.id, word);
      expect(n.last.bedtime, at(5, 22, 30));
      expect(n.last.asleep, at(5, 22, 30));
      expect(n.last.awakeAt, at(6, 6, 30));
    });

    test('in bed without ever fetching the word: asleep is the last '
        'unanswered nag, and the night has no word', () {
      final a = n.alarm(6, 30);
      n.now = at(5, 21);
      n.engine.inBed();
      n.engine.nagShown(at: at(5, 22, 30));
      n.engine.snoozeNag(const Duration(minutes: 10));
      n.engine.nagShown(at: at(5, 22, 40));
      n.now = at(6, 6, 30);
      expect(n.ring(a.id).quiz, isFalse);
      n.engine.dismiss(a.id);
      expect(n.last.result, NightResult.noWord);
      expect(n.last.bedtime, at(5, 21));
      expect(n.last.asleep, at(5, 22, 40));
      expect(n.last.asleepAssumed, isTrue);
    });

    test('an assumed asleep is never before the in bed moment', () {
      final a = n.alarm(6, 30);
      n.engine.nagShown(at: at(5, 22, 30));
      n.now = at(5, 23);
      n.engine.inBed();
      n.now = at(6, 6, 30);
      n.ring(a.id);
      n.engine.dismiss(a.id);
      expect(n.last.asleep, at(5, 23));
    });

    test('the button stays while an unanswered nag is open', () {
      n.alarm(6, 30);
      n.now = at(5, 22, 30);
      n.engine.nagShown();
      n.now = at(5, 23);
      expect(n.engine.canSayInBed, isTrue);
    });

    test('a nag belongs to bedtime from the window until the morning', () {
      n.alarm(6, 30);
      n.now = at(5, 16, 29);
      expect(n.engine.isBedtime, isFalse);
      n.now = at(5, 22, 30);
      n.engine.nagShown();
      expect(n.engine.isBedtime, isTrue);
      n.engine.wordNow();
      expect(n.engine.isBedtime, isTrue);
      n.now = at(6, 6, 31);
      expect(n.engine.isBedtime, isFalse);
    });

    test('an unanswered nag is stale once the morning started', () {
      n.alarm(6, 30);
      n.now = at(5, 22, 30);
      n.engine.nagShown();
      n.now = at(6, 6, 31);
      expect(n.engine.isBedtime, isFalse);
    });

    test('the word fetched early cancels the evening nag', () {
      n.alarm(6, 30);
      n.now = at(5, 21, 45);
      n.engine.wordNow();
      expect(n.engine.plan().nextNag, at(6, 22, 30));
    });

    test('a word is never repeated before the list is used up', () {
      final a = n.alarm(6, 30, days: {1, 2, 3, 4, 5, 6, 7});
      final seen = <String>[];
      for (var i = 0; i < words.length; i++) {
        n.now = at(5 + i, 22, 30);
        seen.add(n.engine.wordNow()!);
        n.now = at(6 + i, 6, 30);
        expect(n.ring(a.id).quiz, isTrue);
        n.engine.answer(a.id, seen.last);
      }
      expect(seen.toSet(), hasLength(words.length));
    });
  });

  group('words setting', () {
    test('the less common words are the default', () {
      n.alarm(6, 30);
      n.now = at(5, 22, 30);
      expect(words, contains(n.engine.wordNow()));
    });

    test('simple words come from the simple list, and so do the wrong '
        'options', () {
      n.store.saveSettings(
        const Settings(quiz: QuizForm.word, words: {WordList.simple}),
      );
      final a = n.alarm(6, 30);
      n.now = at(5, 22, 30);
      final word = n.engine.wordNow()!;
      expect(simpleWords, contains(word));
      n.now = at(6, 6, 30);
      expect(simpleWords, containsAll(n.ring(a.id).options));
    });

    test('a night keeps its list when the setting changes before the '
        'quiz', () {
      final a = n.alarm(6, 30);
      n.now = at(5, 22, 30);
      n.engine.wordNow();
      n.store.saveSettings(
        const Settings(quiz: QuizForm.word, words: {WordList.simple}),
      );
      n.now = at(6, 6, 30);
      expect(words, containsAll(n.ring(a.id).options));
    });

    test('several selected lists all come up, each word with distractors '
        'from its own list', () {
      n.store.saveSettings(
        const Settings(
          quiz: QuizForm.word,
          words: {WordList.lessCommon, WordList.simple},
        ),
      );
      final a = n.alarm(6, 30, days: {1, 2, 3, 4, 5, 6, 7});
      final lists = <WordList>{};
      for (var i = 0; i < 12; i++) {
        n.now = at(5 + i, 22, 30);
        final word = n.engine.wordNow()!;
        final list = n.engine.tonightsList()!;
        lists.add(list);
        final own = list == WordList.simple ? simpleWords : words;
        expect(own, contains(word));
        n.now = at(6 + i, 6, 30);
        expect(own, containsAll(n.ring(a.id).options));
        n.engine.answer(a.id, word);
      }
      expect(lists, {WordList.lessCommon, WordList.simple});
    });

    test('a selected list without words is skipped', () {
      n.store.saveSettings(
        const Settings(words: {WordList.latin, WordList.simple}),
      );
      n.alarm(6, 30);
      n.now = at(5, 22, 30);
      expect(simpleWords, contains(n.engine.wordNow()));
      expect(n.engine.tonightsList(), WordList.simple);
    });

    test('a night from before the lists were pooled finds the list of its word '
        'list', () {
      final a = n.alarm(6, 30);
      n.now = at(5, 22, 30);
      final word = n.engine.wordNow()!;
      final state = n.store.loadState();
      state.night!.list = null;
      n.store.saveState(state);
      n.now = at(6, 6, 30);
      expect(words, containsAll(n.ring(a.id).options));
      expect(n.ring(a.id).options, contains(word));
    });
  });

  group('alarm', () {
    test('quizzes on the first wake-up alarm when a word was shown', () {
      final a = n.alarm(6, 30);
      n.now = at(5, 22, 30);
      final word = n.engine.wordNow()!;
      n.now = at(6, 6, 30);
      final screen = n.ring(a.id);
      expect(screen.quiz, isTrue);
      expect(screen.options, hasLength(4));
      expect(screen.options, contains(word));
    });

    test('the right word stops it and records a success', () {
      final a = n.alarm(6, 30);
      n.now = at(5, 22, 30);
      final word = n.engine.wordNow()!;
      n.now = at(6, 6, 30);
      n.ring(a.id);
      n.now = at(6, 6, 31);
      final outcome = n.engine.answer(a.id, word)!;
      expect(outcome.correct, isTrue);
      expect(n.last.result, NightResult.success);
      expect(n.last.bedtime, at(5, 22, 30));
      expect(n.last.bedtimeAssumed, isFalse);
      expect(n.last.plannedBedtime, at(5, 22, 30));
      expect(n.last.end, at(6, 6, 31));
    });

    test('a wrong word drops that word; the alarm keeps ringing without a '
        'snooze', () {
      final a = n.alarm(6, 30);
      n.now = at(5, 22, 30);
      final word = n.engine.wordNow()!;
      n.now = at(6, 6, 30);
      final first = n.ring(a.id);
      final wrong = n.wrong(first, word);
      final outcome = n.engine.answer(a.id, wrong)!;
      expect(outcome.correct, isFalse);
      expect(n.store.loadRecords(), isEmpty);
      expect(n.store.loadState().alarmSnoozes, isEmpty);
      expect(
        n.engine.plan().rings.where((r) => r.alarmId == a.id).first.at,
        at(7, 6, 30),
      );

      final second = n.engine.screenFor(a.id);
      expect(second.options, hasLength(3));
      expect(second.options, isNot(contains(wrong)));
      expect(second.options.toSet(), first.options.toSet()..remove(wrong));
    });

    test('the right word after a wrong one ends the night as a failure '
        'graded by the wrong picks', () {
      final a = n.alarm(6, 30);
      n.now = at(5, 22, 30);
      final word = n.engine.wordNow()!;
      n.now = at(6, 6, 30);
      n.engine.answer(a.id, n.wrong(n.ring(a.id), word));
      n.now = at(6, 6, 39);
      n.engine.answer(a.id, n.wrong(n.ring(a.id), word));
      n.now = at(6, 6, 48);
      final outcome = n.engine.answer(a.id, word)!;
      expect(outcome.correct, isTrue);
      expect(outcome.failed, isTrue);
      expect(outcome.wrongPicks, 2);
      expect(outcome.stats!.streak, 1);
      expect(n.last.result, NightResult.failure);
      expect(n.last.wrongPicks, 2);
      expect(n.last.end, at(6, 6, 48));
      expect(n.engine.plan().nextNag, at(6, 22, 30));
    });

    test('after three wrong picks only the right word is left', () {
      final a = n.alarm(6, 30);
      n.now = at(5, 22, 30);
      final word = n.engine.wordNow()!;
      n.now = at(6, 6, 30);
      for (var i = 0; i < 3; i++) {
        n.engine.answer(a.id, n.wrong(n.ring(a.id), word));
      }
      expect(n.ring(a.id).options, [word]);
    });

    test('the options stay the same all night', () {
      final a = n.alarm(6, 30);
      n.now = at(5, 22, 30);
      n.engine.wordNow();
      n.now = at(6, 6, 30);
      final first = n.ring(a.id).options;
      n.engine.snoozeAlarm(a.id);
      n.now = at(6, 6, 39);
      expect(n.ring(a.id).options, first);
    });

    test('a timeout after a wrong pick ends the night as a failure', () {
      final a = n.alarm(6, 30);
      n.now = at(5, 22, 30);
      final word = n.engine.wordNow()!;
      n.now = at(6, 6, 30);
      n.engine.answer(a.id, n.wrong(n.ring(a.id), word));
      n.now = at(6, 6, 39);
      n.ring(a.id);
      n.now = at(6, 6, 49);
      n.engine.timeout(a.id);
      expect(n.last.result, NightResult.failure);
      expect(n.last.wrongPicks, 1);
      expect(n.last.end, at(6, 6, 49));
    });

    test('without a word the alarm gets a plain dismiss and the night '
        'counts as no word with the last nag as bedtime', () {
      final a = n.alarm(6, 30);
      n.now = at(5, 22, 30);
      n.engine.nagShown();
      n.engine.snoozeNag(const Duration(minutes: 10));
      n.now = at(5, 22, 40);
      n.engine.nagShown();
      n.now = at(6, 6, 30);
      final screen = n.ring(a.id);
      expect(screen.quiz, isFalse);
      n.engine.dismiss(a.id);
      expect(n.last.result, NightResult.noWord);
      expect(n.last.bedtime, at(5, 22, 40));
      expect(n.last.bedtimeAssumed, isTrue);
    });

    test('snoozing keeps the quiz for the next ring', () {
      final a = n.alarm(6, 30);
      n.now = at(5, 22, 30);
      final word = n.engine.wordNow()!;
      n.now = at(6, 6, 30);
      n.ring(a.id);
      n.engine.snoozeAlarm(a.id);
      expect(n.engine.plan().rings.first.at, at(6, 6, 39));
      n.now = at(6, 6, 39);
      final screen = n.ring(a.id);
      expect(screen.quiz, isTrue);
      n.engine.answer(a.id, word);
      expect(n.last.end, at(6, 6, 39));
      expect(n.engine.plan().rings.first.at, at(7, 6, 30));
    });

    test('the alarm snooze follows its setting', () {
      final a = n.alarm(6, 30);
      n.store.saveSettings(
        const Settings(alarmSnooze: Duration(minutes: 4), quiz: QuizForm.word),
      );
      n.now = at(6, 6, 30);
      n.ring(a.id);
      n.engine.snoozeAlarm(a.id);
      expect(n.engine.plan().rings.first.at, at(6, 6, 34));
    });

    test('with two alarms the quiz is on the first, the later one is a '
        'plain dismiss', () {
      final first = n.alarm(6, 30);
      final backup = n.alarm(6, 45);
      n.now = at(5, 22, 30);
      final word = n.engine.wordNow()!;
      n.now = at(6, 6, 30);
      n.ring(first.id);
      n.engine.answer(first.id, word);
      n.now = at(6, 6, 45);
      expect(n.ring(backup.id).quiz, isFalse);
      n.engine.dismiss(backup.id);
      expect(n.store.loadRecords(), hasLength(1));
    });

    test('an alarm without the wake-up switch never quizzes nor ends the '
        'night', () {
      final reminder = n.alarm(6, 0, wakeUp: false);
      final wake = n.alarm(6, 30);
      n.now = at(5, 22, 30);
      final word = n.engine.wordNow()!;
      n.now = at(6, 6);
      expect(n.ring(reminder.id).quiz, isFalse);
      n.engine.dismiss(reminder.id);
      n.now = at(6, 6, 10);
      n.engine.timeout(reminder.id);
      expect(n.store.loadRecords(), isEmpty);
      n.now = at(6, 6, 30);
      expect(n.ring(wake.id).quiz, isTrue);
      n.engine.answer(wake.id, word);
      expect(n.last.result, NightResult.success);
    });

    test('a one-time alarm switches itself off after ringing', () {
      final a = n.alarm(7, 0, date: at(6, 0));
      n.now = at(6, 7);
      n.ring(a.id);
      expect(n.store.loadAlarms().single.enabled, isFalse);
      expect(n.engine.plan().rings, isEmpty);
    });
  });

  group('timeout', () {
    test('of the only wake-up alarm makes the night missed', () {
      final a = n.alarm(6, 30);
      n.now = at(5, 22, 30);
      n.engine.wordNow();
      n.now = at(6, 6, 30);
      n.ring(a.id);
      n.now = at(6, 6, 40);
      n.engine.timeout(a.id);
      expect(n.last.result, NightResult.missed);
      expect(n.last.end, at(6, 6, 40));
    });

    test('hands the quiz on to a later wake-up alarm of the morning', () {
      final first = n.alarm(6, 30);
      final backup = n.alarm(6, 45);
      n.now = at(5, 22, 30);
      final word = n.engine.wordNow()!;
      n.now = at(6, 6, 30);
      n.ring(first.id);
      n.now = at(6, 6, 40);
      n.engine.timeout(first.id);
      expect(n.store.loadRecords(), isEmpty);
      n.now = at(6, 6, 45);
      expect(n.ring(backup.id).quiz, isTrue);
      n.now = at(6, 6, 46);
      n.engine.answer(backup.id, word);
      expect(n.last.result, NightResult.success);
      expect(n.last.end, at(6, 6, 46));
    });

    test('of every wake-up alarm ends the night at the last timeout', () {
      final first = n.alarm(6, 30);
      final backup = n.alarm(6, 45);
      n.now = at(5, 22, 30);
      n.engine.wordNow();
      n.now = at(6, 6, 30);
      n.ring(first.id);
      n.now = at(6, 6, 40);
      n.engine.timeout(first.id);
      n.now = at(6, 6, 45);
      n.ring(backup.id);
      n.now = at(6, 6, 55);
      n.engine.timeout(backup.id);
      expect(n.last.result, NightResult.missed);
      expect(n.last.end, at(6, 6, 55));
    });
  });

  group('word expiry', () {
    test('the word waits for a moved alarm', () {
      final a = n.alarm(6, 30);
      n.now = at(5, 22, 30);
      final word = n.engine.wordNow()!;
      n.store.saveAlarm(a.copyWith(time: const ClockTime(8, 0)));
      n.now = at(6, 8);
      expect(n.ring(a.id).quiz, isTrue);
      n.engine.answer(a.id, word);
      expect(n.last.result, NightResult.success);
    });

    test('the word expires when no wake-up alarm rings within a day', () {
      final a = n.alarm(6, 30);
      n.now = at(5, 22, 30);
      n.engine.wordNow();
      n.store.saveAlarm(a.copyWith(enabled: false));
      n.now = at(6, 22, 31);
      n.store.saveAlarm(a.copyWith(enabled: true));
      expect(n.engine.plan().nextNag, at(6, 22, 30));
      n.now = at(7, 6, 30);
      expect(n.ring(a.id).quiz, isFalse);
      n.engine.dismiss(a.id);
      expect(n.store.loadRecords(), isEmpty);
    });
  });

  group('vacation', () {
    test('a one-time alarm on vacation rings with a plain dismiss', () {
      n.alarm(6, 30);
      final once = n.alarm(9, 0, date: at(7, 0));
      n.store.saveVacation(Vacation(id: 0, from: at(6, 0), to: at(9, 0)));
      n.now = at(6, 12);
      final plan = n.engine.plan();
      expect(plan.rings.first.at, at(7, 9));
      expect(plan.nextNag, at(11, 22, 30));
      n.now = at(7, 9);
      expect(n.ring(once.id).quiz, isFalse);
      n.engine.dismiss(once.id);
      expect(n.store.loadRecords(), isEmpty);
    });
  });

  group('hint', () {
    /// One night with a wrong pick, then the right word.
    QuizOutcome failNight(Alarm a, int i) {
      n.now = at(5 + i, 22, 30);
      final word = n.engine.wordNow()!;
      n.now = at(6 + i, 6, 30);
      n.engine.answer(a.id, n.wrong(n.ring(a.id), word));
      n.now = at(6 + i, 6, 39);
      n.ring(a.id);
      return n.engine.answer(a.id, word)!;
    }

    test('comes with the fifth failure in a row', () {
      final a = n.alarm(6, 30, days: {1, 2, 3, 4, 5, 6, 7});
      for (var i = 0; i < 5; i++) {
        final outcome = failNight(a, i);
        expect(outcome.stats!.showHint, i == 4);
      }
      expect(n.engine.pendingHint, isFalse);
    });

    test('waits for the main screen when the fifth failure times out', () {
      final a = n.alarm(6, 30, days: {1, 2, 3, 4, 5, 6, 7});
      for (var i = 0; i < 4; i++) {
        failNight(a, i);
      }
      n.now = at(9, 22, 30);
      final word = n.engine.wordNow()!;
      n.now = at(10, 6, 30);
      n.engine.answer(a.id, n.wrong(n.ring(a.id), word));
      n.now = at(10, 6, 39);
      n.ring(a.id);
      n.now = at(10, 6, 49);
      n.engine.timeout(a.id);
      expect(n.engine.pendingHint, isTrue);
      n.engine.dismissHint();
      expect(n.engine.pendingHint, isFalse);
    });
  });

  group('events Android saw while the app slept', () {
    test('a nag at 22:30 learned at 06:30 records bedtime 22:30, assumed', () {
      final a = n.alarm(6, 30);
      n.now = at(6, 6, 31);
      n.engine.nagShown(at: at(5, 22, 30));
      n.engine.ring(a.id, at: at(6, 6, 30));
      expect(n.engine.screenFor(a.id).quiz, isFalse);
      n.engine.dismiss(a.id);
      expect(n.last.bedtime, at(5, 22, 30));
      expect(n.last.bedtimeAssumed, isTrue);
      expect(n.last.result, NightResult.noWord);
    });

    test('a ring and timeout the app never saw still leave the next '
        "evening's nag scheduled", () {
      final a = n.alarm(6, 30);
      n.now = at(5, 22, 30);
      n.engine.wordNow();
      // Planned the evening before: tonight is done, tomorrow comes next.
      expect(n.engine.plan().nags, [
        at(6, 22, 30),
        at(7, 22, 30),
        at(8, 22, 30),
      ]);
      n.now = at(6, 20);
      n.engine.ring(a.id, at: at(6, 6, 30));
      n.engine.timeout(a.id, at: at(6, 6, 40));
      expect(n.last.result, NightResult.missed);
      expect(n.last.end, at(6, 6, 40));
      expect(n.engine.plan().nextNag, at(6, 22, 30));
    });

    test('old events replay with their own time, not the clock', () {
      final a = n.alarm(6, 30);
      n.now = at(5, 22, 30);
      n.engine.wordNow();
      // The app comes back two days later.
      n.now = at(7, 20);
      n.engine.ring(a.id, at: at(6, 6, 30));
      n.engine.timeout(a.id, at: at(6, 6, 40));
      expect(n.last.result, NightResult.missed);
    });

    test('an expiring word leaves the next nags planned without any event '
        'at expiry time', () {
      final a = n.alarm(6, 30);
      n.now = at(5, 22, 30);
      n.engine.wordNow();
      n.store.saveAlarm(a.copyWith(enabled: false));
      n.store.saveAlarm(
        a.copyWith(enabled: true, weekdays: {DateTime.wednesday}),
      );
      // Planned right after the edit: Tuesday evening's nag for Wednesday.
      expect(n.engine.plan().nextNag, at(6, 22, 30));
    });

    test("the next evening's nag starts a new night when the last one "
        'never ended', () {
      n.alarm(6, 30);
      n.engine.nagShown(at: at(5, 22, 30));
      n.engine.nagShown(at: at(6, 22, 30));
      final night = n.store.loadState().night!;
      expect(night.plannedBedtime, at(6, 22, 30));
      expect(night.lastNag, at(6, 22, 30));
    });

    test('rings are planned three ahead per alarm, snoozes added', () {
      final a = n.alarm(6, 30);
      n.now = at(6, 6, 30);
      n.engine.ring(a.id);
      n.engine.snoozeAlarm(a.id);
      expect(n.engine.plan().rings.map((r) => r.at), [
        at(6, 6, 39),
        at(7, 6, 30),
        at(8, 6, 30),
        at(9, 6, 30),
      ]);
    });
  });

  group("I'm awake", () {
    test('appears six hours before the first wake-up alarm', () {
      n.alarm(6, 30);
      n.alarm(5, 0, wakeUp: false);
      n.now = at(6, 0, 29);
      expect(n.engine.canSayAwake, isFalse);
      n.now = at(6, 0, 30);
      expect(n.engine.canSayAwake, isTrue);
    });

    group('after a snooze', () {
      /// Word at 22:30; the 06:30 alarm rings and is snoozed at 06:31.
      String snoozed(Alarm a) {
        n.now = at(5, 22, 30);
        final word = n.engine.wordNow()!;
        n.now = at(6, 6, 30);
        n.ring(a.id);
        n.now = at(6, 6, 31);
        n.engine.snoozeAlarm(a.id);
        n.now = at(6, 6, 33);
        return word;
      }

      test('stays offered while the alarm waits to ring again', () {
        final a = n.alarm(6, 30);
        snoozed(a);
        expect(n.engine.canSayAwake, isTrue);
      });

      test('a wrong pick keeps the snooze time', () {
        final a = n.alarm(6, 30);
        final word = snoozed(a);
        final wrong = n.wrong(n.engine.awakeScreen(), word);
        expect(n.engine.awakeAnswer(wrong)!.correct, isFalse);
        expect(n.store.loadState().alarmSnoozes[a.id], at(6, 6, 40));
      });

      test("the right word cancels the snooze and ends the night now, "
          "tomorrow's alarm untouched", () {
        final a = n.alarm(6, 30);
        final word = snoozed(a);
        final outcome = n.engine.awakeAnswer(word)!;
        expect(outcome.correct, isTrue);
        expect(n.last.result, NightResult.success);
        expect(n.last.end, at(6, 6, 33));
        expect(n.store.loadState().alarmSnoozes, isEmpty);
        final rings = n.engine.plan().rings.where((r) => r.alarmId == a.id);
        expect(rings.first.at, at(7, 6, 30));
        expect(n.engine.canSayUp, isFalse);
      });

      test("without a word the plain turn-off drops the snooze and keeps "
          "tomorrow's alarm", () {
        final a = n.alarm(6, 30);
        n.engine.nagShown(at: at(5, 22, 30));
        n.now = at(6, 6, 30);
        n.ring(a.id);
        n.now = at(6, 6, 31);
        n.engine.snoozeAlarm(a.id);
        expect(n.engine.canSayAwake, isTrue);
        n.engine.awakeDismiss();
        expect(n.last.result, NightResult.noWord);
        final rings = n.engine.plan().rings.where((r) => r.alarmId == a.id);
        expect(rings.first.at, at(7, 6, 30));
      });
    });

    test('stays hidden while the word waits to be fetched', () {
      n.alarm(6, 30);
      n.now = at(5, 22);
      n.engine.inBed();
      n.now = at(6, 1);
      expect(n.engine.canFetchWord, isTrue);
      expect(n.engine.canSayAwake, isFalse);
      n.engine.wordNow();
      expect(n.engine.canSayAwake, isTrue);
    });

    /// Word at 22:30, the right word on "I'm awake" at 05:10.
    String awakeEarly() {
      n.now = at(5, 22, 30);
      final word = n.engine.wordNow()!;
      n.now = at(6, 5, 10);
      expect(n.engine.awakeScreen().options, contains(word));
      final outcome = n.engine.awakeAnswer(word)!;
      expect(outcome.correct, isTrue);
      return word;
    }

    test('the right word marks awake; the night waits for up, and the '
        'alarm still rings with a plain dismiss', () {
      final a = n.alarm(6, 30);
      awakeEarly();
      expect(n.store.loadRecords(), isEmpty);
      expect(n.engine.canSayAwake, isFalse);
      expect(n.engine.canSayUp, isTrue);
      expect(n.engine.plan().rings.first.at, at(6, 6, 30));
      n.now = at(6, 6, 30);
      expect(n.ring(a.id).quiz, isFalse);
      n.now = at(6, 6, 32);
      n.engine.dismiss(a.id);
      expect(n.last.result, NightResult.success);
      expect(n.last.awake, at(6, 5, 10));
      expect(n.last.end, at(6, 6, 32));
      expect(n.last.asleepFor, const Duration(hours: 6, minutes: 40));
      expect(n.engine.canSayUp, isFalse);
    });

    test('the outcome counts tonight in the statistics already', () {
      n.alarm(6, 30);
      n.now = at(5, 22, 30);
      final word = n.engine.wordNow()!;
      n.now = at(6, 5, 10);
      final wrong = n.wrong(n.engine.awakeScreen(), word);
      n.engine.awakeAnswer(wrong);
      final outcome = n.engine.awakeAnswer(word)!;
      expect(outcome.failed, isTrue);
      expect(outcome.stats!.failures, 1);
      expect(outcome.stats!.streak, 1);
      expect(outcome.stats!.monthNights, hasLength(1));
    });

    test('an unanswered alarm after it ends the night at the first ring, '
        'with the quiz result', () {
      final a = n.alarm(6, 30);
      awakeEarly();
      n.engine.ring(a.id, at: at(6, 6, 30));
      n.engine.snoozeAlarm(a.id, at: at(6, 6, 31));
      n.engine.ring(a.id, at: at(6, 6, 40));
      n.engine.timeout(a.id, at: at(6, 6, 50));
      expect(n.last.result, NightResult.success);
      expect(n.last.end, at(6, 6, 30));
      expect(n.engine.pendingHint, isFalse);
    });

    test("\"I'm up\" ends the night and cancels the morning's wake-up "
        'alarms, reminders still ring', () {
      final first = n.alarm(6, 30);
      final backup = n.alarm(6, 45);
      final reminder = n.alarm(7, 0, wakeUp: false);
      awakeEarly();
      n.now = at(6, 6);
      n.engine.up();
      expect(n.last.result, NightResult.success);
      expect(n.last.end, at(6, 6));
      final rings = n.engine.plan().rings;
      final today = rings.where((r) => dateOf(r.at) == at(6, 0));
      expect(today.map((r) => r.alarmId), [reminder.id]);
      expect(rings.where((r) => r.alarmId == first.id).first.at, at(7, 6, 30));
      expect(rings.where((r) => r.alarmId == backup.id).first.at, at(7, 6, 45));
      expect(n.engine.canSayUp, isFalse);
      expect(n.engine.canSayAwake, isFalse);
    });

    test("\"I'm up\" after a snoozed ring drops the snooze and keeps "
        "tomorrow's alarm", () {
      final a = n.alarm(6, 30);
      awakeEarly();
      n.now = at(6, 6, 30);
      n.ring(a.id);
      n.now = at(6, 6, 31);
      n.engine.snoozeAlarm(a.id);
      n.now = at(6, 6, 35);
      n.engine.up();
      expect(n.last.end, at(6, 6, 35));
      final rings = n.engine.plan().rings.where((r) => r.alarmId == a.id);
      expect(rings.first.at, at(7, 6, 30));
    });

    test("\"I'm up\" does nothing before the quiz", () {
      n.alarm(6, 30);
      n.now = at(5, 22, 30);
      n.engine.wordNow();
      n.now = at(6, 5, 10);
      expect(n.engine.canSayUp, isFalse);
      n.engine.up();
      expect(n.store.loadRecords(), isEmpty);
    });

    test('the silent notice skips the morning while the word waits, and '
        'comes back once it is fetched', () {
      n.alarm(6, 30);
      n.now = at(5, 22);
      n.engine.inBed();
      expect(n.engine.plan().awake.first, at(7, 6, 30));
      n.engine.wordNow();
      expect(n.engine.plan().awake.first, at(6, 6, 30));
    });

    test('the silent notice skips the morning whose quiz was taken', () {
      n.alarm(6, 30);
      awakeEarly();
      expect(n.engine.plan().awake.first, at(7, 6, 30));
    });

    test("once up: tonight's nag is next, \"I'm in bed\" waits for tonight "
        'and a nag arriving now opens no night', () {
      n.alarm(6, 30);
      awakeEarly();
      n.now = at(6, 6, 5);
      n.engine.up();
      expect(n.engine.plan().nextNag, at(6, 22, 30));
      expect(n.engine.canSayInBed, isFalse);
      n.engine.nagShown();
      expect(n.store.loadState().night, isNull);
      expect(n.engine.wordNow(), isNull);
      n.now = at(6, 16, 30);
      expect(n.engine.canSayInBed, isTrue);
    });

    test('a wrong word drops it and the quiz goes on without a snooze', () {
      final a = n.alarm(6, 30);
      n.now = at(5, 22, 30);
      final word = n.engine.wordNow()!;
      n.now = at(6, 5, 50);
      final first = n.engine.awakeScreen();
      final wrong = n.wrong(first, word);
      final outcome = n.engine.awakeAnswer(wrong)!;
      expect(outcome.correct, isFalse);
      expect(n.engine.awakeScreen().options, isNot(contains(wrong)));
      expect(n.engine.awakeAnswer(word)!.wrongPicks, 1);
      n.now = at(6, 6, 30);
      n.ring(a.id);
      n.engine.dismiss(a.id);
      expect(n.last.result, NightResult.failure);
    });

    test('back out after a wrong pick: the alarm rings with the word still '
        'removed', () {
      final a = n.alarm(6, 30);
      n.now = at(5, 22, 30);
      final word = n.engine.wordNow()!;
      n.now = at(6, 5, 50);
      final wrong = n.wrong(n.engine.awakeScreen(), word);
      n.engine.awakeAnswer(wrong);
      expect(n.engine.plan().rings.first.at, at(6, 6, 30));
      n.now = at(6, 6, 30);
      expect(n.ring(a.id).options, isNot(contains(wrong)));
    });

    test('without a word it is a plain turn-off that ends the night', () {
      final a = n.alarm(6, 30);
      n.now = at(5, 22, 30);
      n.engine.nagShown();
      n.now = at(6, 5, 50);
      expect(n.engine.awakeScreen().quiz, isFalse);
      n.engine.awakeDismiss();
      expect(n.last.result, NightResult.noWord);
      expect(
        n.engine.plan().rings.where((r) => r.alarmId == a.id).first.at,
        at(7, 6, 30),
      );
    });

    test('a morning without a night only loses its alarm; a one-time alarm '
        'ends up switched off', () {
      final once = n.alarm(9, 0, date: at(7, 0));
      n.store.saveVacation(Vacation(id: 0, from: at(7, 0), to: at(7, 0)));
      n.now = at(7, 8, 15);
      expect(n.engine.canSayAwake, isTrue);
      n.engine.awakeDismiss();
      expect(n.store.loadRecords(), isEmpty);
      expect(n.store.loadAlarms().single.enabled, isFalse);
      expect(n.engine.plan().rings.where((r) => r.alarmId == once.id), isEmpty);
    });

    test('the plan lists the coming mornings for the silent notice', () {
      n.alarm(6, 30);
      n.now = at(9, 12);
      expect(n.engine.plan().awake, [
        at(12, 6, 30),
        at(13, 6, 30),
        at(14, 6, 30),
      ]);
    });
  });

  group('letter quiz', () {
    setUp(() => n = Night(quiz: QuizForm.letters));

    /// Bedtime at 22:30, the 06:30 alarm rings; returns the word.
    String ringing(Alarm a) {
      n.now = at(5, 22, 30);
      final word = n.engine.wordNow()!;
      n.now = at(6, 6, 30);
      n.engine.ring(a.id);
      return word;
    }

    test('is the default: three rounds, each one letter more, then the '
        'word ends the night as a success', () {
      final a = n.alarm(6, 30);
      final word = ringing(a);
      for (var k = 1; k <= 3; k++) {
        final screen = n.engine.screenFor(a.id);
        expect(screen.letters, isTrue);
        expect(screen.options, hasLength(4));
        expect(screen.options, contains(word.substring(0, k)));
        final outcome = n.engine.answer(a.id, word.substring(0, k))!;
        expect(outcome.correct, isTrue);
        expect(outcome.next, k < 3);
      }
      expect(n.last.result, NightResult.success);
      expect(n.last.wrongPicks, 0);
    });

    test('the last round hands back the word', () {
      final a = n.alarm(6, 30);
      final word = ringing(a);
      n.engine.answer(a.id, word.substring(0, 1));
      n.engine.answer(a.id, word.substring(0, 2));
      expect(n.engine.answer(a.id, word.substring(0, 3))!.word, word);
    });

    test('a wrong pick goes on in the same round without it, and the night '
        'is a failure', () {
      final a = n.alarm(6, 30);
      final word = ringing(a);
      n.engine.answer(a.id, word.substring(0, 1));
      final second = n.engine.screenFor(a.id);
      final wrong = second.options.firstWhere((o) => o != word.substring(0, 2));
      final outcome = n.engine.answer(a.id, wrong)!;
      expect(outcome.correct, isFalse);
      expect(n.store.loadState().alarmSnoozes, isEmpty);
      final again = n.engine.screenFor(a.id);
      expect(again.options, hasLength(3));
      expect(again.options, isNot(contains(wrong)));
      expect(again.options, contains(word.substring(0, 2)));
      n.engine.answer(a.id, word.substring(0, 2));
      final last = n.engine.answer(a.id, word.substring(0, 3))!;
      expect(last.wrongPicks, 1);
      expect(n.last.result, NightResult.failure);
    });

    test('the form stays once the quiz showed, even when the setting '
        'changes', () {
      final a = n.alarm(6, 30);
      ringing(a);
      n.engine.screenFor(a.id);
      n.store.saveSettings(const Settings(quiz: QuizForm.word));
      expect(n.engine.screenFor(a.id).letters, isTrue);
    });

    test('the setting changed before the quiz showed gives the word '
        'quiz', () {
      final a = n.alarm(6, 30);
      final word = ringing(a);
      n.store.saveSettings(const Settings(quiz: QuizForm.word));
      final screen = n.engine.screenFor(a.id);
      expect(screen.letters, isFalse);
      expect(screen.options, contains(word));
    });

    test("on \"I'm awake\" awake is marked once the last round is right", () {
      final a = n.alarm(6, 30);
      n.now = at(5, 22, 30);
      final word = n.engine.wordNow()!;
      n.now = at(6, 6, 5);
      expect(n.engine.awakeAnswer(word.substring(0, 1))!.next, isTrue);
      expect(n.engine.awakeAnswer(word.substring(0, 2))!.next, isTrue);
      expect(n.engine.canSayUp, isFalse);
      final outcome = n.engine.awakeAnswer(word.substring(0, 3))!;
      expect(outcome.next, isFalse);
      expect(outcome.word, word);
      expect(n.engine.canSayUp, isTrue);
      n.now = at(6, 6, 30);
      expect(n.ring(a.id).quiz, isFalse);
    });
  });

  group('broken teeth quiz', () {
    setUp(() => n = Night(quiz: QuizForm.brokenTeeth));

    /// Bedtime at 22:30, the 06:30 alarm rings; returns the word.
    String ringing(Alarm a) {
      n.now = at(5, 22, 30);
      final word = n.engine.wordNow()!;
      n.now = at(6, 6, 30);
      n.engine.ring(a.id);
      return word;
    }

    test('shows four words of the same length with half the letters, '
        'rounded up, at the same positions', () {
      final a = n.alarm(6, 30);
      final word = ringing(a);
      final screen = n.engine.screenFor(a.id);
      expect(screen.letters, isFalse);
      expect(screen.hidesWord, isTrue);
      expect(screen.options, hasLength(4));
      expect(screen.options, contains(word));
      expect(screen.options.map((o) => o.length).toSet(), {word.length});
      expect(screen.shown, hasLength((word.length + 1) ~/ 2));
      for (final o in screen.options.where((o) => o != word)) {
        expect(screen.shown!.any((i) => o[i] != word[i]), isTrue);
      }
    });

    test('a wrong pick snoozes; the next ring keeps the gaps and leaves the '
        'wrong word out', () {
      final a = n.alarm(6, 30);
      final word = ringing(a);
      final first = n.engine.screenFor(a.id);
      final wrong = n.wrong(first, word);
      expect(n.engine.answer(a.id, wrong)!.correct, isFalse);
      n.now = at(6, 6, 39);
      final again = n.ring(a.id);
      expect(again.shown, first.shown);
      expect(again.options, hasLength(3));
      expect(again.options, isNot(contains(wrong)));
      final outcome = n.engine.answer(a.id, word)!;
      expect(outcome.word, word);
      expect(n.last.result, NightResult.failure);
    });

    test('the right word ends the night as a success', () {
      final a = n.alarm(6, 30);
      final word = ringing(a);
      n.engine.screenFor(a.id);
      expect(n.engine.answer(a.id, word)!.correct, isTrue);
      expect(n.last.result, NightResult.success);
    });

    test('the gaps survive a restart of the app', () {
      final a = n.alarm(6, 30);
      ringing(a);
      final before = n.engine.screenFor(a.id);
      final restarted = Engine(
        store: n.store,
        lists: {WordList.lessCommon: words},
        clock: () => at(6, 6, 31),
      );
      final after = restarted.screenFor(a.id);
      expect(after.shown, before.shown);
      expect(after.options, before.options);
    });
  });

  group('typing quiz', () {
    setUp(() => n = Night(quiz: QuizForm.typing));

    /// Bedtime at 22:30, the 06:30 alarm rings; returns the word.
    String ringing(Alarm a) {
      n.now = at(5, 22, 30);
      final word = n.engine.wordNow()!;
      n.now = at(6, 6, 30);
      n.engine.ring(a.id);
      return word;
    }

    test('shows a field to type into, no options', () {
      final a = n.alarm(6, 30);
      ringing(a);
      final screen = n.engine.screenFor(a.id);
      expect(screen.quiz, isTrue);
      expect(screen.typing, isTrue);
      expect(screen.options, isEmpty);
      expect(screen.hidesWord, isTrue);
    });

    test('the word typed right ends the night as a success', () {
      final a = n.alarm(6, 30);
      final word = ringing(a);
      final outcome = n.engine.answer(a.id, ' ${word.toUpperCase()} ')!;
      expect(outcome.correct, isTrue);
      expect(outcome.over, isTrue);
      expect(outcome.typedOff, 0);
      expect(outcome.typed, word.toUpperCase());
      expect(n.last.result, NightResult.success);
      expect(n.last.typedOff, 0);
    });

    test('two typos still pass', () {
      final a = n.alarm(6, 30);
      final word = ringing(a);
      // One letter dropped, one changed.
      final typed = '${word.substring(1, word.length - 1)}z';
      final outcome = n.engine.answer(a.id, typed)!;
      expect(outcome.typedOff, 2);
      expect(outcome.correct, isTrue);
      expect(n.last.result, NightResult.success);
    });

    test('three typos fail with no second try, and the night ends', () {
      final a = n.alarm(6, 30);
      final word = ringing(a);
      final outcome = n.engine.answer(a.id, '${word}xyz')!;
      expect(outcome.correct, isFalse);
      expect(outcome.over, isTrue);
      expect(outcome.word, word);
      expect(n.last.result, NightResult.failure);
      expect(n.last.typedOff, 3);
      expect(n.store.loadState().night, isNull);
    });

    test('on "I\'m awake" it marks awake and the night waits for up', () {
      final a = n.alarm(6, 30);
      n.now = at(5, 22, 30);
      final word = n.engine.wordNow()!;
      n.now = at(6, 5, 10);
      expect(n.engine.awakeScreen().typing, isTrue);
      final outcome = n.engine.awakeAnswer('${word}xyzw')!;
      expect(outcome.correct, isFalse);
      expect(outcome.stats!.failures, 1);
      expect(n.store.loadRecords(), isEmpty);
      expect(n.engine.canSayUp, isTrue);
      n.now = at(6, 6, 30);
      expect(n.ring(a.id).quiz, isFalse);
      n.engine.dismiss(a.id);
      expect(n.last.result, NightResult.failure);
      expect(n.last.typedOff, 4);
      expect(n.last.awake, at(6, 5, 10));
    });

    test('on "I\'m awake" after a snooze it ends the night at once', () {
      final a = n.alarm(6, 30);
      final word = ringing(a);
      n.now = at(6, 6, 31);
      n.engine.snoozeAlarm(a.id);
      n.now = at(6, 6, 33);
      final outcome = n.engine.awakeAnswer(word)!;
      expect(outcome.correct, isTrue);
      expect(n.last.end, at(6, 6, 33));
      expect(n.store.loadState().alarmSnoozes, isEmpty);
    });
  });

  test('typos count wrong, missing and extra letters, not case or spaces '
      'around', () {
    expect(typos('lantern', 'lantern'), 0);
    expect(typos(' Lantern ', 'lantern'), 0);
    expect(typos('lantren', 'lantern'), 2);
    expect(typos('lantrn', 'lantern'), 1);
    expect(typos('lanterns', 'lantern'), 1);
    expect(typos('', 'lantern'), 7);
  });

  test('the engine keeps nothing in memory between events', () {
    final a = n.alarm(6, 30);
    n.now = at(5, 22, 30);
    final word = n.engine.wordNow()!;
    final restarted = Engine(
      store: n.store,
      lists: {WordList.lessCommon: words},
      clock: () => at(6, 6, 30),
    );
    restarted.ring(a.id);
    expect(restarted.screenFor(a.id).options, contains(word));
  });
}
