import 'meta.dart';
import 'poke_type.dart';
import 'species_repository.dart';

/// Un des Pokémon les mieux classés d'un type dans une ligue.
class TypeLeader {
  /// Crée l'entrée.
  const TypeLeader({
    required this.name,
    required this.species,
    required this.rank,
  });

  /// Nom affiché par PvPoke (« Maraiste (Obscur) »).
  final String name;

  /// Espèce.
  final Species species;

  /// Rang dans tout le classement de la ligue.
  final int rank;

  /// Vrai pour la forme obscure.
  bool get shadow => false;
}

/// Les [count] Pokémon les mieux classés de [types] dans [board].
List<TypeLeader> typeLeaders(
  MetaSnapshot meta,
  SpeciesRepository repository,
  List<PokeType> types,
  MetaLeague board, {
  int count = 5,
}) =>
    const <TypeLeader>[];
