import 'package:material_ui/material_ui.dart';

import '../core/duel.dart';
import '../core/energy_count.dart';
import '../core/move_roles.dart';
import '../core/moves.dart';
import '../core/poke_type.dart';
import 'format.dart';
import 'move_label.dart';
import 'type_badge.dart';

/// Ouvre le détail de [move] (nom affiché [label]) pour un Pokémon de
/// [types], comme PvPoke : catégorie et rôle, puissance et dégâts de base,
/// énergie (coût d'une chargée, gain d'une immédiate), rapports par énergie
/// ou par tour, durée, compteurs d'énergie avec [fast] et effets.
Future<void> showMoveDetail(
  BuildContext context, {
  required Move move,
  required String label,
  List<PokeType>? types,
  Move? fast,
}) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => MoveDetailSheet(
        move: move,
        label: label,
        types: types,
        fast: fast,
      ),
    );

/// Contenu du détail d'une attaque.
class MoveDetailSheet extends StatelessWidget {
  /// Crée le détail de [move].
  const MoveDetailSheet({
    required this.move,
    required this.label,
    super.key,
    this.types,
    this.fast,
  });

  /// Attaque détaillée.
  final Move move;

  /// Nom affiché.
  final String label;

  /// Types du Pokémon qui la lance, ou `null`.
  final List<PokeType>? types;

  /// Immédiate du Pokémon, pour les compteurs d'une chargée.
  final Move? fast;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final t = types;
    final tags = moveTags(move, t ?? const <PokeType>[]);
    final rows = <(String, String, String)>[
      ('power', 'Puissance', '${move.power}'),
      if (t != null)
        ('damage', 'Dégâts de base', formatDamage(moveDamage(move, t))),
      if (move.isFast) ...<(String, String, String)>[
        if (energyPerTurn(move) case final ept?)
          (
            'energy',
            'Énergie',
            '+${move.energyGain} par attaque · ${formatRatio(ept)} par tour',
          ),
        (
          'duration',
          'Durée',
          '${move.turns} tour${move.turns > 1 ? 's' : ''} · '
              '${formatRatio(durationSeconds(move))} s',
        ),
        if (t != null)
          if (damagePerTurn(move, t) case final dpt?)
            ('dpt', 'Dégâts par tour', formatRatio(dpt)),
      ] else ...<(String, String, String)>[
        if (move.energy > 0)
          (
            'energy',
            'Coût',
            '${move.energy} énergie · ${move.chargeBars} '
                'barre${move.chargeBars > 1 ? 's' : ''}',
          ),
        if (t != null)
          if (damagePerEnergy(move, t) case final dpe?)
            ('dpe', 'Dégâts par énergie', formatRatio(dpe)),
        if (fast case final f?)
          if (energyCounts(f, move) case final counts when counts.isNotEmpty)
            (
              'counts',
              'Compteurs d\'énergie',
              '${formatEnergyCounts(counts)} avec ${f.nameFr}',
            ),
      ],
    ];
    return SafeArea(
      child: ListView(
        key: const ValueKey<String>('move-detail'),
        shrinkWrap: true,
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        children: <Widget>[
          Row(
            children: <Widget>[
              TypeBadge(move.type, size: 36),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(label, style: theme.textTheme.titleLarge),
                    Text(
                      '${move.isFast ? 'Attaque immédiate' : 'Attaque chargée'}'
                      ' · ${move.type.nameFr}',
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          for (final tag in tags)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.secondaryContainer,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      tag.label,
                      style: theme.textTheme.labelMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: theme.colorScheme.onSecondaryContainer,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(tag.explanation, style: theme.textTheme.bodySmall),
                  ),
                ],
              ),
            ),
          const Divider(height: 20),
          for (final (key, name, value) in rows)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: <Widget>[
                  Expanded(child: Text(name, style: theme.textTheme.bodyMedium)),
                  Flexible(
                    child: Text(
                      value,
                      key: ValueKey<String>('move-stat-$key'),
                      textAlign: TextAlign.end,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          for (final change in move.effects)
            for (final text in effectLabels(change))
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  text,
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
        ],
      ),
    );
  }
}
