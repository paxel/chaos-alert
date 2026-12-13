/// A time on the clock, without a date.
class ClockTime {
  const ClockTime(this.hour, this.minute)
    : assert(hour >= 0 && hour < 24),
      assert(minute >= 0 && minute < 60);

  final int hour;
  final int minute;

  /// This time on [day] (the date part of [day] only).
  DateTime on(DateTime day) =>
      DateTime(day.year, day.month, day.day, hour, minute);

  int get minutesOfDay => hour * 60 + minute;

  @override
  bool operator ==(Object other) =>
      other is ClockTime && other.hour == hour && other.minute == minute;

  @override
  int get hashCode => Object.hash(hour, minute);

  @override
  String toString() =>
      '${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}';
}

/// The date part of [t], at midnight local time.
DateTime dateOf(DateTime t) => DateTime(t.year, t.month, t.day);

/// An alarm: repeating on a set of weekdays, or once on [date].
class Alarm {
  const Alarm({
    required this.id,
    required this.time,
    this.weekdays = const {},
    this.date,
    this.enabled = true,
    this.wakeUp = true,
  });

  final int id;
  final ClockTime time;

  /// [DateTime.monday] … [DateTime.sunday]; empty for a one-time alarm.
  final Set<int> weekdays;

  /// The day of a one-time alarm; null for a repeating one.
  final DateTime? date;
  final bool enabled;

  /// Only wake-up alarms set the bedtime, carry the quiz and end the night.
  final bool wakeUp;

  bool get oneTime => date != null;

  Alarm copyWith({
    int? id,
    ClockTime? time,
    Set<int>? weekdays,
    DateTime? date,
    bool clearDate = false,
    bool? enabled,
    bool? wakeUp,
  }) => Alarm(
    id: id ?? this.id,
    time: time ?? this.time,
    weekdays: weekdays ?? this.weekdays,
    date: clearDate ? null : (date ?? this.date),
    enabled: enabled ?? this.enabled,
    wakeUp: wakeUp ?? this.wakeUp,
  );
}

/// A vacation over the mornings [from] to [to], both included.
class Vacation {
  Vacation({required this.id, required DateTime from, required DateTime to})
    : from = dateOf(from),
      to = dateOf(to);

  final int id;
  final DateTime from;
  final DateTime to;

  /// Whether the morning of [day] lies in this vacation.
  bool covers(DateTime day) {
    final d = dateOf(day);
    return !d.isBefore(from) && !d.isAfter(to);
  }
}

/// How the quiz asks for the night's word.
enum QuizForm {
  /// The whole word among four.
  word,

  /// The word's first letters, round by round.
  letters,

  /// Four words of the same length with the same letters missing.
  brokenTeeth,

  /// The word typed in, one try; up to [typosAllowed] typos pass.
  typing,
}

/// How many typos the typing quiz lets pass.
const typosAllowed = 2;

/// The language of a word list.
enum WordLanguage { english, german, latin, french }

/// A list the night's word can come from; the "Words" setting selects any
/// number of them.
enum WordList {
  /// Rarer English words, the list from before the choice existed.
  lessCommon(WordLanguage.english),

  /// Common English words, but not basic ones.
  simple(WordLanguage.english),

  /// Common German words, but not basic ones.
  germanSimple(WordLanguage.german),

  /// Rarer German words.
  germanHard(WordLanguage.german),

  /// Common Latin words.
  latin(WordLanguage.latin),

  /// Common French words, but not basic ones.
  french(WordLanguage.french);

  const WordList(this.language);

  final WordLanguage language;
}

/// A folder picked as a sound source, with its subfolders.
class SoundFolder {
  const SoundFolder({required this.uri, required this.name, this.on = true});

  /// The folder's tree uri, which the phone gave access to.
  final String uri;
  final String name;
  final bool on;

  SoundFolder copyWith({String? uri, String? name, bool? on}) => SoundFolder(
    uri: uri ?? this.uri,
    name: name ?? this.name,
    on: on ?? this.on,
  );
}

/// Everything the user can set that is not an alarm or a vacation.
class Settings {
  const Settings({
    this.sleepLength = const Duration(hours: 8),
    this.nagSnooze = const Duration(minutes: 10),
    this.alarmSnooze = const Duration(minutes: 9),
    this.alarmTimeout = const Duration(minutes: 10),
    this.lowVolume = 0.2,
    this.mediumVolume = 0.5,
    this.chime = true,
    this.quiz = QuizForm.letters,
    this.words = const {WordList.lessCommon},
    this.alarmSounds = true,
    this.notificationSounds = true,
    this.songs = true,
    this.generated = true,
    this.folders = const [],
  });

  final Duration sleepLength;
  final Duration nagSnooze;
  final Duration alarmSnooze;
  final Duration alarmTimeout;

  /// Share of the alarm stream's maximum, 0 to 1.
  final double lowVolume;
  final double mediumVolume;

  /// Whether the bedtime nag plays its short chime.
  final bool chime;

  /// How the quiz asks for the night's word.
  final QuizForm quiz;

  /// The lists the night's word comes from; never empty.
  final Set<WordList> words;

  // Which sound sources a ring draws from.
  final bool alarmSounds;
  final bool notificationSounds;
  final bool songs;
  final bool generated;
  final List<SoundFolder> folders;

  /// Whether every sound source is switched off, so only the phone's
  /// default alarm sound rings.
  bool get allSoundsOff =>
      !alarmSounds &&
      !notificationSounds &&
      !songs &&
      !generated &&
      folders.every((f) => !f.on);

  Settings copyWith({
    Duration? sleepLength,
    Duration? nagSnooze,
    Duration? alarmSnooze,
    Duration? alarmTimeout,
    double? lowVolume,
    double? mediumVolume,
    bool? chime,
    QuizForm? quiz,
    Set<WordList>? words,
    bool? alarmSounds,
    bool? notificationSounds,
    bool? songs,
    bool? generated,
    List<SoundFolder>? folders,
  }) => Settings(
    sleepLength: sleepLength ?? this.sleepLength,
    nagSnooze: nagSnooze ?? this.nagSnooze,
    alarmSnooze: alarmSnooze ?? this.alarmSnooze,
    alarmTimeout: alarmTimeout ?? this.alarmTimeout,
    lowVolume: lowVolume ?? this.lowVolume,
    mediumVolume: mediumVolume ?? this.mediumVolume,
    chime: chime ?? this.chime,
    quiz: quiz ?? this.quiz,
    words: words ?? this.words,
    alarmSounds: alarmSounds ?? this.alarmSounds,
    notificationSounds: notificationSounds ?? this.notificationSounds,
    songs: songs ?? this.songs,
    generated: generated ?? this.generated,
    folders: folders ?? this.folders,
  );
}
