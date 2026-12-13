import 'dart:math';

import 'package:chaos_alert/src/word_assets.dart';
import 'package:chaos_core/chaos_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('the bundled list holds about 1,450 distinct words of 5 to 10 '
      'letters', () async {
    final words = await loadWords(rootBundle, WordList.lessCommon);
    expect(words.length, greaterThan(1400));
    expect(words.toSet(), hasLength(words.length));
    for (final w in words) {
      expect(w, matches(RegExp(r'^[a-z]{5,10}$')));
    }
  });

  test('the bundled simple list holds distinct words of 5 to 10 letters, '
      'none of them in the less common list', () async {
    final simple = await loadWords(rootBundle, WordList.simple);
    final words = (await loadWords(rootBundle, WordList.lessCommon)).toSet();
    expect(simple.length, greaterThan(7000));
    expect(simple.toSet(), hasLength(simple.length));
    for (final w in simple) {
      expect(w, matches(RegExp(r'^[a-z]{5,10}$')));
      expect(words.contains(w), isFalse);
    }
  });

  test('the German, Latin and French lists hold distinct words of 5 to 10 '
      'letters, accents kept, no Latin macrons', () async {
    final letters = RegExp(r'^\p{L}{5,10}$', unicode: true);
    for (final list in [
      WordList.germanSimple,
      WordList.germanHard,
      WordList.latin,
      WordList.french,
    ]) {
      final words = await loadWords(rootBundle, list);
      expect(words.length, greaterThan(400), reason: list.name);
      expect(words.toSet(), hasLength(words.length), reason: list.name);
      for (final w in words) {
        expect(w, matches(letters), reason: list.name);
      }
    }
    final latin = await loadWords(rootBundle, WordList.latin);
    expect(latin.where((w) => w.contains(RegExp('[āēīōūȳ]'))), isEmpty);
  });

  test('the German simple and hard lists share no word', () async {
    final simple = (await loadWords(rootBundle, WordList.germanSimple)).toSet();
    final hard = await loadWords(rootBundle, WordList.germanHard);
    expect(hard.where(simple.contains), isEmpty);
  });

  test(
    'every word of every list gets four quiz options from its list',
    () async {
      final lists = await loadWordLists(rootBundle);
      final random = Random(1);
      for (final words in lists.values) {
        for (final w in words) {
          expect(quizOptions(w, words, random).toSet(), hasLength(4));
        }
      }
    },
  );

  test('the bundled nag lines are 300 distinct lines of at most 200 '
      'characters, notes left out', () async {
    final lines = await loadNagLines(rootBundle);
    expect(lines, hasLength(300));
    expect(lines.toSet(), hasLength(300));
    for (final l in lines) {
      expect(l.startsWith('#'), isFalse);
      expect(l.length, lessThanOrEqualTo(200));
    }
  });

  test('the licences page carries the word list notice', () async {
    registerWordLicence(rootBundle);
    final entries = await LicenseRegistry.licenses.toList();
    final words = entries.firstWhere(
      (e) => e.packages.contains(
        'Word lists (SCOWL, 12dicts, Lexique, FrequencyWords, Wiktionary, DCC)',
      ),
    );
    final text = words.paragraphs.map((p) => p.text).join('\n');
    expect(text, contains('Kevin Atkinson'));
    expect(text, contains('Public'));
    expect(text, contains('CC BY-SA 4.0'));
  });
}
