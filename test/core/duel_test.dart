import 'package:flutter_test/flutter_test.dart';
import 'package:ivhelper/core/duel.dart';
import 'package:ivhelper/core/league.dart';
import 'package:ivhelper/core/meta.dart';
import 'package:ivhelper/core/moves.dart';
import 'package:ivhelper/core/poke_type.dart';
import 'package:ivhelper/core/rank_table.dart';
import 'package:ivhelper/core/species_repository.dart';
import 'package:ivhelper/core/stats.dart';

Move _fast(PokeType type, int power, int gain, int turns, {String? id}) =>
    Move(
      id: id ?? 'F_${type.id}_$power',
      nameFr: 'Immédiate',
      type: type,
      isFast: true,
      power: power,
      energyGain: gain,
      turns: turns,
    );

Move _charged(PokeType type, int power, int energy, {String? id}) => Move(
      id: id ?? 'C_${type.id}_$power',
      nameFr: 'Chargée',
      type: type,
      isFast: false,
      power: power,
      energy: energy,
    );

Fighter _fighter(
  PokeType type,
  Move fast,
  List<Move> charged, {
  double atk = 120,
  double def = 120,
  int hp = 150,
}) =>
    Fighter(
      types: <PokeType>[type],
      atk: atk,
      def: def,
      hp: hp,
      fast: fast,
      charged: charged,
    );

void main() {
  test('dégâts PvP : stats, bonus de même type, efficacité', () {
    // ⌊20 × 1,2 (même type) × 120/100 × 1,6 × 0,5 × 1,3⌋ + 1 = 30, vérifié
    // par un calcul indépendant.
    final attacker = _fighter(
      PokeType.fire,
      _fast(PokeType.fire, 20, 20, 5),
      <Move>[_charged(PokeType.fire, 90, 50)],
      atk: 120,
    );
    final defender = _fighter(
      PokeType.grass,
      _fast(PokeType.grass, 5, 5, 1),
      <Move>[_charged(PokeType.grass, 90, 50)],
      def: 100,
    );
    expect(pvpDamage(attacker.fast, attacker, defender), 30);
  });

  test('stats d\'un Pokémon réel, forme obscure comprise', () {
    const base = BaseStats(176, 155, 186);
    final fast = _fast(PokeType.fire, 20, 20, 5);
    final charged = <Move>[_charged(PokeType.flying, 130, 55)];
    final f = Fighter.of(
      base: base,
      iv: const Iv(15, 15, 15),
      level: 50,
      types: const <PokeType>[PokeType.fire, PokeType.flying],
      fast: fast,
      charged: charged,
    )!;
    expect(f.atk, closeTo(160.4973044991492, 1e-9));
    expect(f.def, closeTo(142.85100400447834, 1e-9));
    expect(f.hp, 168);
    final shadow = Fighter.of(
      base: base,
      iv: const Iv(15, 15, 15),
      level: 50,
      types: const <PokeType>[PokeType.fire, PokeType.flying],
      fast: fast,
      charged: charged,
      shadow: true,
    )!;
    expect(shadow.atk, closeTo(192.59676539897904, 1e-6));
    expect(shadow.def, closeTo(119.04250000387519, 1e-6));
    expect(shadow.hp, 168);
    // Sans énergie connue pour l'immédiate, ou sans chargée : pas de duel.
    expect(
      Fighter.of(
        base: base,
        iv: const Iv(15, 15, 15),
        level: 50,
        types: const <PokeType>[PokeType.fire],
        fast: Move(
          id: 'X',
          nameFr: 'X',
          type: PokeType.fire,
          isFast: true,
          power: 10,
        ),
        charged: charged,
      ),
      isNull,
    );
    expect(
      Fighter.of(
        base: base,
        iv: const Iv(15, 15, 15),
        level: 50,
        types: const <PokeType>[PokeType.fire],
        fast: fast,
        charged: const <Move>[],
      ),
      isNull,
    );
  });

  test('miroir : match nul, quels que soient les boucliers', () {
    final f = _fighter(
      PokeType.normal,
      _fast(PokeType.normal, 5, 8, 2),
      <Move>[_charged(PokeType.normal, 70, 40)],
    );
    for (final shields in <int>[0, 1, 2]) {
      expect(duel(f, f, shields: shields), DuelOutcome.draw);
    }
    expect(beats(f, f), isFalse);
  });

  test('une attaque immédiate qui charge plus vite gagne le duel', () {
    final charged = <Move>[_charged(PokeType.normal, 100, 50)];
    final quick = _fighter(
      PokeType.normal,
      _fast(PokeType.normal, 3, 10, 1),
      charged,
    );
    final slow = _fighter(
      PokeType.normal,
      _fast(PokeType.normal, 3, 3, 1),
      charged,
    );
    for (final shields in <int>[0, 1, 2]) {
      expect(duel(quick, slow, shields: shields), DuelOutcome.win);
      expect(duel(slow, quick, shields: shields), DuelOutcome.loss);
    }
    expect(beats(quick, slow), isTrue);
    expect(beats(slow, quick), isFalse);
  });

  test('crans de stats dans les dégâts : (4 + n) / 4, ou 4 / (4 − n)', () {
    // Attaque +2 (×1,5), défense adverse −1 (×0,8) : ⌊20 × 1,2 × 180/80 ×
    // 1,6 × 0,5 × 1,3⌋ + 1 = 57, vérifié par un port Python.
    final attacker = _fighter(
      PokeType.fire,
      _fast(PokeType.fire, 20, 20, 5),
      <Move>[_charged(PokeType.fire, 90, 50)],
      atk: 120,
    );
    final defender = _fighter(
      PokeType.grass,
      _fast(PokeType.grass, 5, 5, 1),
      <Move>[_charged(PokeType.grass, 90, 50)],
      def: 100,
    );
    expect(
      pvpDamage(
        attacker.fast,
        attacker,
        defender,
        attackStage: 2,
        defenseStage: -1,
      ),
      57,
    );
    expect(statStageMultiplier(0), 1);
    expect(statStageMultiplier(1), 1.25);
    expect(statStageMultiplier(4), 2);
    expect(statStageMultiplier(-2), closeTo(4 / 6, 1e-12));
    expect(statStageMultiplier(-4), 0.5);
  });

  group('changements de stats des attaques chargées', () {
    // Issues et notes vérifiées par un port Python indépendant du duel.
    final fast = _fast(PokeType.normal, 5, 8, 2);
    Fighter withEffect(List<StatChange> effects) => _fighter(
          PokeType.normal,
          fast,
          <Move>[
            Move(
              id: 'C_FX_${effects.length}_${effects.isEmpty ? 0 : effects.first.attack}',
              nameFr: 'Chargée',
              type: PokeType.normal,
              isFast: false,
              power: 70,
              energy: 40,
              effects: effects,
            ),
          ],
        );
    final plain = withEffect(const <StatChange>[]);

    test('ton attaque +1 à chaque lancer : gagne le miroir à 2 boucliers', () {
      final buff = withEffect(const <StatChange>[
        StatChange(target: StatTarget.self, attack: 1),
      ]);
      expect(duelResult(buff, plain, shields: 0).outcome, DuelOutcome.draw);
      final r = duelResult(buff, plain, shields: 2);
      expect(r.outcome, DuelOutcome.win);
      expect(r.rating, 610);
    });

    test('défense adverse −1 : même effet ici', () {
      final debuff = withEffect(const <StatChange>[
        StatChange(target: StatTarget.opponent, defense: -1),
      ]);
      final r = duelResult(debuff, plain, shields: 2);
      expect(r.outcome, DuelOutcome.win);
      expect(r.rating, 610);
    });

    test('ton attaque et ta défense −1 (comme Close Combat) : perd le miroir',
        () {
      final selfDebuff = withEffect(const <StatChange>[
        StatChange(target: StatTarget.self, attack: -1, defense: -1),
      ]);
      expect(
        <int>[
          for (final s in <int>[0, 1, 2])
            duelResult(selfDebuff, plain, shields: s).rating,
        ],
        <int>[463, 323, 313],
      );
      expect(beats(plain, selfDebuff), isTrue);
    });

    test('attaque qui baisse ses propres stats : gardée pour achever, sinon '
        'l\'autre chargée d\'abord', () {
      final both = _fighter(PokeType.normal, fast, const <Move>[
        Move(
          id: 'SUPERPOWER_LIKE',
          nameFr: 'Surpuissance',
          type: PokeType.normal,
          isFast: false,
          power: 90,
          energy: 35,
          effects: <StatChange>[
            StatChange(target: StatTarget.self, attack: -1, defense: -1),
          ],
        ),
        Move(
          id: 'CLEAN',
          nameFr: 'Plaquage',
          type: PokeType.normal,
          isFast: false,
          power: 70,
          energy: 45,
        ),
      ]);
      // Port Python : 500, 387, 457 (en la lançant dès que possible : 637,
      // 363, 333).
      expect(
        <int>[
          for (final s in <int>[0, 1, 2])
            duelResult(both, plain, shields: s).rating,
        ],
        <int>[500, 387, 457],
      );
    });

    test('effet aléatoire : ignoré, comme dans les simulations de PvPoke', () {
      final lucky = withEffect(const <StatChange>[
        StatChange(target: StatTarget.self, attack: 1, chance: 0.5),
      ]);
      for (final s in <int>[0, 1, 2]) {
        expect(duelResult(lucky, plain, shields: s).outcome, DuelOutcome.draw);
      }
    });
  });

  test('note du duel de 0 à 1000 selon les PV restants (comme PvPoke)', () {
    // Valeurs vérifiées par un port Python indépendant du duel.
    final charged = <Move>[_charged(PokeType.normal, 100, 50)];
    final quick = _fighter(
      PokeType.normal,
      _fast(PokeType.normal, 3, 10, 1),
      charged,
    );
    final slow = _fighter(
      PokeType.normal,
      _fast(PokeType.normal, 3, 3, 1),
      charged,
    );
    expect(
      <int>[
        for (final s in <int>[0, 1, 2]) duelResult(quick, slow, shields: s).rating,
      ],
      <int>[890, 827, 777],
    );
    expect(
      <int>[
        for (final s in <int>[0, 1, 2]) duelResult(slow, quick, shields: s).rating,
      ],
      <int>[110, 173, 223],
    );
    expect(duelResult(quick, slow, shields: 0).outcome, DuelOutcome.win);
    // Miroir : K.O. en même temps, 500.
    expect(duelResult(slow, slow).rating, 500);

    final m = matchup(quick, slow);
    expect(m.wins, 3);
    expect(m.beats, isTrue);
    expect(m.rating, closeTo(831.333, 0.001));
    expect(matchup(slow, quick).wins, 0);
    expect(matchup(slow, quick).beats, isFalse);
  });

  test('l\'avantage de type ne suffit pas avec des attaques trop faibles', () {
    final water = _fighter(
      PokeType.water,
      _fast(PokeType.water, 1, 1, 2),
      <Move>[_charged(PokeType.water, 50, 100)],
    );
    final fire = _fighter(
      PokeType.fire,
      _fast(PokeType.fire, 12, 8, 1),
      <Move>[_charged(PokeType.fire, 60, 40)],
    );
    expect(beats(water, fire), isFalse);
    expect(beats(fire, water), isTrue);
  });

  test('adversaire de la méta : rang 1 d\'IV de la ligue, niveau 50 au plus',
      () {
    final species = Species(
      dex: 663,
      nameFr: 'Flambusard',
      base: BaseStats(176, 155, 186),
      types: const <PokeType>[PokeType.fire, PokeType.flying],
    );
    final repo = SpeciesRepository(<Species>[species]);
    final moves = MoveBook(<Move>[
      _fast(PokeType.fire, 20, 20, 5, id: 'INCINERATE'),
      _charged(PokeType.flying, 130, 55, id: 'BRAVE_BIRD'),
    ]);
    MetaEntry entry({String fastId = 'INCINERATE', bool shadow = false}) =>
        MetaEntry(
          rank: 1,
          name: 'Flambusard',
          species: 'Flambusard',
          shadow: shadow,
          types: const <PokeType>[PokeType.fire, PokeType.flying],
          score: 90,
          fast: MetaMove(id: fastId, nameFr: 'Calcination', type: PokeType.fire),
          charged: const <MetaMove>[
            MetaMove(id: 'BRAVE_BIRD', nameFr: 'Rapace', type: PokeType.flying),
          ],
          bestMatchups: const <String>[],
          worstMatchups: const <String>[],
        );
    final f = metaFighter(entry(), League.great, repo, moves)!;
    final best = buildRankTable(species.base, cpCap: 1500, maxLevel: 50)
        .entries
        .first;
    expect(f.hp, computeHp(species.base, best.iv, best.level));
    expect(f.fast.id, 'INCINERATE');
    expect(f.charged.single.id, 'BRAVE_BIRD');
    // Attaque inconnue : pas de duel possible.
    expect(metaFighter(entry(fastId: 'X'), League.great, repo, moves), isNull);
    // Master : 15/15/15 au niveau 50.
    final master = metaFighter(entry(), League.master, repo, moves)!;
    expect(master.hp, computeHp(species.base, const Iv(15, 15, 15), 50));
  });

  test('attaque « + » d\'un super-méga : dégâts ×1,3 (comme PvPoke)', () {
    final plus = Move(
      id: 'PSYBEAM_PLUS',
      nameFr: 'Rafale Psy +',
      type: PokeType.psychic,
      isFast: false,
      power: 60,
      energy: 45,
      megaBonus: true,
    );
    final plain = Move(
      id: 'PSYBEAM',
      nameFr: 'Rafale Psy',
      type: PokeType.psychic,
      isFast: false,
      power: 60,
      energy: 45,
    );
    Fighter f(List<PokeType> types) => Fighter(
          types: types,
          atk: 100,
          def: 100,
          hp: 150,
          fast: _fast(PokeType.normal, 3, 3, 1),
          charged: <Move>[plus],
        );
    final malamar = f(const <PokeType>[PokeType.dark, PokeType.psychic]);
    final target = f(const <PokeType>[PokeType.normal]);
    // ⌊60 × 1,2 × 1,3 × 0,5 × 1,3⌋ + 1 = 61 ; sans le bonus : 47 (calcul
    // indépendant).
    expect(pvpDamage(plus, malamar, target), 61);
    expect(pvpDamage(plain, malamar, target), 47);
  });

  test('dégâts de base affichés : même type ×1,2, attaque « + » ×1,3', () {
    const types = <PokeType>[PokeType.dark, PokeType.psychic];
    final plus = Move(
      id: 'PSYBEAM_PLUS',
      nameFr: 'Rafale Psy +',
      type: PokeType.psychic,
      isFast: false,
      power: 60,
      energy: 45,
      megaBonus: true,
    );
    expect(moveDamage(plus, types), closeTo(93.6, 0.01));
    expect(
      moveDamage(
        Move(
          id: 'FOUL_PLAY',
          nameFr: 'Tricherie',
          type: PokeType.dark,
          isFast: false,
          power: 65,
          energy: 40,
        ),
        types,
      ),
      closeTo(78, 0.01),
    );
    expect(
      moveDamage(
        Move(
          id: 'SUPER_POWER',
          nameFr: 'Surpuissance',
          type: PokeType.fighting,
          isFast: false,
          power: 85,
          energy: 40,
        ),
        types,
      ),
      85,
    );
  });
}
