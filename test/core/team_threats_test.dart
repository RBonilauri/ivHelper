import 'package:flutter_test/flutter_test.dart';
import 'package:ivhelper/core/best_team.dart';
import 'package:ivhelper/core/duel.dart';
import 'package:ivhelper/core/meta.dart';
import 'package:ivhelper/core/moves.dart';
import 'package:ivhelper/core/poke_type.dart';
import 'package:ivhelper/core/species_repository.dart';
import 'package:ivhelper/core/stats.dart';
import 'package:ivhelper/core/team_threats.dart';

MetaMove _m(PokeType t) => MetaMove(id: t.id, nameFr: t.nameFr, type: t);

MetaEntry _opp(
  int rank,
  String name,
  List<PokeType> types,
  List<PokeType> moves, {
  List<String> best = const <String>[],
  List<String> worst = const <String>[],
}) =>
    MetaEntry(
      rank: rank,
      name: name,
      species: name,
      shadow: false,
      types: types,
      score: 90,
      fast: _m(moves.first),
      charged: <MetaMove>[for (final t in moves.skip(1)) _m(t)],
      bestMatchups: best,
      worstMatchups: worst,
    );

TeamCandidate _member(
  String species,
  PokeType type, {
  String? metaName,
  List<String> beats = const <String>[],
  List<String> losesTo = const <String>[],
}) =>
    TeamCandidate(
      id: species,
      species: species,
      shadow: false,
      types: <PokeType>[type],
      moveTypes: <PokeType>[type],
      ivRank: 0,
      metaName: metaName,
      beats: beats,
      losesTo: losesTo,
    );

final List<MetaEntry> _meta = <MetaEntry>[
  _opp(1, 'Feunard', <PokeType>[PokeType.fire], <PokeType>[PokeType.fire]),
  _opp(2, 'Ptéra', <PokeType>[PokeType.grass], <PokeType>[PokeType.grass]),
  _opp(
    3,
    'Corvaillus',
    <PokeType>[PokeType.steel, PokeType.flying],
    <PokeType>[PokeType.flying, PokeType.steel],
  ),
  _opp(
    4,
    'Électhor',
    <PokeType>[PokeType.electric, PokeType.flying],
    <PokeType>[PokeType.electric, PokeType.flying],
  ),
];

final List<TeamCandidate> _team = <TeamCandidate>[
  _member('Florizarre', PokeType.grass),
  _member('Empiflor', PokeType.grass),
  _member('Tortank', PokeType.water),
];

void main() {
  test('menace par les types : attaque super efficace sans en subir', () {
    expect(threatens(_meta[0], _team[0]), isTrue); // Feu sur Plante
    expect(threatens(_meta[0], _team[2]), isFalse); // Feu sur Eau
    expect(threatens(_meta[1], _team[2]), isTrue); // Plante sur Eau
    // Eau touche Feu en super efficace : Feunard ne menace pas un Pokémon
    // Eau, même avec une attaque Plante.
    final fireGrass = _opp(
      9,
      'Mélofée',
      <PokeType>[PokeType.fire],
      <PokeType>[PokeType.fire, PokeType.grass],
    );
    expect(threatens(fireGrass, _team[2]), isFalse);
  });

  test('menace : les matchs PvPoke passent avant les types', () {
    final loses = _member('Tortank', PokeType.water, losesTo: <String>['Feunard']);
    expect(threatens(_meta[0], loses), isTrue);
    final wins = _member('Florizarre', PokeType.grass, beats: <String>['Feunard']);
    expect(threatens(_meta[0], wins), isFalse);
    final named = _member('Tortank', PokeType.water, metaName: 'Tortank');
    final strong = _opp(
      5,
      'Ronflex',
      <PokeType>[PokeType.normal],
      <PokeType>[PokeType.normal],
      best: <String>['Tortank'],
    );
    expect(threatens(strong, named), isTrue);
  });

  test('pires adversaires : ceux qui battent le plus de membres d\'abord', () {
    final threats = teamThreats(_team, _meta);
    expect(
      <String>[for (final t in threats) t.opponent.name],
      <String>['Électhor', 'Feunard', 'Corvaillus'],
    );
    expect(threats.first.beaten, <int>[0, 1, 2]);
    expect(threats[1].beaten, <int>[0, 1]);
    // Ptéra ne bat qu'un membre sur trois : pas listé.
  });

  test('pires adversaires : avec un seul membre, ceux qui le battent', () {
    final threats = teamThreats(<TeamCandidate>[_team[2]], _meta);
    expect(
      <String>[for (final t in threats) t.opponent.name],
      <String>['Ptéra', 'Électhor'],
    );
    expect(teamThreats(const <TeamCandidate>[], _meta), isEmpty);
    // Le top limite les adversaires examinés.
    expect(teamThreats(_team, _meta, top: 2), hasLength(1));
  });

  group('membre de l\'équipe', () {
    const fast = Move(
      id: 'WATER_GUN',
      nameFr: 'Pistolet à O',
      type: PokeType.water,
      isFast: true,
      power: 3,
      energyGain: 3,
      turns: 1,
    );
    const otherFast = Move(
      id: 'BITE',
      nameFr: 'Morsure',
      type: PokeType.dark,
      isFast: true,
      power: 4,
      energyGain: 2,
      turns: 1,
    );
    const hydro = Move(
      id: 'HYDRO_CANNON',
      nameFr: 'Hydroblast',
      type: PokeType.water,
      isFast: false,
      power: 80,
      energy: 40,
    );
    const ice = Move(
      id: 'ICE_BEAM',
      nameFr: 'Laser Glace',
      type: PokeType.ice,
      isFast: false,
      power: 90,
      energy: 55,
    );
    final moves = MoveBook(const <Move>[fast, otherFast, hydro, ice]);
    const species = Species(
      dex: 9,
      nameFr: 'Tortank',
      base: BaseStats(171, 207, 188),
      types: <PokeType>[PokeType.water],
      fastMoves: <String>['WATER_GUN', 'BITE'],
      chargedMoves: <String>['HYDRO_CANNON', 'ICE_BEAM'],
    );
    final meta = MetaSnapshot(
      updated: '2026-11-30',
      leagues: <MetaLeague, List<MetaEntry>>{
        MetaLeague.great: <MetaEntry>[
          MetaEntry(
            rank: 7,
            name: 'Tortank',
            species: 'Tortank',
            shadow: false,
            types: const <PokeType>[PokeType.water],
            score: 88,
            fast: const MetaMove(
              id: 'WATER_GUN',
              nameFr: 'Pistolet à O',
              type: PokeType.water,
            ),
            charged: const <MetaMove>[
              MetaMove(id: 'HYDRO_CANNON', nameFr: 'Hydroblast', type: PokeType.water),
            ],
            bestMatchups: const <String>['Feunard'],
            worstMatchups: const <String>['Ptéra'],
          ),
        ],
      },
    );

    test('sans attaques choisies : celles de la méta, meilleurs IV', () {
      final m = threatMember(species, MetaLeague.great, meta, moves);
      expect(m.species, 'Tortank');
      expect(m.metaName, 'Tortank');
      expect(m.metaRank, 7);
      expect(m.beats, <String>['Feunard']);
      expect(m.losesTo, <String>['Ptéra']);
      expect(m.moveTypes, <PokeType>[PokeType.water]);
      final (iv, level) = bestIvUnderCap(species.base, 1500);
      final expected = Fighter.of(
        base: species.base,
        iv: iv,
        level: level,
        types: species.types,
        fast: fast,
        charged: <Move>[hydro],
      )!;
      expect(m.fighter, isNotNull);
      expect(m.fighter!.atk, expected.atk);
      expect(m.fighter!.hp, expected.hp);
      expect(m.fighter!.fast.id, 'WATER_GUN');
    });

    test('avec ses attaques et ses IV de collection', () {
      const iv = Iv(0, 15, 15);
      final m = threatMember(
        species,
        MetaLeague.great,
        meta,
        moves,
        chosen: <Move>[otherFast, ice],
        iv: iv,
        maxLevel: 51,
      );
      final level = levelUnderCap(species.base, iv, 1500, maxLevel: 51);
      final expected = Fighter.of(
        base: species.base,
        iv: iv,
        level: level,
        types: species.types,
        fast: otherFast,
        charged: <Move>[ice],
      )!;
      expect(m.fighter!.atk, expected.atk);
      expect(m.fighter!.def, expected.def);
      expect(m.fighter!.fast.id, 'BITE');
      expect(<String>[for (final c in m.fighter!.charged) c.id], <String>['ICE_BEAM']);
      expect(m.moveTypes, <PokeType>[PokeType.dark, PokeType.ice]);
    });

    test('hors méta : attaques probables (méta d\'une autre ligue), duel '
        'possible', () {
      final m = threatMember(species, MetaLeague.ultra, meta, moves);
      expect(m.metaName, isNull);
      expect(m.moveTypes, <PokeType>[PokeType.water]);
      expect(m.fighter, isNotNull);
      expect(m.fighter!.fast.id, 'WATER_GUN');
      expect(
        <String>[for (final c in m.fighter!.charged) c.id],
        <String>['HYDRO_CANNON'],
      );
    });
  });
}
