import 'package:flutter_test/flutter_test.dart';
import 'package:ivhelper/core/collection.dart';
import 'package:ivhelper/core/duplicates.dart';
import 'package:ivhelper/core/stats.dart';

CollectionEntry _e(
  String id, {
  String species = 'Florizarre',
  Iv iv = const Iv(15, 15, 15),
  double maxLevel = 50,
  League league = League.great,
  String? fast,
  String? c1,
  String? c2,
  ShadowState shadow = ShadowState.none,
  PokeSize size = PokeSize.none,
  bool lucky = false,
  bool shiny = false,
  bool costume = false,
  List<String> megas = const <String>[],
  bool favorite = false,
}) =>
    CollectionEntry(
      id: id,
      speciesName: species,
      iv: iv,
      maxLevel: maxLevel,
      league: league,
      rank: 12,
      percent: 98,
      cp: 1499,
      level: 20,
      fastMove: fast,
      chargedMove1: c1,
      chargedMove2: c2,
      shadow: shadow,
      size: size,
      lucky: lucky,
      shiny: shiny,
      costume: costume,
      megaForms: megas,
      favorite: favorite,
    );

void main() {
  final full = _e('a', fast: 'VINE_WHIP', c1: 'FRENZY_PLANT', c2: 'SLUDGE_BOMB');

  test('identique sur tous les champs, chargées dans n\'importe quel ordre',
      () {
    final m = findDuplicate(
      <CollectionEntry>[full],
      _e('new', fast: 'VINE_WHIP', c1: 'SLUDGE_BOMB', c2: 'FRENZY_PLANT'),
    );
    expect(m?.entry.id, 'a');
    expect(m?.kind, DuplicateKind.same);
    expect(m?.details, isEmpty);
    // Le favori, le rang et le PC ne comptent pas.
    expect(
      findDuplicate(
        <CollectionEntry>[
          _e('b', fast: 'VINE_WHIP', c1: 'FRENZY_PLANT', c2: 'SLUDGE_BOMB',
              favorite: true),
        ],
        _e('new', fast: 'VINE_WHIP', c1: 'FRENZY_PLANT', c2: 'SLUDGE_BOMB'),
      )?.kind,
      DuplicateKind.same,
    );
  });

  test('le nouveau remplit des champs vides : plus d\'infos', () {
    final m = findDuplicate(
      <CollectionEntry>[_e('a', c1: 'FRENZY_PLANT')],
      _e('new', fast: 'VINE_WHIP', c1: 'FRENZY_PLANT', c2: 'SLUDGE_BOMB',
          shiny: true, size: PokeSize.xxl),
    );
    expect(m?.kind, DuplicateKind.richer);
    expect(m?.details, <String>[
      'attaque immédiate',
      'attaque chargée',
      'taille',
      'shiny',
    ]);
  });

  test('le nouveau a moins d\'infos : signalé aussi', () {
    final m = findDuplicate(
      <CollectionEntry>[
        _e('a', fast: 'VINE_WHIP', lucky: true, megas: <String>['Méga-Florizarre']),
      ],
      _e('new'),
    );
    expect(m?.kind, DuplicateKind.poorer);
    expect(m?.details, <String>['attaque immédiate', 'chanceux', 'forme méga']);
  });

  test('une valeur différente, ou des infos en plus et en moins : pas un '
      'doublon', () {
    // Autre attaque immédiate.
    expect(
      findDuplicate(<CollectionEntry>[full], _e('new', fast: 'RAZOR_LEAF')),
      isNull,
    );
    // Autre taille.
    expect(
      findDuplicate(
        <CollectionEntry>[_e('a', size: PokeSize.xs)],
        _e('new', size: PokeSize.xxl),
      ),
      isNull,
    );
    // Shiny en plus mais attaque en moins.
    expect(
      findDuplicate(
        <CollectionEntry>[_e('a', fast: 'VINE_WHIP')],
        _e('new', shiny: true),
      ),
      isNull,
    );
  });

  test('espèce, IV, niveau max, ligue et obscur : toujours différents', () {
    final base = _e('a');
    for (final other in <CollectionEntry>[
      _e('new', species: 'Dracaufeu'),
      _e('new', iv: const Iv(15, 15, 14)),
      _e('new', maxLevel: 51),
      _e('new', league: League.ultra),
      _e('new', shadow: ShadowState.shadow),
      _e('new', shadow: ShadowState.purified),
    ]) {
      expect(findDuplicate(<CollectionEntry>[base], other), isNull);
    }
  });

  test('identique d\'abord, puis plus d\'infos, puis moins d\'infos', () {
    final poorer = _e('p', fast: 'VINE_WHIP', shiny: true);
    final richer = _e('r');
    final same = _e('s', fast: 'VINE_WHIP');
    final draft = _e('new', fast: 'VINE_WHIP');
    expect(
      findDuplicate(<CollectionEntry>[poorer, richer, same], draft)?.entry.id,
      's',
    );
    expect(
      findDuplicate(<CollectionEntry>[poorer, richer], draft)?.entry.id,
      'r',
    );
    expect(findDuplicate(<CollectionEntry>[poorer], draft)?.entry.id, 'p');
    expect(findDuplicate(const <CollectionEntry>[], draft), isNull);
  });
}
