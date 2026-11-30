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
  bool get shadow => name.endsWith(' (Obscur)');
}

/// Les [count] Pokémon les mieux classés de [types] dans [board], dans tout
/// le classement PvPoke (`MetaSnapshot.order`, sinon le top de la ligue).
///
/// Un type : les Pokémon qui l'ont (simple ou double type) ; deux types :
/// exactement ces deux, dans n'importe quel ordre. Une espèce n'apparaît
/// qu'une fois, sous sa forme la mieux classée (normale ou obscure) ; les
/// méga et les noms absents de `species.json` sont ignorés.
List<TypeLeader> typeLeaders(
  MetaSnapshot meta,
  SpeciesRepository repository,
  List<PokeType> types,
  MetaLeague board, {
  int count = 5,
}) {
  if (types.isEmpty) return const <TypeLeader>[];
  final wanted = types.toSet();
  bool matches(Species s) => wanted.length == 1
      ? s.types.contains(types.first)
      : s.types.length == 2 && s.types.toSet().containsAll(wanted);
  final entries = meta.leagues[board] ?? const <MetaEntry>[];
  final lookups = <String, String?>{for (final e in entries) e.name: e.species};
  final names = meta.order[board.key] ?? <String>[for (final e in entries) e.name];
  final seen = <String>{};
  final out = <TypeLeader>[];
  for (var i = 0; i < names.length && out.length < count; i++) {
    final name = names[i];
    final species = repository.exact(
      lookups[name] ?? name.replaceFirst(' (Obscur)', ''),
    );
    if (species == null || species.isMega || !matches(species)) continue;
    if (!seen.add(species.nameFr)) continue;
    out.add(TypeLeader(name: name, species: species, rank: i + 1));
  }
  return out;
}
