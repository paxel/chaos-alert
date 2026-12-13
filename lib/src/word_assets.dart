import 'package:chaos_core/chaos_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// The asset of each word list, one word per line.
const wordListAssets = {
  WordList.lessCommon: 'assets/words.txt',
  WordList.simple: 'assets/simple_words.txt',
  WordList.germanSimple: 'assets/words_de_simple.txt',
  WordList.germanHard: 'assets/words_de_hard.txt',
  WordList.latin: 'assets/words_la.txt',
  WordList.french: 'assets/words_fr.txt',
};

/// The bundled words of [list].
Future<List<String>> loadWords(AssetBundle bundle, WordList list) async =>
    (await bundle.loadString(wordListAssets[list]!))
        .split('\n')
        .map((w) => w.trim())
        .where((w) => w.isNotEmpty)
        .toList();

/// Every bundled word list.
Future<Map<WordList, List<String>>> loadWordLists(AssetBundle bundle) async => {
  for (final list in WordList.values) list: await loadWords(bundle, list),
};

/// The bundled nag lines, one per line; lines starting with # are notes.
Future<List<String>> loadNagLines(AssetBundle bundle) async =>
    (await bundle.loadString('assets/nag_lines.txt'))
        .split('\n')
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty && !l.startsWith('#'))
        .toList();

/// Puts the word lists' copyright notices on the licences page; SCOWL's
/// licence and the CC BY-SA sources ask for them in every copy.
void registerWordLicence(AssetBundle bundle) =>
    LicenseRegistry.addLicense(() async* {
      yield LicenseEntryWithLineBreaks([
        'Word lists (SCOWL, 12dicts, Lexique, FrequencyWords, Wiktionary, DCC)',
      ], await bundle.loadString('assets/WORDS-LICENSE.txt'));
    });
