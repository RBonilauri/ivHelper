import 'collection.dart';

/// Ressemblance entre un Pokémon à enregistrer et une entrée existante.
enum DuplicateKind {
  /// Tous les champs identiques.
  same,

  /// Le nouveau remplit des champs que l'entrée laisse vides.
  richer,

  /// L'entrée a des champs que le nouveau laisse vides.
  poorer,
}

/// Entrée de la collection qui ressemble au Pokémon à enregistrer.
class DuplicateMatch {
  /// Crée une ressemblance.
  const DuplicateMatch(this.entry, this.kind, this.details);

  /// Entrée existante.
  final CollectionEntry entry;

  /// Genre de ressemblance.
  final DuplicateKind kind;

  /// Champs en plus ([DuplicateKind.richer]) ou en moins
  /// ([DuplicateKind.poorer]), en français.
  final List<String> details;
}

/// Entrée de [entries] qui ressemble à [draft], ou `null`.
DuplicateMatch? findDuplicate(
  Iterable<CollectionEntry> entries,
  CollectionEntry draft,
) =>
    null;
