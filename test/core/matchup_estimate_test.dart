import 'package:flutter_test/flutter_test.dart';
import 'package:ivhelper/core/matchup_estimate.dart';
import 'package:ivhelper/core/meta.dart';
import 'package:ivhelper/core/moves.dart';
import 'package:ivhelper/core/poke_type.dart';
import 'package:ivhelper/core/species_repository.dart';
import 'package:ivhelper/core/stats.dart';

const Move _waterGun = Move(
  id: 'WATER_GUN',
  nameFr: 'Pistolet à O',
  type: PokeType.water,
  isFast: true,
  power: 3,
  energyGain: 3,
  turns: 1,
);
const Move _bite = Move(
  id: 'BITE',
  nameFr: 'Morsure',
  type: PokeType.dark,
  isFast: true,
  power: 4,
  energyGain: 2,
  turns: 1,
);
const Move _hydro = Move(
  id: 'HYDRO_CANNON',
  nameFr: 'Hydroblast',
  type: PokeType.water,
  isFast: false,
  power: 80,
  energy: 40,
);
const Move _ice = Move(
  id: 'ICE_BEAM',
  nameFr: 'Laser Glace',
  type: PokeType.ice,
  isFast: false,
  power: 90,
  energy: 55,
);
const Move _surf = Move(
  id: 'SURF',
  nameFr: 'Surf',
  type: PokeType.water,
  isFast: false,
  power: 65,
  energy: 40,
);
final MoveBook _moves =
    MoveBook(const <Move>[_waterGun, _bite, _hydro, _ice, _surf]);

const Species _tortank = Species(
  dex: 9,
  nameFr: 'Tortank',
  base: BaseStats(171, 207, 188),
  types: <PokeType>[PokeType.water],
  fastMoves: <String>['WATER_GUN', 'BITE'],
  chargedMoves: <String>['HYDRO_CANNON', 'ICE_BEAM', 'SURF'],
);

MetaMove _m(String id, PokeType t) => MetaMove(id: id, nameFr: id, type: t);

MetaEntry _opp(int rank, String name, PokeType type) => MetaEntry(
      rank: rank,
      name: name,
      species: name,
      shadow: false,
      types: <PokeType>[type],
      score: 90,
      fast: _m(type.id, type),
      charged: <MetaMove>[_m('${type.id}2', type)],
      bestMatchups: const <String>[],
      worstMatchups: const <String>[],
    );

void main() {
  group('attaques prêtées à un Pokémon hors méta', () {
    test('celles de la méta d\'une autre ligue', () {
      final meta = MetaSnapshot(
        updated: '2026-11-30',
        leagues: <MetaLeague, List<MetaEntry>>{
          MetaLeague.ultra: <MetaEntry>[
            MetaEntry(
              rank: 40,
              name: 'Tortank',
              species: 'Tortank',
              shadow: false,
              types: const <PokeType>[PokeType.water],
              score: 80,
              fast: _m('BITE', PokeType.dark),
              charged: <MetaMove>[_m('ICE_BEAM', PokeType.ice)],
              bestMatchups: const <String>[],
              worstMatchups: const <String>[],
            ),
          ],
        },
      );
      expect(
        <String>[
          for (final m in defaultMoveset(_tortank, MetaLeague.master, meta, _moves))
            m.id,
        ],
        <String>['BITE', 'ICE_BEAM'],
      );
    });

    test('sinon : immédiate la plus forte, deux chargées les plus rentables',
        () {
      final meta = MetaSnapshot(
        updated: '2026-11-30',
        leagues: const <MetaLeague, List<MetaEntry>>{},
      );
      // Pistolet à O : (3 × 1,2 + 3) / 1 = 6,6 ; Morsure : (4 + 2) / 1 = 6.
      // Hydroblast : 80 × 1,2 / 40 = 2,4 ; Surf : 65 × 1,2 / 40 = 1,95 ;
      // Laser Glace : 90 / 55 ≈ 1,64.
      expect(
        <String>[
          for (final m in defaultMoveset(_tortank, MetaLeague.master, meta, _moves))
            m.id,
        ],
        <String>['WATER_GUN', 'HYDRO_CANNON', 'SURF'],
      );
    });
  });

  test('matchs estimés contre le top de la ligue', () {
    // Une seule immédiate et aucune chargée : pas de duel, les types
    // décident.
    const onlyFast = Species(
      dex: 9,
      nameFr: 'Tortank',
      base: BaseStats(171, 207, 188),
      types: <PokeType>[PokeType.water],
      fastMoves: <String>['WATER_GUN'],
    );
    final meta = MetaSnapshot(
      updated: '2026-11-30',
      leagues: <MetaLeague, List<MetaEntry>>{
        MetaLeague.master: <MetaEntry>[
          _opp(1, 'Feunard', PokeType.fire),
          _opp(2, 'Ptéra', PokeType.grass),
          _opp(3, 'Ronflex', PokeType.normal),
        ],
      },
    );
    final e = estimateMatchups(
      onlyFast,
      MetaLeague.master,
      meta,
      _moves,
      SpeciesRepository(const <Species>[onlyFast]),
    );
    expect(<String>[for (final o in e.beats) o.name], <String>['Feunard']);
    expect(<String>[for (final o in e.losesTo) o.name], <String>['Ptéra']);
    expect(e.moves.single.id, 'WATER_GUN');
    expect(
      estimateMatchups(
        onlyFast,
        MetaLeague.master,
        meta,
        _moves,
        SpeciesRepository(const <Species>[onlyFast]),
        top: 1,
      ).losesTo,
      isEmpty,
    );
  });
}
