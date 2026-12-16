import 'package:flutter_test/flutter_test.dart';
import 'package:ivhelper/core/best_team.dart';
import 'package:ivhelper/core/collection.dart';
import 'package:ivhelper/core/duel.dart';
import 'package:ivhelper/core/meta.dart';
import 'package:ivhelper/core/moves.dart';
import 'package:ivhelper/core/poke_type.dart';
import 'package:ivhelper/core/roles.dart';
import 'package:ivhelper/core/species_repository.dart';
import 'package:ivhelper/core/stats.dart';

MetaMove _m(PokeType t) => MetaMove(id: t.id, nameFr: t.nameFr, type: t);

MetaEntry _opp(int rank, String name, List<PokeType> types, List<PokeType> moves) =>
    MetaEntry(
      rank: rank,
      name: name,
      species: name,
      shadow: false,
      types: types,
      score: 90,
      fast: _m(moves.first),
      charged: <MetaMove>[for (final t in moves.skip(1)) _m(t)],
      bestMatchups: const <String>[],
      worstMatchups: const <String>[],
    );

final List<MetaEntry> _meta = <MetaEntry>[
  _opp(1, 'Feunard', <PokeType>[PokeType.fire], <PokeType>[PokeType.fire]),
  _opp(2, 'Ptéra', <PokeType>[PokeType.grass], <PokeType>[PokeType.grass]),
  _opp(3, 'Corvaillus', <PokeType>[PokeType.steel, PokeType.flying],
      <PokeType>[PokeType.flying, PokeType.steel]),
];

TeamCandidate _c(
  String id,
  String species,
  PokeType type, {
  double? score,
  int ivRank = 1,
  List<String> beats = const <String>[],
  List<String> losesTo = const <String>[],
}) =>
    TeamCandidate(
      id: id,
      species: species,
      shadow: false,
      types: <PokeType>[type],
      moveTypes: <PokeType>[type],
      metaScore: score,
      ivRank: ivRank,
      beats: beats,
      losesTo: losesTo,
    );

void main() {
  test('contrer : PvPoke d\'abord, sinon super efficace sans le subir', () {
    final water = _c('a', 'Aligatueur', PokeType.water);
    expect(counters(water, _meta[0]), isTrue); // Eau contre Feu
    expect(counters(water, _meta[1]), isFalse); // Eau contre Plante
    final fire = _c('b', 'Simiabraz', PokeType.fire);
    expect(counters(fire, _meta[2]), isTrue); // Feu ×1,6 sur Acier/Vol
    // Les résultats PvPoke l'emportent sur les types.
    final grass = _c('d', 'Florizarre', PokeType.grass, beats: <String>['Feunard']);
    expect(counters(grass, _meta[0]), isTrue);
    final fireLoses = _c('b', 'Simiabraz', PokeType.fire, losesTo: <String>['Ptéra']);
    expect(counters(fireLoses, _meta[1]), isFalse);
  });

  test('meilleure équipe : couverture pondérée, puis note méta', () {
    final teams = bestTeams(
      <TeamCandidate>[
        _c('a', 'Aligatueur', PokeType.water, score: 90),
        _c('b', 'Simiabraz', PokeType.fire, score: 80),
        _c('c', 'Élekable', PokeType.electric, score: 70),
        _c('d', 'Florizarre', PokeType.grass, score: 40),
        _c('e', 'Tortank', PokeType.water, score: 50),
      ],
      _meta,
    );
    expect(teams, hasLength(3));
    final best = teams.first;
    expect(<String>[for (final m in best.members) m.id], <String>['a', 'b', 'c']);
    expect(best.coverage, 1.0);
    expect(best.covered, 3);
    expect(best.total, 3);
    expect(best.threats, isEmpty);
    // Les propositions suivantes ne sont jamais meilleures.
    expect(teams[1].coverage, lessThanOrEqualTo(best.coverage));
  });

  test('solidité : adversaires battus par au moins deux membres', () {
    final teams = bestTeams(
      <TeamCandidate>[
        _c('a', 'Aligatueur', PokeType.water, score: 90),
        _c('b', 'Simiabraz', PokeType.fire, score: 80),
        _c('c', 'Élekable', PokeType.electric, score: 70),
      ],
      _meta,
    );
    // Corvaillus : battu par Simiabraz et par Élekable.
    expect(teams.single.doubled, 1);
  });

  test('marge : une victoire large vaut plus qu\'une victoire de justesse', () {
    final charged = <Move>[
      const Move(
        id: 'BODY',
        nameFr: 'Plaquage',
        type: PokeType.normal,
        isFast: false,
        power: 100,
        energy: 50,
      ),
    ];
    Fighter fighter(int gain, {int hp = 150}) => Fighter(
          types: const <PokeType>[PokeType.normal],
          atk: 120,
          def: 120,
          hp: hp,
          fast: Move(
            id: 'TACKLE_$gain',
            nameFr: 'Charge',
            type: PokeType.normal,
            isFast: true,
            power: 3,
            energyGain: gain,
            turns: 1,
          ),
          charged: charged,
        );
    TeamCandidate member(
      String id,
      String species,
      Fighter f, {
      int ivRank = 1,
    }) =>
        TeamCandidate(
          id: id,
          species: species,
          shadow: false,
          types: const <PokeType>[PokeType.normal],
          moveTypes: const <PokeType>[PokeType.normal],
          ivRank: ivRank,
          fighter: f,
        );
    // Notes vérifiées par un port Python du duel : 831,3 (large), 658
    // (de justesse), 479 (perd).
    final big = member('big', 'Ronflex', fighter(10));
    final narrow = member('narrow', 'Leveinard', fighter(5));
    final l1 = member('l1', 'Rattatac', fighter(3, hp: 140));
    // Moins bon rang d'IV : départage les égalités avec l1.
    final l2 = member('l2', 'Miaouss', fighter(3, hp: 140), ivRank: 2);
    final teams = bestTeams(
      <TeamCandidate>[big, narrow, l1, l2],
      <MetaEntry>[_meta[0]],
      opponentFighters: <Fighter?>[fighter(3)],
      count: 100,
    );
    List<String> ids(TeamProposal t) =>
        <String>[for (final m in t.members) m.id];
    final withBig = teams.indexWhere((t) => ids(t).join() == 'bigl1l2');
    final withNarrow = teams.indexWhere((t) => ids(t).join() == 'narrowl1l2');
    expect(teams[withBig].coverage, 1.0);
    expect(teams[withNarrow].coverage, 1.0);
    expect(teams[withBig].margin, closeTo(0.831333, 1e-6));
    expect(teams[withNarrow].margin, closeTo(0.658, 1e-6));
    expect(withBig, lessThan(withNarrow));
    expect(ids(teams.first), <String>['big', 'narrow', 'l1']);
  });

  test('faiblesse partagée par deux membres face aux attaques du top', () {
    final teams = bestTeams(
      <TeamCandidate>[
        _c('a', 'Aligatueur', PokeType.water, score: 90),
        _c('b', 'Simiabraz', PokeType.fire, score: 80),
        _c('e', 'Tortank', PokeType.water, score: 90),
      ],
      _meta,
    );
    // Deux Eau : faibles à Plante (Ptéra en a) et à Électrik (personne).
    expect(teams.single.sharedWeaknesses, <PokeType>[PokeType.grass]);
  });

  test('faiblesse partagée : l\'équipe passe derrière une équipe sans', () {
    List<String> ids(TeamProposal t) =>
        <String>[for (final m in t.members) m.id];
    final teams = bestTeams(
      <TeamCandidate>[
        _c('a', 'Aligatueur', PokeType.water, score: 80),
        _c('b', 'Simiabraz', PokeType.fire, score: 80),
        _c('c', 'Élekable', PokeType.electric, score: 80),
        _c('e', 'Tortank', PokeType.water, score: 80),
      ],
      _meta,
      count: 10,
    );
    // a, b, e : même couverture que a, b, c et plus de solidité (Feunard
    // battu deux fois), mais deux membres faibles à Plante.
    final abc = teams.indexWhere((t) => ids(t).join() == 'abc');
    final abe = teams.indexWhere((t) => ids(t).join() == 'abe');
    expect(teams[abe].coverage, teams[abc].coverage);
    expect(abc, lessThan(abe));
    expect(teams[abc].sharedWeaknesses, isEmpty);
  });

  test('rôles : ouvreur, relais et finisseur placés, et comptés dans la note',
      () {
    TeamCandidate withRoles(
      String id,
      String species,
      PokeType type,
      List<num> roles,
    ) =>
        TeamCandidate(
          id: id,
          species: species,
          shadow: false,
          types: <PokeType>[type],
          moveTypes: <PokeType>[type],
          metaScore: 80,
          ivRank: 1,
          roles: RoleScores.fromJson(roles),
        );
    List<String> ids(TeamProposal t) =>
        <String>[for (final m in t.members) m.id];
    final teams = bestTeams(
      <TeamCandidate>[
        // Même couverture et même force ; a et e ne diffèrent que par leurs
        // rôles (e : mauvais partout).
        withRoles('a', 'Aligatueur', PokeType.water, <num>[50, 95, 60, 0, 0, 0]),
        withRoles('b', 'Simiabraz', PokeType.fire, <num>[92, 40, 50, 0, 0, 0]),
        withRoles('c', 'Élekable', PokeType.electric, <num>[40, 50, 90, 0, 0, 0]),
        withRoles('e', 'Tortank', PokeType.water, <num>[10, 10, 10, 0, 0, 0]),
      ],
      _meta,
      count: 10,
    );
    final abc = teams.firstWhere((t) => ids(t).join() == 'abc');
    final bce = teams.firstWhere((t) => ids(t).join() == 'bce');
    expect(abc.coverage, bce.coverage);
    expect(teams.indexOf(abc), lessThan(teams.indexOf(bce)));
    // b ouvreur, c relais, a finisseur.
    expect(
      <String>[for (final m in abc.positions) m.id],
      <String>['b', 'c', 'a'],
    );
    expect(abc.roles.fit, closeTo((92 + 90 + 95) / 300, 1e-9));
  });

  test('une équipe forte qui couvre moins passe devant une faible qui couvre '
      'tout', () {
    List<String> ids(TeamProposal t) =>
        <String>[for (final m in t.members) m.id];
    final teams = bestTeams(
      <TeamCandidate>[
        _c('w1', 'Aligatueur', PokeType.water, score: 5),
        _c('w2', 'Simiabraz', PokeType.fire, score: 5),
        _c('w3', 'Élekable', PokeType.electric, score: 5),
        _c('s1', 'Dracaufeu', PokeType.fire, score: 100),
        _c('s2', 'Électhor', PokeType.electric, score: 100),
        _c('s3', 'Ronflex', PokeType.normal, score: 100),
      ],
      _meta,
      count: 100,
    );
    final weak = teams.indexWhere((t) => ids(t).join() == 'w1w2w3');
    final strong = teams.indexWhere((t) => ids(t).join() == 's1s2s3');
    // Faible : 100 % de couverture ; forte : 60 %, mais des stars.
    expect(teams[weak].coverage, 1.0);
    expect(teams[strong].coverage, closeTo(0.6, 1e-9));
    expect(strong, lessThan(weak));
    // La meilleure mêle couverture complète et membres forts.
    expect(ids(teams.first), <String>['w1', 's1', 's2']);
  });

  test('menaces : adversaires non couverts, du haut de la méta d\'abord', () {
    final teams = bestTeams(
      <TeamCandidate>[
        _c('d', 'Florizarre', PokeType.grass),
        _c('f', 'Grodoudou', PokeType.normal),
        _c('g', 'Ronflex', PokeType.normal),
      ],
      _meta,
    );
    expect(teams.single.covered, 0);
    expect(teams.single.coverage, 0);
    expect(teams.single.threats, <String>['Feunard', 'Ptéra', 'Corvaillus']);
  });

  test('pondération : le haut de la méta compte davantage', () {
    // Seul Feunard (n° 1) est couvert : poids 2 sur 2 + 5/3 + 4/3 = 5.
    final teams = bestTeams(
      <TeamCandidate>[
        _c('a', 'Aligatueur', PokeType.water),
        _c('f', 'Grodoudou', PokeType.normal),
        _c('g', 'Ronflex', PokeType.normal),
      ],
      _meta,
    );
    expect(teams.single.coverage, closeTo(0.4, 1e-9));
  });

  test('espèces différentes ; un doublon garde son meilleur rang d\'IV', () {
    final teams = bestTeams(
      <TeamCandidate>[
        _c('a1', 'Aligatueur', PokeType.water, ivRank: 40),
        _c('a2', 'Aligatueur', PokeType.water, ivRank: 3),
        _c('b', 'Simiabraz', PokeType.fire),
        _c('c', 'Élekable', PokeType.electric),
      ],
      _meta,
    );
    expect(teams, hasLength(1));
    expect(<String>[for (final m in teams.single.members) m.id], <String>['a2', 'b', 'c']);
    // Moins de trois espèces : pas d'équipe.
    expect(
      bestTeams(<TeamCandidate>[
        _c('a1', 'Aligatueur', PokeType.water),
        _c('a2', 'Aligatueur', PokeType.water),
        _c('b', 'Simiabraz', PokeType.fire),
      ], _meta),
      isEmpty,
    );
  });

  test('contrer : les matchs PvPoke de l\'adversaire comptent aussi', () {
    final normal = TeamCandidate(
      id: 'x',
      species: 'Ronflex',
      metaName: 'Ronflex',
      shadow: false,
      types: const <PokeType>[PokeType.normal],
      moveTypes: const <PokeType>[PokeType.normal],
      ivRank: 1,
    );
    final scared = MetaEntry(
      rank: 1,
      name: 'Feunard',
      species: 'Feunard',
      shadow: false,
      types: const <PokeType>[PokeType.fire],
      score: 90,
      fast: _m(PokeType.fire),
      charged: const <MetaMove>[],
      bestMatchups: const <String>[],
      worstMatchups: const <String>['Ronflex'],
    );
    expect(counters(normal, scared), isTrue);
  });

  group('candidats de la collection', () {
    const bubble =
        Move(id: 'BUBBLE', nameFr: 'Écume', type: PokeType.water, isFast: true);
    const ember =
        Move(id: 'EMBER', nameFr: 'Flammèche', type: PokeType.fire, isFast: true);
    CollectionRow row(
      String id,
      String name,
      League league, {
      int rank = 5,
      ShadowState shadow = ShadowState.none,
      List<Move> recorded = const <Move>[],
      List<Move> learnable = const <Move>[],
    }) =>
        CollectionRow(
          entry: CollectionEntry(
            id: id,
            speciesName: name,
            iv: const Iv(0, 15, 15),
            maxLevel: 50,
            league: league,
            rank: rank,
            percent: 99,
            cp: 1490,
            level: 30,
            shadow: shadow,
          ),
          species: Species(
            dex: 1,
            nameFr: name,
            base: const BaseStats(100, 100, 100),
            types: const <PokeType>[PokeType.water],
          ),
          recordedMoves: recorded,
          learnableMoves: learnable,
        );
    final meta = MetaSnapshot(
      updated: '2026-11-27',
      leagues: <MetaLeague, List<MetaEntry>>{
        MetaLeague.great: <MetaEntry>[
          MetaEntry(
            rank: 7,
            name: 'Tortank (Obscur)',
            species: 'Tortank',
            shadow: true,
            types: const <PokeType>[PokeType.water],
            score: 88,
            fast: _m(PokeType.water),
            charged: <MetaMove>[_m(PokeType.ice)],
            bestMatchups: const <String>['Feunard'],
            worstMatchups: const <String>['Ptéra'],
          ),
        ],
      },
    );

    test('seuls les Pokémon tagués dans la ligue, avec la méta', () {
      final list = teamCandidates(
        <CollectionRow>[
          row('a', 'Tortank', League.great, shadow: ShadowState.shadow, rank: 3),
          row('b', 'Tortank', League.ultra),
          row('c', 'Aligatueur', League.great, recorded: <Move>[ember]),
        ],
        League.great,
        meta,
      );
      expect(<String>[for (final c in list) c.id], <String>['a', 'c']);
      final a = list.first;
      expect(a.shadow, isTrue);
      expect(a.metaRank, 7);
      expect(a.metaScore, 88);
      expect(a.metaName, 'Tortank (Obscur)');
      expect(a.beats, <String>['Feunard']);
      expect(a.losesTo, <String>['Ptéra']);
      expect(a.ivRank, 3);
      // Sans attaque enregistrée : celles conseillées par la méta.
      expect(a.moveTypes, <PokeType>[PokeType.water, PokeType.ice]);
      // Attaques enregistrées d'abord ; espèce absente de la méta.
      final c = list.last;
      expect(c.moveTypes, <PokeType>[PokeType.fire]);
      expect(c.metaRank, isNull);
    });

    test('hors méta et sans attaque : les attaques apprenables', () {
      final list = teamCandidates(
        <CollectionRow>[
          row('d', 'Aligatueur', League.great,
              learnable: <Move>[bubble, ember]),
        ],
        League.great,
        meta,
      );
      expect(list.single.moveTypes, <PokeType>[PokeType.water, PokeType.fire]);
    });

    test('hors méta, sans attaque enregistrée : duel avec ses attaques '
        'probables', () {
      const gun = Move(
        id: 'WATER_GUN',
        nameFr: 'Pistolet à O',
        type: PokeType.water,
        isFast: true,
        power: 3,
        energyGain: 3,
        turns: 1,
      );
      const bite = Move(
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
      const crunch = Move(
        id: 'CRUNCH',
        nameFr: 'Mâchouille',
        type: PokeType.dark,
        isFast: false,
        power: 70,
        energy: 45,
      );
      const iceBeam = Move(
        id: 'ICE_BEAM',
        nameFr: 'Laser Glace',
        type: PokeType.ice,
        isFast: false,
        power: 90,
        energy: 55,
      );
      final book = MoveBook(const <Move>[gun, bite, hydro, crunch, iceBeam]);
      final list = teamCandidates(
        <CollectionRow>[
          CollectionRow(
            entry: const CollectionEntry(
              id: 'z',
              speciesName: 'Aligatueur',
              iv: Iv(0, 15, 15),
              maxLevel: 50,
              league: League.great,
              rank: 1,
              percent: 100,
              cp: 1490,
              level: 30,
              shadow: ShadowState.none,
            ),
            species: const Species(
              dex: 160,
              nameFr: 'Aligatueur',
              base: BaseStats(150, 151, 198),
              types: <PokeType>[PokeType.water],
              fastMoves: <String>['WATER_GUN', 'BITE'],
              chargedMoves: <String>['HYDRO_CANNON', 'CRUNCH', 'ICE_BEAM'],
            ),
            recordedMoves: const <Move>[],
            learnableMoves: const <Move>[gun, bite, hydro, crunch, iceBeam],
          ),
        ],
        League.great,
        meta,
        moves: book,
      );
      final c = list.single;
      // Pas toutes les attaques apprenables : l'immédiate la plus rentable
      // et les deux chargées les plus rentables, comme dans le jeu.
      expect(c.moveTypes, <PokeType>[PokeType.water, PokeType.ice]);
      expect(c.fighter, isNotNull);
      expect(c.fighter!.fast.id, 'WATER_GUN');
      expect(
        <String>[for (final m in c.fighter!.charged) m.id],
        <String>['HYDRO_CANNON', 'ICE_BEAM'],
      );
    });

    test('ligue Mini : pas de méta, pas de candidat', () {
      expect(
        teamCandidates(
          <CollectionRow>[row('a', 'Tortank', League.little)],
          League.little,
          meta,
        ),
        isEmpty,
      );
    });
  });

  group('duels estimés', () {
    Move fast(PokeType t, int power, int gain, int turns) => Move(
          id: 'F_${t.id}',
          nameFr: 'Immédiate',
          type: t,
          isFast: true,
          power: power,
          energyGain: gain,
          turns: turns,
        );
    Move charged(PokeType t, int power, int energy) => Move(
          id: 'C_${t.id}',
          nameFr: 'Chargée',
          type: t,
          isFast: false,
          power: power,
          energy: energy,
        );
    Fighter fighter(PokeType t, Move f, Move c) => Fighter(
          types: <PokeType>[t],
          atk: 120,
          def: 120,
          hp: 150,
          fast: f,
          charged: <Move>[c],
        );
    // Eau, mais une immédiate qui ne tape ni ne charge presque pas.
    final weakWater = fighter(
      PokeType.water,
      fast(PokeType.water, 1, 1, 2),
      charged(PokeType.water, 50, 100),
    );
    final fireFoe = fighter(
      PokeType.fire,
      fast(PokeType.fire, 12, 8, 1),
      charged(PokeType.fire, 60, 40),
    );

    test('le duel remplace les types quand les attaques sont connues', () {
      final c = TeamCandidate(
        id: 'a',
        species: 'Aligatueur',
        shadow: false,
        types: const <PokeType>[PokeType.water],
        moveTypes: const <PokeType>[PokeType.water],
        ivRank: 1,
        fighter: weakWater,
      );
      // Par les types : Eau contre Feu.
      expect(counters(c, _meta[0]), isTrue);
      // Par le duel : perdu.
      expect(counters(c, _meta[0], opponent: fireFoe), isFalse);
    });

    test('bestTeams prend les duels des adversaires connus', () {
      TeamCandidate cand(String id, String species, PokeType t) => TeamCandidate(
            id: id,
            species: species,
            shadow: false,
            types: <PokeType>[t],
            moveTypes: <PokeType>[t],
            ivRank: 1,
            fighter: t == PokeType.water ? weakWater : null,
          );
      final teams = bestTeams(
        <TeamCandidate>[
          cand('a', 'Aligatueur', PokeType.water),
          cand('f', 'Grodoudou', PokeType.normal),
          cand('g', 'Ronflex', PokeType.normal),
        ],
        _meta,
        opponentFighters: <Fighter?>[fireFoe, null, null],
      );
      expect(teams.single.covered, 0);
      expect(teams.single.threats.first, 'Feunard');
    });

    test('candidat : duel préparé avec ses IV, son niveau et ses attaques', () {
      final f = fast(PokeType.water, 5, 8, 2);
      final c = charged(PokeType.water, 80, 40);
      final row = CollectionRow(
        entry: CollectionEntry(
          id: 'x',
          speciesName: 'Aligatueur',
          iv: const Iv(0, 15, 15),
          maxLevel: 50,
          league: League.great,
          rank: 1,
          percent: 100,
          cp: 1490,
          level: 30,
          shadow: ShadowState.none,
        ),
        species: Species(
          dex: 160,
          nameFr: 'Aligatueur',
          base: const BaseStats(150, 151, 198),
          types: const <PokeType>[PokeType.water],
        ),
        recordedMoves: <Move>[f, c],
        learnableMoves: const <Move>[],
      );
      final list = teamCandidates(
        <CollectionRow>[row],
        League.great,
        MetaSnapshot(updated: '2026-11-27', leagues: const {}),
      );
      final fighter = list.single.fighter!;
      expect(fighter.hp, computeHp(const BaseStats(150, 151, 198), const Iv(0, 15, 15), 30));
      expect(fighter.fast.id, 'F_water');
      expect(fighter.charged.single.id, 'C_water');
    });
  });

  group('ligues méga', () {
    final fast = Move(
      id: 'EMBER',
      nameFr: 'Flammèche',
      type: PokeType.fire,
      isFast: true,
      power: 6,
      energyGain: 6,
      turns: 2,
    );
    final charged = Move(
      id: 'FLAMETHROWER',
      nameFr: 'Lance-Flammes',
      type: PokeType.fire,
      isFast: false,
      power: 90,
      energy: 50,
    );
    final dracaufeu = Species(
      dex: 6,
      nameFr: 'Dracaufeu',
      base: const BaseStats(223, 173, 186),
      types: const <PokeType>[PokeType.fire, PokeType.flying],
    );
    final megaX = Species(
      dex: 6,
      nameFr: 'Méga-Dracaufeu X',
      base: const BaseStats(273, 213, 186),
      types: const <PokeType>[PokeType.fire, PokeType.dragon],
      megaOf: 'Dracaufeu',
    );
    final megaY = Species(
      dex: 6,
      nameFr: 'Méga-Dracaufeu Y',
      base: const BaseStats(319, 212, 186),
      types: const <PokeType>[PokeType.fire, PokeType.flying],
      megaOf: 'Dracaufeu',
    );
    final repo = SpeciesRepository(<Species>[dracaufeu, megaX, megaY]);
    CollectionRow row(
      String id,
      League league, {
      List<String> megaForms = const <String>[],
    }) =>
        CollectionRow(
          entry: CollectionEntry(
            id: id,
            speciesName: 'Dracaufeu',
            iv: const Iv(0, 15, 15),
            maxLevel: 50,
            league: league,
            rank: 7,
            percent: 99,
            cp: 1490,
            level: 20,
            megaForms: megaForms,
          ),
          species: dracaufeu,
          recordedMoves: <Move>[fast, charged],
          learnableMoves: const <Move>[],
        );
    MetaEntry entry(String name, int rank) => MetaEntry(
          rank: rank,
          name: name,
          species: name,
          shadow: false,
          types: const <PokeType>[PokeType.fire],
          score: 80,
          fast: const MetaMove(id: 'EMBER', nameFr: 'Flammèche', type: PokeType.fire),
          charged: const <MetaMove>[],
          bestMatchups: const <String>[],
          worstMatchups: const <String>[],
        );
    final meta = MetaSnapshot(
      updated: '2026-11-28',
      leagues: <MetaLeague, List<MetaEntry>>{
        MetaLeague.megaGreat: <MetaEntry>[
          entry('Méga-Dracaufeu X', 3),
          entry('Dracaufeu', 9),
        ],
        MetaLeague.megaMaster: <MetaEntry>[entry('Méga-Dracaufeu X', 2)],
      },
    );

    test('forme méga cochée : stats et méta de la méga', () {
      final list = teamCandidates(
        <CollectionRow>[
          row('x', League.great, megaForms: const <String>['Méga-Dracaufeu X']),
          row('plain', League.great),
          row('ultra', League.ultra, megaForms: const <String>['Méga-Dracaufeu X']),
        ],
        League.great,
        meta,
        board: MetaLeague.megaGreat,
        repository: repo,
      );
      expect(<String>[for (final c in list) c.id], <String>['x', 'plain']);
      final x = list.first;
      expect(x.species, 'Méga-Dracaufeu X');
      expect(x.types, <PokeType>[PokeType.fire, PokeType.dragon]);
      expect(x.metaRank, 3);
      expect(x.ivRank, 7);
      // Niveau 14 (1 460 PC) : le plus haut sous 1 500 PC avec ces IV.
      expect(
        x.fighter!.hp,
        computeHp(const BaseStats(273, 213, 186), const Iv(0, 15, 15), 14),
      );
      // Sans case Méga : la forme de base.
      expect(list.last.species, 'Dracaufeu');
      expect(list.last.metaRank, 9);
    });

    test('Master méga : la méga au niveau maximal ; ligue normale : pas de méga',
        () {
      final master = teamCandidates(
        <CollectionRow>[row('x', League.master, megaForms: const <String>['Méga-Dracaufeu X'])],
        League.master,
        meta,
        board: MetaLeague.megaMaster,
        repository: repo,
      );
      expect(master.single.metaRank, 2);
      expect(
        master.single.fighter!.hp,
        computeHp(const BaseStats(273, 213, 186), const Iv(0, 15, 15), 50),
      );
      final plain = teamCandidates(
        <CollectionRow>[row('x', League.great, megaForms: const <String>['Méga-Dracaufeu X'])],
        League.great,
        meta,
        repository: repo,
      );
      expect(plain.single.species, 'Dracaufeu');
    });

    test('deux formes méga : un candidat par forme, jamais ensemble', () {
      final list = teamCandidates(
        <CollectionRow>[
          row(
            'x',
            League.master,
            megaForms: const <String>['Méga-Dracaufeu X', 'Méga-Dracaufeu Y'],
          ),
        ],
        League.master,
        meta,
        board: MetaLeague.megaMaster,
        repository: repo,
      );
      expect(
        <String>[for (final c in list) c.species],
        <String>['Méga-Dracaufeu X', 'Méga-Dracaufeu Y'],
      );
      expect(<String>[for (final c in list) c.id], <String>['x', 'x']);
      // Le même Pokémon ne peut pas être deux fois dans une équipe.
      TeamCandidate other(String id, String species) => TeamCandidate(
            id: id,
            species: species,
            shadow: false,
            types: const <PokeType>[PokeType.normal],
            moveTypes: const <PokeType>[PokeType.normal],
            ivRank: 1,
          );
      final teams = bestTeams(
        <TeamCandidate>[...list, other('a', 'Ronflex'), other('b', 'Grodoudou')],
        <MetaEntry>[entry('Méga-Dracaufeu X', 1)],
      );
      for (final t in teams) {
        final ids = <String>[for (final m in t.members) m.id];
        expect(ids.toSet(), hasLength(3), reason: ids.join(','));
      }
      expect(teams, hasLength(2));
    });
  });

  group('Pokémon imposés', () {
    List<String> ids(TeamProposal t) => <String>[for (final m in t.members) m.id];

    test('un Pokémon imposé est dans chaque équipe proposée', () {
      final cands = <TeamCandidate>[
        _c('a', 'Aligatueur', PokeType.water, score: 90),
        _c('b', 'Simiabraz', PokeType.fire, score: 80),
        _c('c', 'Élekable', PokeType.electric, score: 70),
        _c('d', 'Florizarre', PokeType.grass, score: 40),
        _c('g', 'Ronflex', PokeType.normal, score: 10),
      ];
      expect(cands.last.key, 'g|Ronflex');
      final teams = bestTeams(cands, _meta, imposed: <String>{'g|Ronflex'});
      expect(teams, hasLength(3));
      for (final t in teams) {
        expect(ids(t), contains('g'));
      }
      expect(ids(teams.first), <String>['a', 'b', 'g']);
      expect(teams.first.coverage, 1.0);
      // Une clé inconnue (Pokémon supprimé) est ignorée.
      expect(
        ids(bestTeams(cands, _meta, imposed: <String>{'zzz|Mew'}).first),
        <String>['a', 'b', 'c'],
      );
    });

    test('imposé, un doublon moins bon en IV est gardé', () {
      final teams = bestTeams(
        <TeamCandidate>[
          _c('a1', 'Aligatueur', PokeType.water, ivRank: 3),
          _c('a2', 'Aligatueur', PokeType.water, ivRank: 40),
          _c('b', 'Simiabraz', PokeType.fire),
          _c('c', 'Élekable', PokeType.electric),
        ],
        _meta,
        imposed: <String>{'a2|Aligatueur'},
      );
      expect(teams, hasLength(1));
      expect(ids(teams.single), <String>['a2', 'b', 'c']);
    });

    test('deux Pokémon imposés : le troisième est choisi autour', () {
      final teams = bestTeams(
        <TeamCandidate>[
          _c('a', 'Aligatueur', PokeType.water),
          _c('b', 'Simiabraz', PokeType.fire),
          _c('c', 'Élekable', PokeType.electric),
          _c('d', 'Florizarre', PokeType.grass),
          _c('g', 'Ronflex', PokeType.normal),
        ],
        _meta,
        imposed: <String>{'d|Florizarre', 'g|Ronflex'},
      );
      expect(teams, hasLength(3));
      for (final t in teams) {
        expect(ids(t), containsAll(<String>['d', 'g']));
      }
      // Simiabraz couvre Ptéra et Corvaillus : (5/3 + 4/3) / 5 = 0,6.
      expect(ids(teams.first), <String>['b', 'd', 'g']);
      expect(teams.first.coverage, closeTo(0.6, 1e-9));
    });

    test('imposé même s\'il ne couvre rien, parmi beaucoup de candidats', () {
      final teams = bestTeams(
        <TeamCandidate>[
          _c('a', 'Aligatueur', PokeType.water),
          _c('b', 'Simiabraz', PokeType.fire),
          _c('c', 'Élekable', PokeType.electric),
          for (var i = 0; i < 45; i++) _c('f$i', 'Normal $i', PokeType.normal),
        ],
        _meta,
        imposed: <String>{'f44|Normal 44'},
      );
      expect(teams, isNotEmpty);
      for (final t in teams) {
        expect(ids(t), contains('f44'));
      }
      expect(ids(teams.first), <String>['a', 'b', 'f44']);
    });

    test('deux imposés de la même espèce : aucune équipe', () {
      expect(
        bestTeams(
          <TeamCandidate>[
            _c('a1', 'Aligatueur', PokeType.water),
            _c('a2', 'Aligatueur', PokeType.water),
            _c('b', 'Simiabraz', PokeType.fire),
            _c('c', 'Élekable', PokeType.electric),
          ],
          _meta,
          imposed: <String>{'a1|Aligatueur', 'a2|Aligatueur'},
        ),
        isEmpty,
      );
    });
  });

  test('style défensif : moins d\'adversaires qui battent deux membres', () {
    MetaEntry neutral(int rank, String name) => _opp(
          rank,
          name,
          <PokeType>[PokeType.normal],
          <PokeType>[PokeType.normal],
        );
    final foes = <MetaEntry>[
      neutral(1, 'Un'),
      neutral(2, 'Deux'),
      neutral(3, 'Trois'),
      neutral(4, 'Quatre'),
    ];
    TeamCandidate member(String id, List<String> beats, List<String> loses) =>
        _c(id, id, PokeType.normal, beats: beats, losesTo: loses);
    final candidates = <TeamCandidate>[
      // Offensifs : battent deux adversaires, perdent contre les autres.
      member('A', <String>['Un', 'Deux'], <String>['Trois', 'Quatre']),
      member('B', <String>['Trois', 'Quatre'], <String>['Un', 'Deux']),
      member('C', <String>['Un', 'Trois'], <String>['Deux', 'Quatre']),
      // Défensifs : ne perdent contre personne, battent peu.
      member('D', <String>['Un'], const <String>[]),
      member('E', <String>['Deux'], const <String>[]),
      member('F', <String>['Trois'], const <String>[]),
    ];
    final offense = bestTeams(candidates, foes, count: 1).single;
    expect(
      <String>{for (final m in offense.members) m.id},
      <String>{'A', 'B', 'C'},
    );
    // Deux et Quatre battent chacun deux membres de A, B, C.
    expect(offense.exposed, 2);
    expect(offense.style, TeamStyle.offense);

    final defense =
        bestTeams(candidates, foes, count: 1, style: TeamStyle.defense).single;
    expect(defense.style, TeamStyle.defense);
    expect(defense.exposed, 0);
    // Un défensif au moins, jamais les trois offensifs.
    final ids = <String>{for (final m in defense.members) m.id};
    expect(ids.intersection(<String>{'D', 'E', 'F'}), isNotEmpty);
    expect(defense.coverage, 1.0);
  });

  test('exclus : l\'espèce entière disparaît, sauf si elle est imposée', () {
    final candidates = <TeamCandidate>[
      _c('a', 'Aligatueur', PokeType.water, score: 90),
      _c('a2', 'Aligatueur', PokeType.water, score: 90, ivRank: 7),
      _c('b', 'Simiabraz', PokeType.fire, score: 80),
      _c('c', 'Élekable', PokeType.electric, score: 70),
      _c('d', 'Florizarre', PokeType.grass, score: 40),
    ];
    final teams = bestTeams(
      candidates,
      _meta,
      excluded: <String>{'a|Aligatueur'},
    );
    expect(teams, hasLength(1));
    expect(
      <String>{for (final m in teams.single.members) m.species},
      <String>{'Simiabraz', 'Élekable', 'Florizarre'},
    );
    // Plus que deux espèces : rien à proposer.
    expect(
      bestTeams(
        candidates,
        _meta,
        excluded: <String>{'a|Aligatueur', 'b|Simiabraz'},
      ),
      isEmpty,
    );
    // Imposé et exclu à la fois : l'imposé l'emporte.
    final forced = bestTeams(
      candidates,
      _meta,
      imposed: <String>{'a|Aligatueur'},
      excluded: <String>{'a|Aligatueur'},
    );
    expect(forced, isNotEmpty);
    for (final t in forced) {
      expect(<String>[for (final m in t.members) m.id], contains('a'));
    }
  });

  test('plan de jeu : ouverture, relais sûr et fin de partie', () {
    // Notes de rôle dans l'ordre PvPoke : ouvreur, finisseur, relais, …
    RoleScores roles({double lead = 10, double closer = 10, double sw = 10}) =>
        RoleScores(<double>[lead, closer, sw, 10, 10, 10]);
    MetaEntry foe(int rank, String name, RoleScores r) => MetaEntry(
          rank: rank,
          name: name,
          species: name,
          shadow: false,
          types: const <PokeType>[PokeType.normal],
          score: 90,
          fast: _m(PokeType.normal),
          charged: <MetaMove>[_m(PokeType.normal)],
          bestMatchups: const <String>[],
          worstMatchups: const <String>[],
          roles: r,
        );
    final foes = <MetaEntry>[
      foe(1, 'Ouvreur1', roles(lead: 95)),
      foe(2, 'Ouvreur2', roles(lead: 90)),
      foe(3, 'Fin1', roles(closer: 95)),
      foe(4, 'Fin2', roles(closer: 90)),
    ];
    TeamCandidate member(String id, RoleScores r, List<String> beats) =>
        TeamCandidate(
          id: id,
          species: id,
          shadow: false,
          types: const <PokeType>[PokeType.normal],
          moveTypes: const <PokeType>[PokeType.normal],
          ivRank: 1,
          beats: beats,
          losesTo: const <String>[],
          roles: r,
        );
    final team = <TeamCandidate>[
      member('A', roles(lead: 90), <String>['Ouvreur1']),
      member('B', roles(sw: 90), <String>['Ouvreur2']),
      member('C', roles(closer: 90), <String>['Fin1', 'Fin2']),
    ];
    final p = bestTeams(team, foes, planSize: 2).single;
    expect(<String>[for (final m in p.positions) m.id], <String>['A', 'B', 'C']);
    final plan = p.plan;
    // A bat un des deux meilleurs ouvreurs ; B rattrape l'autre.
    expect(plan.leadWins, 1);
    expect(plan.leadTotal, 2);
    expect(plan.switchSaves, 1);
    expect(plan.switchNeeded, 1);
    // C bat les deux meilleurs finisseurs.
    expect(plan.closerWins, 2);
    expect(plan.closerTotal, 2);
    expect(plan.score, closeTo((0.5 + 1 + 1) / 3, 1e-9));

    // Relais qui ne rattrape rien.
    final weak = bestTeams(<TeamCandidate>[
      team[0],
      member('B', roles(sw: 90), const <String>[]),
      team[2],
    ], foes, planSize: 2)
        .single;
    expect(weak.plan.switchSaves, 0);
    expect(weak.plan.switchNeeded, 1);
  });
}
