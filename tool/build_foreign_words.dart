// Builds assets/words_de_simple.txt, assets/words_de_hard.txt,
// assets/words_fr.txt and assets/words_la.txt from Lexique 3.83, the
// FrequencyWords OpenSubtitles 2018 list, the Dickinson College Commentaries
// Latin Core Vocabulary and the kaikki.org Wiktionary extracts.
//
//   curl -L -o Lexique383.zip http://www.lexique.org/databases/Lexique383/Lexique383.zip
//   unzip Lexique383.zip
//   curl -L -o de_full.txt https://raw.githubusercontent.com/hermitdave/FrequencyWords/525f9b560de45753a5ea01069454e72e9aa541c6/content/2018/de/de_full.txt
//   curl -L -o en_50k.txt https://raw.githubusercontent.com/hermitdave/FrequencyWords/525f9b560de45753a5ea01069454e72e9aa541c6/content/2018/en/en_50k.txt
//   curl -L -o latin-core-list.csv 'https://dcc.dickinson.edu/latin-core-list.csv?page&_format=csv'
//   curl -L -O https://kaikki.org/dictionary/German/kaikki.org-dictionary-German.jsonl
//   curl -L -O https://kaikki.org/dictionary/French/kaikki.org-dictionary-French.jsonl
//   dart run tool/build_foreign_words.dart Lexique383/Lexique383.tsv \
//       kaikki.org-dictionary-French.jsonl de_full.txt en_50k.txt \
//       kaikki.org-dictionary-German.jsonl latin-core-list.csv
//
// The kaikki.org files and the DCC list are not versioned; the lists were
// built from the kaikki.org extracts of 2026-10-30 (English Wiktionary dump
// of 2026-10-01) and the DCC list as downloaded on 2026-12-13.
//
// Wiktionary (kaikki.org): a spelling is a headword when it has a noun, verb,
// adjective or adverb entry with at least one sense that is not tagged as a
// form-of, alt-of, abbreviation, initialism, acronym, misspelling, obsolete
// or archaic sense, and that is not also an inflected form of another word
// (eingeführt). A word is dropped when any entry with that spelling (case
// ignored) has a sense tagged vulgar, offensive, derogatory, pejorative or
// slur, or is in a slur, swear word, sex position, genitalia, prostitution,
// feces or bodily fluids category, or is one of the few vulgar words
// Wiktionary does not tag (_untaggedVulgar).
//
// German: a word is a Wiktionary headword as above, nouns capitalised
// (Bahnhof) and other words lowercase. Since the frequency list is
// lowercased, a word is dropped when the same letters are both a capitalised
// and a lowercase headword of any part of speech (Essen/essen,
// Dreißig/dreißig), a proper noun (Wiktionary "name" entry, e.g. Fischer),
// or rank higher in en_50k.txt than in de_full.txt (subtitles are full of
// English names: Ethan, Molly). Its frequency rank is the line of its
// lowercased form in de_full.txt: rank 2000 to 12000 makes the simple list
// (common, but not basic), rank 12000 to 24000 the hard list (less common,
// but not obscure), so the two lists are disjoint.
//
// French: a word is a Lexique lemma (islem 1, the spelling is its own lemma)
// of a noun (NOM), verb (VER) or adjective (ADJ), or an adverb (ADV) not
// ending in -ment, that is also a Wiktionary headword as above, except that
// it may also be an inflected form (Lexique already gives lemmas, and many
// French nouns are also verb forms: approche). Where only the spelling with
// œ for oe is a headword (Lexique oeuvre, Wiktionary œuvre), the word takes
// that spelling. Its frequency is the mean of the Lexique film and book
// lemma frequencies per million words (highest of its parts of speech);
// 6 to 60 makes the list
// (common, but not basic).
//
// Latin: a word is the first form of a DCC Latin Core Vocabulary headword
// (abeō -īre -iī -itum gives abeo) with macrons and breves stripped; the
// whole core list counts as common.
//
// Every word is 5 to 10 letters long and made only of precomposed letters
// (German a-z äöüß, a capital A-Z ÄÖÜ for nouns; French a-z àâäçéèêëîïôöùûüÿ
// œæ; Latin a-z), so it is in NFC and each letter is one code unit. No
// digits, hyphens, apostrophes or spaces.
import 'dart:convert';
import 'dart:io';

const _deBasicRank = 2000;
const _deSimpleRank = 12000;
const _deHardRank = 24000;
const _frMinFreq = 6.0;
const _frMaxFreq = 60.0;

const _wordPos = {'noun', 'verb', 'adj', 'adv'};
const _notHeadword = {
  'form-of',
  'alt-of',
  'abbreviation',
  'initialism',
  'acronym',
  'misspelling',
  'obsolete',
  'archaic',
};
const _offensive = {'vulgar', 'offensive', 'derogatory', 'pejorative', 'slur'};
const _offensiveTopics = {
  'Sex positions',
  'Genitalia',
  'Prostitution',
  'Feces',
  'Bodily fluids',
};

/// Vulgar words Wiktionary does not tag as such, lowercased.
const _untaggedVulgar = {
  'pimmel', 'bumsen', 'kotzen', 'pissen', //
  'bander', 'bouffer', 'nichon', 'pisser',
};

void main(List<String> args) {
  if (args.length != 6) {
    stderr.writeln(
      'usage: dart run tool/build_foreign_words.dart <Lexique383.tsv> '
      '<kaikki French.jsonl> <de_full.txt> <en_50k.txt> '
      '<kaikki German.jsonl> <latin-core-list.csv>',
    );
    exit(64);
  }
  final french = _french(args[0], _Wiktionary.read(args[1]));
  final german = _german(args[2], args[3], _Wiktionary.read(args[4]));
  final latin = _latin(args[5]);

  if (german.simple.intersection(german.hard).isNotEmpty) {
    throw StateError('German simple and hard lists overlap');
  }
  _write('assets/words_de_simple.txt', german.simple);
  _write('assets/words_de_hard.txt', german.hard);
  _write('assets/words_fr.txt', french);
  _write('assets/words_la.txt', latin);
}

/// What a kaikki.org extract says about each spelling.
class _Wiktionary {
  /// Spelling -> parts of speech it is a headword of.
  final headwords = <String, Set<String>>{};

  /// Spellings that are a headword of any part of speech but a name.
  final anyHeadwords = <String>{};

  /// Spellings that are also an inflected form of another word.
  final forms = <String>{};

  /// Lowercased spellings that are proper nouns.
  final names = <String>{};

  /// Lowercased spellings with an offensive sense.
  final offensive = <String>{};

  static _Wiktionary read(String path) {
    final w = _Wiktionary();
    final lines = File(path).readAsLinesSync().where((l) => l.isNotEmpty);
    for (final line in lines) {
      final entry = jsonDecode(line) as Map<String, dynamic>;
      final word = entry['word'] as String;
      final pos = entry['pos'] as String;
      final senses = (entry['senses'] as List<dynamic>? ?? const [])
          .cast<Map<String, dynamic>>();
      if (pos == 'name') w.names.add(word.toLowerCase());
      if ([entry, ...senses].any(_offensiveTopic)) {
        w.offensive.add(word.toLowerCase());
      }
      var headword = false;
      for (final sense in senses) {
        final tags = {...?(sense['tags'] as List<dynamic>?)?.cast<String>()};
        if (tags.any(_offensive.contains)) w.offensive.add(word.toLowerCase());
        for (final of
            in (sense['form_of'] as List<dynamic>? ?? const [])
                .cast<Map<String, dynamic>>()) {
          if (of['word'] != word) w.forms.add(word);
        }
        if (!sense.containsKey('form_of') &&
            !sense.containsKey('alt_of') &&
            !tags.any(_notHeadword.contains)) {
          headword = true;
        }
      }
      if (headword && pos != 'name') w.anyHeadwords.add(word);
      if (headword && _wordPos.contains(pos)) {
        w.headwords.putIfAbsent(word, () => {}).add(pos);
      }
    }
    return w;
  }

  /// Whether an entry or sense is in an offensive category.
  static bool _offensiveTopic(Map<String, dynamic> node) =>
      (node['categories'] as List<dynamic>? ?? const []).any((c) {
        final name = c is Map<String, dynamic> ? c['name'] : c;
        return name is String &&
            (_offensiveTopics.contains(name) ||
                name.endsWith(' slurs') ||
                name.endsWith(' swear words'));
      });
}

({Set<String> simple, Set<String> hard}) _german(
  String frequencyPath,
  String englishPath,
  _Wiktionary wikt,
) {
  final englishLines = File(englishPath).readAsLinesSync();
  final english = {
    for (var rank = 0; rank < englishLines.length; rank++)
      englishLines[rank].split(' ').first: rank,
  };
  final shape = RegExp(r'^[A-ZÄÖÜa-zäöüß][a-zäöüß]{4,9}$');
  // Lowercased spellings that are a capitalised headword of any kind.
  final capitals = {
    for (final w in wikt.anyHeadwords)
      if (w != w.toLowerCase()) w.toLowerCase(),
  };
  // Lowercased spelling -> the word: a lowercase non-noun or a capitalised
  // noun, unless the letters are both a capitalised and a lowercase headword.
  final byKey = <String, String>{};
  for (final MapEntry(key: word, value: pos) in wikt.headwords.entries) {
    final key = word.toLowerCase();
    if (!shape.hasMatch(word) ||
        wikt.forms.contains(word) ||
        (capitals.contains(key) && wikt.anyHeadwords.contains(key))) {
      continue;
    }
    if (word == key ? pos.any((p) => p != 'noun') : pos.contains('noun')) {
      byKey[key] = word;
    }
  }
  final simple = <String>{};
  final hard = <String>{};
  final lines = File(frequencyPath).readAsLinesSync();
  for (var rank = 0; rank < lines.length && rank < _deHardRank; rank++) {
    final key = lines[rank].split(' ').first;
    final word = byKey[key];
    if (rank < _deBasicRank ||
        word == null ||
        wikt.names.contains(key) ||
        (english[key] ?? rank) < rank ||
        wikt.offensive.contains(key) ||
        _untaggedVulgar.contains(key)) {
      continue;
    }
    (rank < _deSimpleRank ? simple : hard).add(word);
  }
  return (simple: simple, hard: hard);
}

Set<String> _french(String lexiquePath, _Wiktionary wikt) {
  final shape = RegExp(r'^[a-zàâäçéèêëîïôöùûüÿœæ]{5,10}$');
  const pos = {'NOM', 'VER', 'ADJ', 'ADV'};
  final lines = File(lexiquePath).readAsLinesSync();
  final header = lines.first.split('\t');
  int col(String name) => header.indexOf(name);
  final (ortho, lemme, cgram, films, livres, islem) = (
    col('ortho'),
    col('lemme'),
    col('cgram'),
    col('freqlemfilms2'),
    col('freqlemlivres'),
    col('islem'),
  );
  final frequency = <String, double>{};
  for (final line in lines.skip(1)) {
    final f = line.split('\t');
    final lemma = f[lemme];
    // Lexique spells œ as oe (oeuvre); Wiktionary has the headword œuvre.
    final word = wikt.headwords.containsKey(lemma)
        ? lemma
        : lemma.replaceAll('oe', 'œ');
    if (f[islem] != '1' ||
        f[ortho] != lemma ||
        !pos.contains(f[cgram]) ||
        (f[cgram] == 'ADV' && word.endsWith('ment')) ||
        !shape.hasMatch(word)) {
      continue;
    }
    final freq = (double.parse(f[films]) + double.parse(f[livres])) / 2;
    if (freq > (frequency[word] ?? -1)) frequency[word] = freq;
  }
  return {
    for (final MapEntry(key: word, value: freq) in frequency.entries)
      if (freq >= _frMinFreq &&
          freq < _frMaxFreq &&
          wikt.headwords.containsKey(word) &&
          !wikt.names.contains(word) &&
          !wikt.offensive.contains(word) &&
          !_untaggedVulgar.contains(word))
        word,
  };
}

Set<String> _latin(String csvPath) {
  const plain = {
    'ā': 'a', 'ē': 'e', 'ī': 'i', 'ō': 'o', 'ū': 'u', 'ȳ': 'y', //
    'ă': 'a', 'ĕ': 'e', 'ĭ': 'i', 'ŏ': 'o', 'ŭ': 'u',
  };
  final shape = RegExp(r'^[a-z]{5,10}$');
  final rows = _csv(File(csvPath).readAsStringSync());
  final column = rows.first.indexOf('Headword');
  return {
    for (final row in rows.skip(1))
      if (row[column]
              .trim()
              .split(RegExp(r'\s+'))
              .first
              .split('')
              .map((c) => plain[c] ?? c)
              .join()
          case final word when shape.hasMatch(word))
        word,
  };
}

/// Parses RFC 4180 CSV.
List<List<String>> _csv(String text) {
  final rows = <List<String>>[];
  var row = <String>[];
  final field = StringBuffer();
  var quoted = false;
  for (var i = 0; i < text.length; i++) {
    final c = text[i];
    if (quoted) {
      if (c == '"' && i + 1 < text.length && text[i + 1] == '"') {
        field.write('"');
        i++;
      } else if (c == '"') {
        quoted = false;
      } else {
        field.write(c);
      }
    } else if (c == '"') {
      quoted = true;
    } else if (c == ',') {
      row.add(field.toString());
      field.clear();
    } else if (c == '\n') {
      row.add(field.toString());
      field.clear();
      rows.add(row);
      row = [];
    } else if (c != '\r') {
      field.write(c);
    }
  }
  if (field.isNotEmpty || row.isNotEmpty) rows.add([...row, '$field']);
  return rows;
}

void _write(String path, Set<String> words) {
  final sorted = words.toList()..sort();
  File(path).writeAsStringSync('${sorted.join('\n')}\n');
  stdout.writeln('${sorted.length} words written to $path');
}
