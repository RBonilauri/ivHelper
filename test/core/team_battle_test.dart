import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:ivhelper/core/duel.dart';
import 'package:ivhelper/core/moves.dart';
import 'package:ivhelper/core/poke_type.dart';

Move _fast(PokeType type, int power, int gain, int turns) => Move(
      id: 'F_${type.id}_$power',
      nameFr: 'Immédiate ${type.id}',
      type: type,
      isFast: true,
      power: power,
      energyGain: gain,
      turns: turns,
    );

Move _charged(PokeType type, int power, int energy, {String? name}) => Move(
      id: 'C_${type.id}_$power',
      nameFr: name ?? 'Chargée ${type.id}',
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
  test('un contre un : même issue et mêmes PV que le duel', () {
    final pairs = <(Fighter, Fighter)>[
      (
        _fighter(
          PokeType.fire,
          _fast(PokeType.fire, 20, 20, 5),
          <Move>[_charged(PokeType.fire, 90, 50)],
        ),
        _fighter(
          PokeType.grass,
          _fast(PokeType.grass, 5, 5, 1),
          <Move>[_charged(PokeType.grass, 60, 45)],
          hp: 170,
        ),
      ),
      (
        _fighter(
          PokeType.water,
          _fast(PokeType.water, 6, 9, 2),
          <Move>[
            _charged(PokeType.water, 50, 35),
            _charged(PokeType.ice, 90, 55),
          ],
          atk: 110,
          def: 140,
          hp: 160,
        ),
        _fighter(
          PokeType.dragon,
          _fast(PokeType.dragon, 9, 7, 2),
          <Move>[_charged(PokeType.dragon, 70, 40)],
          atk: 130,
          def: 110,
          hp: 140,
        ),
      ),
    ];
    for (final (a, b) in pairs) {
      for (final shields in const <int>[0, 1, 2]) {
        final battle = teamBattle(
          <BattleMember>[BattleMember('A', a)],
          <BattleMember>[BattleMember('B', b)],
          shieldsA: shields,
          shieldsB: shields,
        );
        final duelR = duelResult(a, b, shields: shields);
        final expected = switch (duelR.outcome) {
          DuelOutcome.win => BattleWinner.ally,
          DuelOutcome.loss => BattleWinner.enemy,
          DuelOutcome.draw => BattleWinner.draw,
        };
        expect(battle.winner, expected, reason: 'boucliers $shields');
        final end = battle.steps.last.state;
        final rating = 500 * (b.hp - math.max(0, end.hpB.single)) / b.hp +
            500 * math.max(0, end.hpA.single) / a.hp;
        expect(rating.round(), duelR.rating, reason: 'boucliers $shields');
      }
    }
  });

  test('ordre fixe : au K.O., le suivant entre avec les boucliers restants',
      () {
    // L'adversaire charge vite une attaque : le premier membre se protège
    // (seul bouclier de l'équipe), puis tombe ; le second, bien plus fort,
    // entre sans bouclier et gagne.
    final weak = _fighter(
      PokeType.normal,
      _fast(PokeType.normal, 1, 1, 1),
      <Move>[_charged(PokeType.normal, 1, 100)],
      atk: 1,
      hp: 200,
    );
    final strong = _fighter(
      PokeType.normal,
      _fast(PokeType.fighting, 20, 10, 1),
      <Move>[_charged(PokeType.fighting, 100, 35)],
      atk: 400,
      hp: 300,
    );
    final enemy = _fighter(
      PokeType.normal,
      _fast(PokeType.normal, 3, 20, 1),
      <Move>[_charged(PokeType.dark, 50, 40, name: 'Morsure')],
    );
    final battle = teamBattle(
      <BattleMember>[BattleMember('Faible', weak), BattleMember('Fort', strong)],
      <BattleMember>[BattleMember('Ennemi', enemy)],
      shieldsA: 1,
      shieldsB: 0,
    );
    expect(battle.winner, BattleWinner.ally);
    final texts = <String>[for (final s in battle.steps) s.text];
    expect(texts.first, 'Début : Faible contre Ennemi.');
    expect(
      texts,
      contains('Ennemi lance Morsure : Faible se protège.'),
    );
    final entry = battle.steps.indexWhere(
      (s) => s.text == 'Faible est K.O. Fort entre en jeu.',
    );
    expect(entry, greaterThan(0));
    final state = battle.steps[entry].state;
    expect(state.activeA, 1);
    expect(state.hpA, <int>[0, 300]);
    expect(state.shieldsA, 0);
    expect(state.energyA, 0);
    // Début : tout le monde en pleine forme, premiers membres en jeu.
    final start = battle.steps.first.state;
    expect(start.hpA, <int>[200, 300]);
    expect(start.hpB, <int>[150]);
    expect(start.activeA, 0);
    expect(start.shieldsA, 1);
    expect(start.shieldsB, 0);
    expect(texts.last, 'Fin : victoire de ton équipe.');
    expect(battle.steps.last.state.hpB, <int>[0]);
    // Les étapes avancent dans le temps (tours de 0,5 s).
    for (var i = 1; i < battle.steps.length; i++) {
      expect(battle.steps[i].turn, greaterThanOrEqualTo(battle.steps[i - 1].turn));
    }
    expect(battle.steps.last.seconds, battle.steps.last.turn / 2);
  });

  test('dégâts d\'une chargée sans bouclier, et défaite', () {
    final ally = _fighter(
      PokeType.normal,
      _fast(PokeType.normal, 1, 1, 1),
      <Move>[_charged(PokeType.normal, 1, 100)],
      atk: 1,
      hp: 100,
    );
    final enemy = _fighter(
      PokeType.normal,
      _fast(PokeType.normal, 1, 20, 1),
      <Move>[_charged(PokeType.dark, 50, 40, name: 'Morsure')],
    );
    final battle = teamBattle(
      <BattleMember>[BattleMember('Allié', ally)],
      <BattleMember>[BattleMember('Ennemi', enemy)],
      shieldsA: 0,
      shieldsB: 0,
    );
    expect(battle.winner, BattleWinner.enemy);
    // ⌊50 × 1 × 120/120 × 1 × 0,5 × 1,3⌋ + 1 = 33.
    expect(
      <String>[for (final s in battle.steps) s.text],
      contains('Ennemi lance Morsure : 33 dégâts à Allié.'),
    );
    expect(battle.steps.last.text, 'Fin : victoire adverse.');
    expect(battle.steps.last.state.hpA, <int>[0]);
  });
}
