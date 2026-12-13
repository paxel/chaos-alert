import 'dart:math';

import 'package:chaos_core/chaos_core.dart';
import 'package:test/test.dart';

void main() {
  group('deck', () {
    test('hands out every word once before any repeats', () {
      final words = ['alpha', 'beta', 'gamma', 'delta', 'epsilon'];
      final deck = WordDeck();
      final random = Random(1);
      final firstRound = [for (var i = 0; i < 5; i++) deck.next(words, random)];
      expect(firstRound.toSet(), words.toSet());
      final secondRound = [
        for (var i = 0; i < 5; i++) deck.next(words, random),
      ];
      expect(secondRound.toSet(), words.toSet());
    });

    test('reshuffles when the word list changed', () {
      final deck = WordDeck(order: [0, 1, 2, 3, 4, 5], cursor: 2);
      final word = deck.next(['one', 'two', 'three'], Random(1));
      expect(['one', 'two', 'three'], contains(word));
      expect(deck.order.length, 3);
      expect(deck.cursor, 1);
    });
  });

  group('quiz options', () {
    test('are four distinct words containing the right one', () {
      final words = [
        'verdict',
        'venture',
        'harbour',
        'lantern',
        'quarrel',
        'nimbus',
      ];
      for (var seed = 0; seed < 50; seed++) {
        final options = quizOptions('verdict', words, Random(seed));
        expect(options, hasLength(4));
        expect(options.toSet(), hasLength(4));
        expect(options, contains('verdict'));
      }
    });

    test('include a word with the same first letter and a close length', () {
      final words = [
        'verdict',
        'venture',
        'vat',
        'harbour',
        'lantern',
        'quarrel',
      ];
      for (var seed = 0; seed < 50; seed++) {
        final options = quizOptions('verdict', words, Random(seed));
        expect(options, contains('venture'));
      }
    });

    test('fall back to the same first letter when no length is close', () {
      final words = ['verdict', 'vat', 'harbour', 'lantern', 'quarrel'];
      for (var seed = 0; seed < 50; seed++) {
        expect(quizOptions('verdict', words, Random(seed)), contains('vat'));
      }
    });

    test('fall back to random words when no first letter matches', () {
      final words = ['xylem', 'harbour', 'lantern', 'quarrel'];
      final options = quizOptions('xylem', words, Random(3));
      expect(options.toSet(), words.toSet());
    });
  });

  group('letter rounds', () {
    test('three rounds of four distinct options, each adding one letter to '
        'what was found', () {
      final words = ['arabesque', 'artisan', 'abash', 'tundra', 'harbour'];
      for (var seed = 0; seed < 50; seed++) {
        final rounds = letterRounds('arabesque', words, Random(seed));
        expect(rounds, hasLength(3));
        for (var k = 1; k <= 3; k++) {
          final options = rounds[k - 1];
          expect(options, hasLength(4));
          expect(options.toSet(), hasLength(4));
          expect(options, contains('arabesque'.substring(0, k)));
          for (final o in options) {
            expect(o, hasLength(k));
            expect(o.startsWith('arabesque'.substring(0, k - 1)), isTrue);
          }
        }
      }
    });

    test('distractors come from other words first', () {
      final words = [
        'arabesque',
        'artisan',
        'abash',
        'alder',
        'afoot',
        'arid',
        'argue',
      ];
      for (var seed = 0; seed < 50; seed++) {
        final rounds = letterRounds('arabesque', words, Random(seed));
        expect(rounds[1].toSet(), {'ar', 'ab', 'al', 'af'});
        expect(rounds[2].toSet(), {'ara', 'art', 'ari', 'arg'});
      }
    });

    test('random letters fill in when too few words share the beginning', () {
      final words = ['verdict', 'venture', 'harbour'];
      final rounds = letterRounds('verdict', words, Random(1));
      expect(rounds[0], containsAll(['v', 'h']));
      expect(rounds[1], contains('ve'));
      expect(rounds[2], containsAll(['ver', 'ven']));
    });
  });

  group('broken teeth', () {
    test('half the letters show, rounded up, each position once, in '
        'order', () {
      for (var length = 5; length <= 10; length++) {
        final shown = brokenTeethShown(length, Random(length));
        expect(shown, hasLength((length + 1) ~/ 2));
        expect(shown.toSet(), hasLength(shown.length));
        expect(shown, orderedEquals([...shown]..sort()));
        expect(shown.every((i) => i >= 0 && i < length), isTrue);
      }
    });

    test('the positions differ from quiz to quiz', () {
      final seen = {
        for (var i = 0; i < 20; i++) brokenTeethShown(8, Random(i)).join(),
      };
      expect(seen.length, greaterThan(1));
    });

    test('a word that looks the same at the shown positions is never '
        'offered', () {
      // "verdant" matches "verdict" at 0, 1, 2 and 3.
      const list = ['verdict', 'verdant', 'harbour', 'lantern', 'quarrel'];
      for (var i = 0; i < 20; i++) {
        final options = brokenTeethOptions(
          'verdict',
          const [0, 1, 2, 3],
          list,
          Random(i),
        );
        expect(options, hasLength(4));
        expect(options, contains('verdict'));
        expect(options, isNot(contains('verdant')));
      }
    });

    test('words of the same length come first; others only fill in', () {
      const list = ['verdict', 'harbour', 'lantern', 'ember', 'nimbus'];
      final options = brokenTeethOptions(
        'verdict',
        const [0, 2, 4, 6],
        list,
        Random(1),
      );
      expect(options, containsAll(['verdict', 'harbour', 'lantern']));
      expect(options, hasLength(4));
    });
  });

  group('typos', () {
    test('case and spaces around do not count', () {
      expect(typos(' BAHNHOF ', 'Bahnhof'), 0);
      expect(typos('bahnhif', 'Bahnhof'), 1);
    });

    test('a plain letter for an accented one is no typo', () {
      expect(typos('cafe', 'café'), 0);
      expect(typos('garcon', 'garçon'), 0);
      expect(typos('coeur', 'cœur'), 0);
      expect(typos('Grosse', 'Größe'), 0);
      expect(typos('groesse', 'Größe'), 0);
      expect(typos('grösse', 'Größe'), 0);
      expect(typos('Mädchen', 'Mädchen'), 0);
      expect(typos('maedchen', 'Mädchen'), 0);
      expect(typos('madchen', 'Mädchen'), 0);
    });

    test('a real "ae" in the word is not folded away', () {
      expect(typos('aequus', 'aequus'), 0);
      expect(typos('equus', 'aequus'), 1);
    });

    test('a wrong letter still counts, accented or not', () {
      expect(typos('cafo', 'café'), 1);
      expect(typos('mudchen', 'Mädchen'), 1);
    });
  });

  test('letter rounds never offer the same letter in another case', () {
    const words = ['Bahnhof', 'bitter', 'Banane', 'Brücke', 'balance'];
    for (var seed = 0; seed < 20; seed++) {
      final rounds = letterRounds('Bahnhof', words, Random(seed));
      for (final round in rounds) {
        final keys = round.map((o) => o.toLowerCase()).toSet();
        expect(keys, hasLength(4), reason: '$round');
      }
      expect(rounds.first, contains('B'));
    }
  });
}
