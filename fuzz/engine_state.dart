/// Fuzz target of the engine state read back from the store (paxel/gates
/// `fuzz.yml`, stack `dart`): `dart run fuzz/engine_state.dart <seconds>`.
///
/// The store keeps the engine's state as JSON and reads it with
/// `EngineState.fromJson`. For the given time this feeds it JSON made from
/// real states (every field set, the old deck keys too), mutated: values
/// replaced by others of any JSON type, keys dropped or added, the text
/// itself changed before it is decoded, and now and then random JSON.
///
/// Garbage may be refused: `FormatException` (a date or a number that does
/// not parse) and `TypeError` (a value of the wrong type, a missing required
/// one) are the decode errors `fromJson` throws by design. An input fails when
///
/// - `fromJson` throws anything else (a `RangeError`, an `ArgumentError`, a
///   `StateError`, ...), or
/// - a state it read does not survive the store: `toJson`, encoded and
///   decoded, must read back without any exception into the same JSON. What
///   the app saved, it must load.
///
/// The first input that fails is written as its JSON text (non-ASCII as
/// `\uXXXX`) to `fuzz/artifacts/engine_state/crash-<sha256>`, and the run
/// exits with 1.
library;

import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:chaos_core/chaos_core.dart';

import 'src/crash.dart';

/// Every key `fromJson` reads, the night's and the decks' too.
const List<String> _keys = [
  'night', 'alarmSnoozes', 'lastRing', 'decks', 'deck', 'simpleDeck', //
  'lineDeck', 'setupDone', 'overlayAsked', 'pendingHint', 'order', //
  'cursor', 'plannedBedtime', 'expectedWake', 'lastNag', 'bedtime', //
  'asleep', 'awake', 'firstRing', 'word', 'list', 'nagSnoozedUntil', //
  'options', 'rounds', 'shown', 'solved', 'typing', 'typedOff', //
  'wrongPicks', 'nagLine', 'lessCommon', 'simple', 'germanSimple', '1',
];

/// Strings that are almost what `fromJson` wants.
const List<String> _strings = [
  '2026-12-13T22:30:00.000', '2026-12-13T22:30:00Z', '+275760-09-13', //
  '-271821-04-20', '2026-02-30', '9999-12-31T23:59:59.999999', '', //
  '12', '-1', '0x10', 'lessCommon', 'simple', 'germanHard', 'apple', //
  '2026-12-13T22:30:00+14:00', '1970-01-01T00:00:00.000001-12:00',
];

List<Map<String, Object?>> _seeds() {
  final t = DateTime(2026, 12, 13, 22, 30);
  final full = EngineState(
    night: OpenNight(
      plannedBedtime: t,
      expectedWake: t.add(const Duration(hours: 8)),
      lastNag: t.subtract(const Duration(minutes: 5)),
      bedtime: t.add(const Duration(minutes: 3)),
      asleep: t.add(const Duration(minutes: 20)),
      awake: t.add(const Duration(hours: 7)),
      firstRing: t.add(const Duration(hours: 8)),
      word: 'apple',
      list: WordList.values.first,
      nagSnoozedUntil: t.add(const Duration(minutes: 10)),
      options: ['apple', 'apply', 'ample', 'maple'],
      rounds: [
        ['a', 'b', 'c', 'd'],
      ],
      shown: [3, 1, 2],
      solved: 2,
      typing: true,
      typedOff: 1,
      wrongPicks: ['apply'],
      nagLine: 'Bed.',
    ),
    alarmSnoozes: {1: t, 2: t.toUtc()},
    lastRing: {7: t},
    decks: {
      for (final list in WordList.values)
        list: WordDeck(order: [2, 0, 1], cursor: 1),
    },
    lineDeck: WordDeck(order: [0], cursor: 0),
    setupDone: true,
    overlayAsked: true,
    pendingHint: true,
  );
  Map<String, Object?> json(EngineState s) =>
      jsonDecode(jsonEncode(s.toJson())) as Map<String, Object?>;
  final legacy = json(full)
    ..remove('decks')
    ..['deck'] = {
      'order': [1, 0],
      'cursor': 2,
    }
    ..['simpleDeck'] = {'order': <int>[], 'cursor': 0};
  return [json(full), json(EngineState()), legacy, <String, Object?>{}];
}

Object? _value(Random random, int depth) {
  switch (random.nextInt(depth > 2 ? 7 : 9)) {
    case 0:
      return null;
    case 1:
      return random.nextBool();
    case 2:
      return random.nextInt(1 << 32) - (1 << 31);
    case 3:
      return (random.nextDouble() - 0.5) * pow(10, random.nextInt(30));
    case 4:
    case 5:
      return _strings[random.nextInt(_strings.length)];
    case 6:
      return String.fromCharCodes(
        List.generate(random.nextInt(12), (_) => random.nextInt(0x10000)),
      );
    case 7:
      return [
        for (var i = random.nextInt(4); i > 0; i--) _value(random, depth + 1),
      ];
    default:
      return {
        for (var i = random.nextInt(4); i > 0; i--)
          _keys[random.nextInt(_keys.length)]: _value(random, depth + 1),
      };
  }
}

/// [node] with one value somewhere in it replaced, dropped or added.
Object? _mutate(Random random, Object? node, int depth) {
  if (node is Map<String, Object?> &&
      node.isNotEmpty &&
      random.nextInt(4) > 0) {
    final copy = Map<String, Object?>.of(node);
    final key = copy.keys.elementAt(random.nextInt(copy.length));
    switch (random.nextInt(4)) {
      case 0:
        copy.remove(key);
      case 1:
        copy[_keys[random.nextInt(_keys.length)]] = _value(random, depth);
      default:
        copy[key] = _mutate(random, copy[key], depth + 1);
    }
    return copy;
  }
  if (node is List<Object?> && node.isNotEmpty && random.nextInt(4) > 0) {
    final copy = List<Object?>.of(node);
    final at = random.nextInt(copy.length);
    copy[at] = _mutate(random, copy[at], depth + 1);
    return copy;
  }
  return _value(random, depth);
}

/// [text] with a few characters dropped, changed or inserted.
String _mutateText(Random random, String text) {
  final units = text.codeUnits.toList();
  for (var i = random.nextInt(3); i >= 0; i--) {
    final at = units.isEmpty ? 0 : random.nextInt(units.length);
    const marks = '{}[]",:0123456789-+.eEtfn ';
    final unit = marks.codeUnitAt(random.nextInt(marks.length));
    switch (random.nextInt(3)) {
      case 0 when units.isNotEmpty:
        units.removeAt(at);
      case 1 when units.isNotEmpty:
        units[at] = unit;
      default:
        units.insert(at, unit);
    }
  }
  return String.fromCharCodes(units);
}

String _input(Random random, List<Map<String, Object?>> seeds) {
  Object? json = random.nextInt(8) == 0
      ? _value(random, 0)
      : seeds[random.nextInt(seeds.length)];
  for (var i = random.nextInt(4); i >= 0; i--) {
    json = _mutate(random, json, 0);
  }
  final text = jsonEncode(json);
  return random.nextInt(4) == 0 ? _mutateText(random, text) : text;
}

/// The problem with reading [text], or null when there is none.
String? _check(String text) {
  final Object? decoded;
  try {
    decoded = jsonDecode(text);
  } on FormatException {
    return null; // Not JSON: the store never gets that far.
  }
  if (decoded is! Map<String, Object?>) return null;
  final EngineState state;
  try {
    state = EngineState.fromJson(decoded);
  } on FormatException {
    return null;
  } on TypeError {
    return null;
  }
  final saved = jsonEncode(state.toJson());
  final EngineState loaded;
  try {
    loaded = EngineState.fromJson(jsonDecode(saved) as Map<String, Object?>);
  } on Object catch (e) {
    return 'the state it read, saved as $saved, does not load: $e';
  }
  final again = jsonEncode(loaded.toJson());
  if (again != saved) return 'saved $saved, loaded back as $again';
  return null;
}

void main(List<String> arguments) {
  final seconds = secondsFrom(arguments);
  final random = Random.secure();
  final seeds = _seeds();
  final end = DateTime.now().add(Duration(seconds: seconds));
  var runs = 0;
  while (DateTime.now().isBefore(end)) {
    final text = _input(random, seeds);
    runs++;
    try {
      final problem = _check(text);
      if (problem != null) return saveCrash('engine_state', text, problem);
    } on Object catch (e) {
      return saveCrash('engine_state', text, e);
    }
  }
  stdout.writeln('$runs inputs in $seconds s, no failure');
}
