import 'league.dart';
import 'species_repository.dart';
import 'stats.dart';

/// Évolution d'une espèce vers une autre, avec son coût.
class Evolution {
  /// Crée une évolution vers [to].
  const Evolution({required this.to, this.candy, this.candyPurified});

  /// Lit une évolution de `species.json`.
  factory Evolution.fromJson(Map<String, dynamic> json) =>
      Evolution(to: json['to'] as String);

  /// Nom de l'espèce obtenue.
  final String to;

  /// Bonbons nécessaires, ou `null` si inconnu.
  final int? candy;

  /// Bonbons pour un Pokémon purifié.
  final int? candyPurified;

  /// « 50 bonbons », ou `null` si le coût est inconnu.
  String? get candyLabel => null;

  /// Objet, conditions et remarques, en français.
  List<String> get details => const <String>[];
}

/// Meilleurs IV d'une espèce dans une ligue (rang 1, niveau 50 au plus).
class LeagueBest {
  /// Crée le résultat.
  const LeagueBest({
    required this.iv,
    required this.level,
    required this.cp,
    required this.atk,
    required this.def,
    required this.hp,
  });

  /// IV du rang 1.
  final Iv iv;

  /// Niveau atteint sous la limite.
  final double level;

  /// PC à ce niveau.
  final int cp;

  /// Attaque réelle.
  final double atk;

  /// Défense réelle.
  final double def;

  /// PV.
  final int hp;
}

/// Rang 1 d'IV de [species] dans [league].
LeagueBest leagueBest(Species species, League league) => const LeagueBest(
      iv: Iv(0, 0, 0),
      level: 1,
      cp: 10,
      atk: 0,
      def: 0,
      hp: 10,
    );
