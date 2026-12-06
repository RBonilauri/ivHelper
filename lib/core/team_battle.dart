part of 'duel.dart';

/// Membre d'une équipe pour un combat : son nom affiché et ses stats.
class BattleMember {
  /// Crée un membre.
  const BattleMember(this.name, this.fighter);

  /// Nom affiché dans le journal.
  final String name;

  /// Stats et attaques.
  final Fighter fighter;
}

/// Vainqueur d'un combat d'équipes.
enum BattleWinner {
  /// Ton équipe.
  ally,

  /// L'équipe adverse.
  enemy,

  /// Égalité.
  draw,
}

/// État des deux équipes à une étape du combat.
class BattleSnapshot {
  /// Crée un état.
  const BattleSnapshot({
    required this.hpA,
    required this.hpB,
    required this.activeA,
    required this.activeB,
    required this.energyA,
    required this.energyB,
    required this.shieldsA,
    required this.shieldsB,
  });

  /// PV de chaque membre de ton équipe (0 après un K.O.).
  final List<int> hpA;

  /// PV de chaque membre de l'équipe adverse.
  final List<int> hpB;

  /// Membre en jeu de chaque côté.
  final int activeA;
  final int activeB;

  /// Énergie du membre en jeu de chaque côté.
  final int energyA;
  final int energyB;

  /// Boucliers restants de chaque équipe.
  final int shieldsA;
  final int shieldsB;
}

/// Étape du combat rejoué : un moment marquant et l'état des équipes.
class BattleStep {
  /// Crée une étape.
  const BattleStep(this.turn, this.text, this.state);

  /// Tour du combat (un tour = 0,5 s).
  final int turn;

  /// Ce qui se passe.
  final String text;

  /// État des équipes après ce moment.
  final BattleSnapshot state;

  /// Temps écoulé, en secondes.
  double get seconds => turn / 2;
}

/// Résultat d'un combat d'équipes.
class TeamBattleResult {
  /// Crée un résultat.
  const TeamBattleResult(this.winner, this.steps);

  /// Vainqueur.
  final BattleWinner winner;

  /// Étapes, de « Début » à « Fin ».
  final List<BattleStep> steps;
}

/// Combat de [a] (ton équipe) contre [b], [shieldsA] et [shieldsB]
/// boucliers pour toute l'équipe : les premiers membres ouvrent, et quand un
/// Pokémon est K.O. le suivant entre (ordre fixe, pas de changement
/// volontaire), avec l'énergie à zéro et les boucliers restants de son
/// équipe. Chaque face-à-face suit exactement [duel] : un contre un, même
/// issue et mêmes PV. Les étapes notent chaque attaque chargée, bouclier et
/// K.O., avec l'état des deux équipes.
TeamBattleResult teamBattle(
  List<BattleMember> a,
  List<BattleMember> b, {
  int shieldsA = 2,
  int shieldsB = 2,
}) {
  assert(a.isNotEmpty && b.isNotEmpty, 'il faut un Pokémon de chaque côté');
  final hpA = <int>[for (final m in a) m.fighter.hp];
  final hpB = <int>[for (final m in b) m.fighter.hp];
  var ia = 0;
  var ib = 0;
  var sa = _Side(a.first.fighter, shieldsA);
  var sb = _Side(b.first.fighter, shieldsB);
  final steps = <BattleStep>[];
  var turn = 0;

  BattleSnapshot snapshot() {
    hpA[ia] = math.max(0, sa.hp);
    hpB[ib] = math.max(0, sb.hp);
    return BattleSnapshot(
      hpA: List<int>.unmodifiable(hpA),
      hpB: List<int>.unmodifiable(hpB),
      activeA: ia,
      activeB: ib,
      energyA: sa.energy,
      energyB: sb.energy,
      shieldsA: sa.shields,
      shieldsB: sb.shields,
    );
  }

  void log(String text) => steps.add(BattleStep(turn, text, snapshot()));

  void fire(_Side side, _Charged move, _Side target, String who, String to) {
    final shielded = target.shields > 0;
    final before = target.hp;
    _fire(side, move, target);
    final name = move.move.nameFr;
    log(
      shielded
          ? '$who lance $name : $to se protège.'
          : '$who lance $name : ${before - target.hp} dégâts à $to.',
    );
  }

  TeamBattleResult finish(BattleWinner winner) {
    log(switch (winner) {
      BattleWinner.ally => 'Fin : victoire de ton équipe.',
      BattleWinner.enemy => 'Fin : victoire adverse.',
      BattleWinner.draw => 'Fin : égalité.',
    });
    return TeamBattleResult(winner, List<BattleStep>.unmodifiable(steps));
  }

  /// K.O. éventuels : le suivant entre ; vainqueur si une équipe est vide,
  /// sinon `null`. [switched] dit si un Pokémon vient d'entrer.
  var switched = false;
  BattleWinner? faints() {
    switched = false;
    final downA = sa.hp <= 0;
    final downB = sb.hp <= 0;
    if (!downA && !downB) return null;
    final parts = <String>[];
    var outA = false;
    var outB = false;
    if (downA) {
      hpA[ia] = 0;
      parts.add('${a[ia].name} est K.O.');
      if (ia + 1 < a.length) {
        ia++;
        sa = _Side(a[ia].fighter, sa.shields);
        parts.add('${a[ia].name} entre en jeu.');
        switched = true;
      } else {
        outA = true;
      }
    }
    if (downB) {
      hpB[ib] = 0;
      parts.add('${b[ib].name} est K.O.');
      if (ib + 1 < b.length) {
        ib++;
        sb = _Side(b[ib].fighter, sb.shields);
        parts.add('${b[ib].name} entre en jeu.');
        switched = true;
      } else {
        outB = true;
      }
    }
    log(parts.join(' '));
    if (outA && outB) return BattleWinner.draw;
    if (outB) return BattleWinner.ally;
    if (outA) return BattleWinner.enemy;
    return null;
  }

  log('Début : ${a.first.name} contre ${b.first.name}.');
  // Tours depuis le dernier K.O. : au-delà de [_maxTurns], égalité, comme
  // un duel sans fin.
  var sinceFaint = 0;
  for (;; turn++) {
    if (sinceFaint++ >= _maxTurns) return finish(BattleWinner.draw);
    final whoA = a[ia].name;
    final whoB = b[ib].name;
    final atkA = sa.fighter.atk;
    final atkB = sb.fighter.atk;
    // Attaques chargées, seulement entre deux immédiates.
    final useA = sa.cooldown == 0 ? _choose(sa, sa.chargedOn(sb), sb) : null;
    final useB = sb.cooldown == 0 ? _choose(sb, sb.chargedOn(sa), sa) : null;
    if (useA != null && useB != null && atkA == atkB) {
      fire(sa, useA, sb, whoA, whoB);
      fire(sb, useB, sa, whoB, whoA);
    } else if (useA != null && (useB == null || atkA > atkB)) {
      fire(sa, useA, sb, whoA, whoB);
      if (useB != null && sb.hp > 0) fire(sb, useB, sa, whoB, whoA);
    } else if (useB != null) {
      fire(sb, useB, sa, whoB, whoA);
      if (useA != null && sa.hp > 0) fire(sa, useA, sb, whoA, whoB);
    }
    final afterCharged = faints();
    if (afterCharged != null) return finish(afterCharged);
    if (switched) {
      // Un K.O. arrête le tour, comme dans le duel.
      sinceFaint = 0;
      continue;
    }

    // Attaques immédiates : dégâts et énergie à la fin de leur durée.
    final fastA = sa.fighter.fast;
    final fastB = sb.fighter.fast;
    var damageToB = 0;
    var damageToA = 0;
    if (useA == null) {
      if (sa.cooldown == 0) sa.cooldown = fastA.turns;
      if (--sa.cooldown == 0) {
        damageToB = sa.damageOn(fastA, sb);
        sa.energy = math.min(_maxEnergy, sa.energy + fastA.energyGain);
      }
    }
    if (useB == null) {
      if (sb.cooldown == 0) sb.cooldown = fastB.turns;
      if (--sb.cooldown == 0) {
        damageToA = sb.damageOn(fastB, sa);
        sb.energy = math.min(_maxEnergy, sb.energy + fastB.energyGain);
      }
    }
    sb.hp -= damageToB;
    sa.hp -= damageToA;
    final afterFast = faints();
    if (afterFast != null) return finish(afterFast);
    if (switched) sinceFaint = 0;
  }
}
