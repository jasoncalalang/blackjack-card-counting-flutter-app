import 'package:ace_count/core/cards.dart';
import 'package:ace_count/core/counting.dart';
import 'package:ace_count/core/glossary.dart';
import 'package:flutter_test/flutter_test.dart';

const _ids =
    'running_count true_count decks_left shoe cut_card penetration hole_card '
    'upcard stiff_hand hard_hand soft_hand natural push s17 h17 das '
    'late_surrender insurance index deviation unit spread bankroll variance '
    'risk_of_ruin balanced unbalanced tag basic_strategy illustrious_18 fab_4 '
    'key_count bust hit stand double';

void main() {
  test('has exactly the agreed ids', () {
    expect(glossary.map((e) => e.id).toList()..sort(), _ids.split(' ')..sort());
    expect(glossaryById('true_count')!.term, 'True count');
    expect(glossaryById('nothing'), isNull);
  });

  test('is alphabetical with short, complete definitions', () {
    final terms = [for (final e in glossary) e.term.toLowerCase()];
    expect(terms, [...terms]..sort());
    for (final e in glossary) {
      expect(e.definition, endsWith('.'), reason: e.id);
      expect(
        RegExp(r'\.( |$)').allMatches(e.definition).length,
        lessThanOrEqualTo(2),
        reason: e.id,
      );
    }
  });

  test('tagRanks shortens runs', () {
    expect(tagRanks(CountingSystem.hiLo, 1), '2 to 6');
    expect(tagRanks(CountingSystem.hiLo, 0), '7 to 9');
    expect(tagRanks(CountingSystem.hiLo, -1), '10 to A');
    expect(tagRanks(CountingSystem.ko, 0), '8, 9');
    expect(tagRanks(CountingSystem.hiOptI, 0), '2, 7 to 9, A');
    expect(tagRanks(CountingSystem.omegaII, 1), '2, 3, 7');
    expect(tagRanks(CountingSystem.zen, -1), Rank.ace.label);
  });
}
