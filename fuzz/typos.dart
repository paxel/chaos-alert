/// Fuzz target of the quiz's typo count (paxel/gates `fuzz.yml`, stack
/// `dart`): `dart run fuzz/typos.dart <seconds>`.
///
/// For the given time this feeds `typos(typed, word)` random strings: ASCII,
/// spaces, the accented letters, umlauts and ligatures it folds, and any
/// UTF-16 code unit, lone surrogates too. A pair fails when
///
/// - `typos` throws anything,
/// - the count is negative,
/// - the count is above the longer of the two strings as compared, that is
///   `typed.trim().toLowerCase()` and `word.toLowerCase()` (the plain
///   spelling is one of the folds, so no fold can count more), or
/// - a word typed exactly is not 0 typos: `typos(x, x) != 0`, for `x` without
///   spaces around it. Only `typed` is trimmed, as the word lists hold no
///   such spaces. `typos(' a', ' a')` is 1 (the word is not trimmed); the
///   target leaves that out instead of failing on it.
///
/// The first pair that fails is written as a JSON list `[typed, word]`
/// (non-ASCII as `\uXXXX`) to `fuzz/artifacts/typos/crash-<sha256>`, and the
/// run exits with 1.
library;

import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:chaos_core/chaos_core.dart';

import 'src/crash.dart';

/// Letters `typos` treats specially, more likely than any other.
const String _special = 'àáâäãåæçèéêëìíîïñòóôöõœùúûüýÿßāēīōūȳÄÖÜÉ ae oe ue ss ';

/// Seed words to mutate, like the lists hold them.
const List<String> _words = [
  'apple', 'Straße', 'Müller', 'œuvre', 'café', 'naïve', 'Ärger', //
  'über', 'façade', 'smörgåsbord', 'Æon', 'x', '',
];

int _unit(Random random) => switch (random.nextInt(6)) {
  0 => random.nextInt(0x10000),
  1 => _special.codeUnitAt(random.nextInt(_special.length)),
  2 => 0x20,
  _ => 0x61 + random.nextInt(26),
};

String _random(Random random) => String.fromCharCodes(
  List.generate(random.nextInt(40), (_) => _unit(random)),
);

String _mutate(Random random, String text) {
  final units = text.codeUnits.toList();
  for (var i = random.nextInt(4); i >= 0; i--) {
    final at = units.isEmpty ? 0 : random.nextInt(units.length + 1);
    switch (random.nextInt(3)) {
      case 0 when at < units.length:
        units.removeAt(at);
      case 1 when at < units.length:
        units[at] = _unit(random);
      default:
        units.insert(at, _unit(random));
    }
  }
  return String.fromCharCodes(units);
}

String _input(Random random) => random.nextInt(3) == 0
    ? _random(random)
    : _mutate(random, _words[random.nextInt(_words.length)]);

/// The problem with `typos(typed, word)`, or null when there is none.
String? _check(String typed, String word) {
  final count = typos(typed, word);
  if (count < 0) return 'negative count $count';
  final longest = max(
    typed.trim().toLowerCase().length,
    word.toLowerCase().length,
  );
  if (count > longest) return 'count $count above the longer length $longest';
  if (word == word.trim()) {
    final self = typos(word, word);
    if (self != 0) return 'typos(word, word) is $self, not 0';
  }
  return null;
}

void main(List<String> arguments) {
  final seconds = secondsFrom(arguments);
  final random = Random.secure();
  final end = DateTime.now().add(Duration(seconds: seconds));
  var runs = 0;
  while (DateTime.now().isBefore(end)) {
    final typed = _input(random);
    final word = random.nextInt(4) == 0 ? typed : _input(random);
    runs++;
    try {
      final problem = _check(typed, word);
      if (problem != null) {
        return saveCrash('typos', jsonEncode([typed, word]), problem);
      }
    } on Object catch (e) {
      return saveCrash('typos', jsonEncode([typed, word]), e);
    }
  }
  stdout.writeln('$runs pairs in $seconds s, no failure');
}
