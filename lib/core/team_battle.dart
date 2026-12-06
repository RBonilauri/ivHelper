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

/// Combat de [a] (ton équipe) contre [b].
TeamBattleResult teamBattle(
  List<BattleMember> a,
  List<BattleMember> b, {
  int shieldsA = 2,
  int shieldsB = 2,
}) =>
    const TeamBattleResult(BattleWinner.draw, <BattleStep>[]);
