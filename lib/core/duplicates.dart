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

/// Entrée de [entries] qui ressemble à [draft], ou `null`. Espèce, IV,
/// niveau max, ligue et obscur/purifié doivent être identiques ; pour les
/// autres champs (attaques, taille, chanceux, shiny, costume, formes méga),
/// un champ vide d'un côté et rempli de l'autre est une info en plus ou en
/// moins, deux valeurs différentes en font un autre Pokémon. Des infos à la
/// fois en plus et en moins : pas une ressemblance. Le favori, le rang, le
/// PC et le niveau ne comptent pas. Priorité : identique, puis plus
/// d'infos, puis moins d'infos, dans l'ordre de [entries].
DuplicateMatch? findDuplicate(
  Iterable<CollectionEntry> entries,
  CollectionEntry draft,
) {
  DuplicateMatch? richer;
  DuplicateMatch? poorer;
  for (final e in entries) {
    final m = _compare(e, draft);
    if (m == null) continue;
    switch (m.kind) {
      case DuplicateKind.same:
        return m;
      case DuplicateKind.richer:
        richer ??= m;
      case DuplicateKind.poorer:
        poorer ??= m;
    }
  }
  return richer ?? poorer;
}

/// Comparaison d'un champ : 0 pareil, 1 en plus, −1 en moins, `null`
/// différent.
int? _value<T>(T? old, T? fresh) {
  if (old == fresh) return 0;
  if (old == null) return 1;
  if (fresh == null) return -1;
  return null;
}

int? _set(Set<String> old, Set<String> fresh) {
  if (old.length == fresh.length && old.containsAll(fresh)) return 0;
  if (fresh.containsAll(old)) return 1;
  if (old.containsAll(fresh)) return -1;
  return null;
}

int? _flag(bool old, bool fresh) => old == fresh ? 0 : (fresh ? 1 : -1);

DuplicateMatch? _compare(CollectionEntry e, CollectionEntry d) {
  if (e.speciesName != d.speciesName ||
      e.iv != d.iv ||
      e.maxLevel != d.maxLevel ||
      e.league != d.league ||
      e.shadow != d.shadow) {
    return null;
  }
  Set<String> charged(CollectionEntry x) => <String>{
        if (x.chargedMove1 != null) x.chargedMove1!,
        if (x.chargedMove2 != null) x.chargedMove2!,
      };
  final fields = <(String, int?)>[
    ('attaque immédiate', _value(e.fastMove, d.fastMove)),
    ('attaque chargée', _set(charged(e), charged(d))),
    (
      'taille',
      _value(
        e.size == PokeSize.none ? null : e.size,
        d.size == PokeSize.none ? null : d.size,
      ),
    ),
    ('chanceux', _flag(e.lucky, d.lucky)),
    ('shiny', _flag(e.shiny, d.shiny)),
    ('costume', _flag(e.costume, d.costume)),
    ('forme méga', _set(e.megaForms.toSet(), d.megaForms.toSet())),
  ];
  final more = <String>[];
  final less = <String>[];
  for (final (label, cmp) in fields) {
    if (cmp == null) return null;
    if (cmp > 0) more.add(label);
    if (cmp < 0) less.add(label);
  }
  if (more.isNotEmpty && less.isNotEmpty) return null;
  if (more.isNotEmpty) {
    return DuplicateMatch(e, DuplicateKind.richer, more);
  }
  if (less.isNotEmpty) {
    return DuplicateMatch(e, DuplicateKind.poorer, less);
  }
  return DuplicateMatch(e, DuplicateKind.same, const <String>[]);
}
