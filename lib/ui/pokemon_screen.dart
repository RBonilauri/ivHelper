import 'package:material_ui/material_ui.dart';

import '../core/moves.dart';
import '../core/species_repository.dart';
import '../state/collection_controller.dart';
import '../state/meta_controller.dart';

/// Fiche Pokémon : stats, évolutions, ligues, attaques, défense, matchs et
/// exemplaires de la collection.
class PokemonScreen extends StatelessWidget {
  /// Crée la fiche de [species].
  const PokemonScreen({
    super.key,
    required this.species,
    required this.repository,
    required this.moves,
    this.meta,
    this.collection,
  });

  /// Espèce affichée.
  final Species species;

  /// Toutes les espèces.
  final SpeciesRepository repository;

  /// Toutes les attaques.
  final MoveBook moves;

  /// Méta PvPoke, ou `null`.
  final MetaController? meta;

  /// Collection, ou `null`.
  final CollectionController? collection;

  @override
  Widget build(BuildContext context) {
    return Scaffold(appBar: AppBar(title: Text(species.nameFr)));
  }
}
