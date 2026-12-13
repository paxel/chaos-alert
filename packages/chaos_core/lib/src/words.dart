import 'dart:math';

/// Where the night's word comes from: the list worked through in a shuffled
/// order, so no word repeats before every word was used once. The nag lines
/// are handed out the same way.
class WordDeck {
  WordDeck({List<int>? order, this.cursor = 0}) : order = order ?? [];

  /// Indices into the word list, in the order they are handed out.
  final List<int> order;

  /// How many of [order] were handed out.
  int cursor;

  /// The next word, reshuffling when the order is used up or no longer fits
  /// [words] (a new list shipped with an update).
  String next(List<String> words, Random random) {
    if (words.isEmpty) throw StateError('the word list is empty');
    final fits =
        order.length == words.length && order.every((i) => i < words.length);
    if (!fits || cursor >= order.length) {
      order
        ..clear()
        ..addAll(List.generate(words.length, (i) => i)..shuffle(random));
      cursor = 0;
    }
    return words[order[cursor++]];
  }
}

/// The four quiz options for [word], shuffled: the word itself, one that
/// looks similar and two random ones.
///
/// Similar means the same first letter and a length within two letters,
/// else the same first letter only, else any word.
List<String> quizOptions(String word, List<String> words, Random random) {
  final others = words.toSet()..remove(word);
  if (others.length < 3) {
    throw StateError('the word list needs at least four words');
  }
  String pick(Iterable<String> from) {
    final list = from.toList();
    return list[random.nextInt(list.length)];
  }

  final initial = word[0].toLowerCase();
  final sameInitial = others.where((w) => w[0].toLowerCase() == initial);
  final close = sameInitial.where((w) => (w.length - word.length).abs() <= 2);
  final similar = close.isNotEmpty
      ? pick(close)
      : sameInitial.isNotEmpty
      ? pick(sameInitial)
      : pick(others);
  others.remove(similar);
  final first = pick(others);
  others.remove(first);
  final second = pick(others);
  return [word, similar, first, second]..shuffle(random);
}

/// How many rounds the letter quiz has; each adds one letter.
const letterQuizRounds = 3;

/// The letter quiz for [word]: [letterQuizRounds] rounds of four shuffled
/// options. Round k offers the word's first k letters and three
/// distractors that share its first k - 1 letters and differ in the last.
///
/// Distractors are the beginnings of other words in [words]; when fewer
/// than three of those exist, random letters fill in.
List<List<String>> letterRounds(
  String word,
  List<String> words,
  Random random,
) => [
  for (var k = 1; k <= letterQuizRounds; k++)
    _letterRound(word.substring(0, k), words, random),
];

List<String> _letterRound(String right, List<String> words, Random random) {
  final found = right.substring(0, right.length - 1);
  // Case never tells options apart: a noun's capital "B" and a lowercase
  // "b" are the same letter.
  String key(String s) => s.toLowerCase();
  final taken = {key(right)};
  final candidates = {
    for (final w in words)
      if (w.length >= right.length && w.startsWith(found))
        w.substring(0, right.length),
  }..removeWhere((c) => key(c) == key(right));
  final distractors = <String>[];
  for (final c in candidates.toList()..shuffle(random)) {
    if (distractors.length == 3) break;
    if (taken.add(key(c))) distractors.add(c);
  }
  const letters = 'abcdefghijklmnopqrstuvwxyz';
  final spare = [
    for (final l in letters.split(''))
      if (!taken.contains(key('$found$l'))) '$found$l',
  ]..shuffle(random);
  distractors.addAll(spare.take(3 - distractors.length));
  return [right, ...distractors]..shuffle(random);
}

/// The positions the broken teeth quiz shows of a word of [length]
/// letters: half of them, rounded up, picked at random, in order.
List<int> brokenTeethShown(int length, Random random) => (List.generate(
  length,
  (i) => i,
)..shuffle(random)).take((length + 1) ~/ 2).toList()..sort();

/// The four broken teeth quiz options for [word], shuffled: the word and
/// three random words of the same length, each different from the word in
/// at least one [shown] position, so remembering the word is enough to
/// tell them apart.
///
/// When fewer than three such words exist, other words fill in; their
/// length tells them apart.
List<String> brokenTeethOptions(
  String word,
  List<int> shown,
  List<String> words,
  Random random,
) {
  final others = words.toSet()..remove(word);
  if (others.length < 3) {
    throw StateError('the word list needs at least four words');
  }
  bool looksDifferent(String w) =>
      w.length != word.length || shown.any((i) => w[i] != word[i]);
  final alike = [
    for (final w in others)
      if (w.length == word.length && looksDifferent(w)) w,
  ]..shuffle(random);
  final rest = [
    for (final w in others)
      if (w.length != word.length) w,
  ]..shuffle(random);
  final distractors = [...alike, ...rest].take(3);
  return [word, ...distractors]..shuffle(random);
}

/// How many typos [typed] has against [word]: wrong, missing and extra
/// letters count one each; letter case and spaces around it do not count,
/// and neither does a plain letter for an accented one: "e" for "é", "a"
/// or "ae" for "ä", "ss" for "ß".
int typos(String typed, String word) {
  final a = typed.trim().toLowerCase();
  final b = word.toLowerCase();
  return [for (final fold in _folds) _distance(fold(a), fold(b))].reduce(min);
}

/// The spellings [typos] accepts: as written, every accent dropped, and
/// German umlauts written with an e.
final _folds = <String Function(String)>[
  (s) => s,
  (s) => _fold(s, const {}),
  (s) => _fold(s, const {'ä': 'ae', 'ö': 'oe', 'ü': 'ue'}),
];

/// Accented letters to their plain spelling.
const _plain = {
  'à': 'a', 'á': 'a', 'â': 'a', 'ä': 'a', 'ã': 'a', 'å': 'a', //
  'æ': 'ae', 'ç': 'c', 'è': 'e', 'é': 'e', 'ê': 'e', 'ë': 'e', //
  'ì': 'i', 'í': 'i', 'î': 'i', 'ï': 'i', 'ñ': 'n', 'ò': 'o', //
  'ó': 'o', 'ô': 'o', 'ö': 'o', 'õ': 'o', 'œ': 'oe', 'ù': 'u', //
  'ú': 'u', 'û': 'u', 'ü': 'u', 'ý': 'y', 'ÿ': 'y', 'ß': 'ss', //
  'ā': 'a', 'ē': 'e', 'ī': 'i', 'ō': 'o', 'ū': 'u', 'ȳ': 'y',
};

String _fold(String s, Map<String, String> first) =>
    s.split('').map((c) => first[c] ?? _plain[c] ?? c).join();

int _distance(String a, String b) {
  var previous = List<int>.generate(b.length + 1, (j) => j);
  for (var i = 1; i <= a.length; i++) {
    final current = List<int>.filled(b.length + 1, 0)..[0] = i;
    for (var j = 1; j <= b.length; j++) {
      final swap = previous[j - 1] + (a[i - 1] == b[j - 1] ? 0 : 1);
      current[j] = [previous[j] + 1, current[j - 1] + 1, swap].reduce(min);
    }
    previous = current;
  }
  return previous[b.length];
}
