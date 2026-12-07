import 'package:material_ui/material_ui.dart';

import '../core/duplicates.dart';

/// Réponse à la fenêtre de doublon.
enum DuplicateChoice {
  /// Ne rien enregistrer.
  cancel,

  /// Compléter l'entrée existante avec les infos en plus.
  update,

  /// Ajouter une nouvelle entrée malgré tout.
  saveAnyway,
}

/// Demande quoi faire quand le Pokémon [name] à enregistrer ressemble à
/// [match] : Annuler ou Enregistrer quand même, et aussi Mettre à jour s'il
/// apporte des infos que l'entrée n'a pas. Fermer la fenêtre annule.
Future<DuplicateChoice> confirmDuplicate(
  BuildContext context,
  DuplicateMatch match, {
  required String name,
}) async {
  final e = match.entry;
  final where = '${e.league.label} · rang ${e.rank} · '
      '${e.iv.atk}/${e.iv.def}/${e.iv.sta}';
  final details = match.details.join(', ');
  final (title, text) = switch (match.kind) {
    DuplicateKind.same => (
        'Déjà dans ta collection',
        'Un $name identique est déjà enregistré ($where).',
      ),
    DuplicateKind.richer => (
        'Pokémon similaire',
        'Un $name avec les mêmes IV est déjà enregistré ($where), sans : '
            '$details. « Mettre à jour » le complète.',
      ),
    DuplicateKind.poorer => (
        'Pokémon similaire',
        'Un $name avec les mêmes IV est déjà enregistré ($where), avec en '
            'plus : $details.',
      ),
  };
  final choice = await showDialog<DuplicateChoice>(
    context: context,
    builder: (context) => AlertDialog(
      key: const ValueKey<String>('duplicate-dialog'),
      icon: const Icon(Icons.content_copy_outlined),
      title: Text(title),
      content: Text(text),
      actions: <Widget>[
        TextButton(
          key: const ValueKey<String>('duplicate-cancel'),
          onPressed: () => Navigator.of(context).pop(DuplicateChoice.cancel),
          child: const Text('Annuler'),
        ),
        if (match.kind == DuplicateKind.richer)
          TextButton(
            key: const ValueKey<String>('duplicate-update'),
            onPressed: () => Navigator.of(context).pop(DuplicateChoice.update),
            child: const Text('Mettre à jour'),
          ),
        FilledButton.tonal(
          key: const ValueKey<String>('duplicate-save'),
          onPressed: () =>
              Navigator.of(context).pop(DuplicateChoice.saveAnyway),
          child: const Text('Enregistrer quand même'),
        ),
      ],
    ),
  );
  return choice ?? DuplicateChoice.cancel;
}
