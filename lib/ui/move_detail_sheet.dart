import 'package:material_ui/material_ui.dart';

import '../core/duel.dart';
import '../core/energy_count.dart';
import '../core/move_roles.dart';
import '../core/moves.dart';
import '../core/poke_type.dart';
import 'format.dart';
import 'info_button.dart';
import 'move_label.dart';
import 'move_line.dart';
import 'type_badge.dart';

/// Ouvre le détail de [move] (nom affiché [label]) pour un Pokémon de
/// [types], comme PvPoke : catégorie et rôle, chiffres en tuiles (dégâts,
/// énergie, durée, rapports par tour ou par énergie), compteurs d'énergie
/// d'une chargée avec chaque immédiate de [fastOptions] ([fast] en tête) et
/// effets.
Future<void> showMoveDetail(
  BuildContext context, {
  required Move move,
  required String label,
  List<PokeType>? types,
  Move? fast,
  List<Move> fastOptions = const <Move>[],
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
        fastOptions: fastOptions,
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
    this.fastOptions = const <Move>[],
  });

  /// Attaque détaillée.
  final Move move;

  /// Nom affiché.
  final String label;

  /// Types du Pokémon qui la lance, ou `null`.
  final List<PokeType>? types;

  /// Immédiate de référence (méta ou enregistrée), en tête des compteurs.
  final Move? fast;

  /// Toutes les immédiates du Pokémon, pour les compteurs d'une chargée.
  final List<Move> fastOptions;

  /// Tuiles de chiffres : (clé, valeur, libellé).
  List<(String, String, String)> _tiles() {
    final t = types;
    final damage = t == null
        ? ('power', '${move.power}', 'Puissance')
        : (
            'damage',
            formatDamage(moveDamage(move, t)),
            'Dégâts (puissance ${move.power})',
          );
    if (move.isFast) {
      return <(String, String, String)>[
        damage,
        if (move.energyGain > 0)
          ('energy', '+${move.energyGain}', 'Énergie par attaque'),
        (
          'duration',
          '${formatRatio(durationSeconds(move))} s',
          'Durée (${move.turns} tour${move.turns > 1 ? 's' : ''})',
        ),
        if (energyPerTurn(move) case final ept?)
          ('ept', formatRatio(ept), 'Énergie par tour'),
        if (t != null)
          if (damagePerTurn(move, t) case final dpt?)
            ('dpt', formatRatio(dpt), 'Dégâts par tour'),
      ];
    }
    return <(String, String, String)>[
      damage,
      if (move.energy > 0)
        (
          'energy',
          '${move.energy}',
          'Coût en énergie · ${move.chargeBars} '
              'barre${move.chargeBars > 1 ? 's' : ''}',
        ),
      if (t != null)
        if (damagePerEnergy(move, t) case final dpe?)
          ('dpe', formatRatio(dpe), 'Dégâts par énergie'),
    ];
  }

  /// Immédiates des compteurs, celle de référence d'abord, sans doublon.
  List<Move> _fasts() {
    final seen = <String>{};
    return <Move>[
      for (final f in <Move?>[fast, ...fastOptions])
        if (f != null && f.energyGain > 0 && seen.add(f.id)) f,
    ];
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tags = moveTags(move, types ?? const <PokeType>[]);
    final tiles = _tiles();
    final counts = <(Move, List<int>)>[
      if (!move.isFast)
        for (final f in _fasts())
          if (energyCounts(f, move) case final c when c.isNotEmpty) (f, c),
    ];
    return SafeArea(
      child: ListView(
        key: const ValueKey<String>('move-detail'),
        shrinkWrap: true,
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        children: <Widget>[
          Row(
            children: <Widget>[
              TypeBadge(move.type, size: 40),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(label, style: theme.textTheme.titleLarge),
                    Text(
                      '${move.isFast ? 'Immédiate' : 'Chargée'} · '
                      '${move.type.nameFr}',
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              if (move.chargeBars > 0) ChargeBars(move: move),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: <Widget>[
              for (final tag in tags)
                Chip(
                  label: Text(tag.label),
                  visualDensity: VisualDensity.compact,
                ),
            ],
          ),
          const SizedBox(height: 4),
          for (final tag in tags)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text.rich(
                TextSpan(
                  children: <InlineSpan>[
                    TextSpan(
                      text: '${tag.label} : ',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    TextSpan(text: tag.explanation),
                  ],
                ),
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          const SizedBox(height: 14),
          LayoutBuilder(
            builder: (context, constraints) {
              final width = (constraints.maxWidth - 10) / 2;
              return Wrap(
                spacing: 10,
                runSpacing: 10,
                children: <Widget>[
                  for (final (key, value, name) in tiles)
                    _StatTile(
                      width: width,
                      valueKey: 'move-stat-$key',
                      value: value,
                      label: name,
                    ),
                ],
              );
            },
          ),
          if (counts.isNotEmpty) ...<Widget>[
            const SizedBox(height: 16),
            Row(
              children: <Widget>[
                const Icon(Icons.bolt, size: 18),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    'Compteurs d\'énergie',
                    style: theme.textTheme.titleSmall,
                  ),
                ),
                const InfoButton(
                  energyCountLegend,
                  key: ValueKey<String>('info-energy-count'),
                ),
              ],
            ),
            for (final (i, (f, c)) in counts.indexed)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Row(
                  children: <Widget>[
                    TypeBadge(f.type, size: 22),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        f.nameFr,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          fontWeight: i == 0 ? FontWeight.w700 : null,
                        ),
                      ),
                    ),
                    Text(
                      formatEnergyCounts(c),
                      key: ValueKey<String>('move-counts-${f.id}'),
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
          ],
          if (move.effects.isNotEmpty) ...<Widget>[
            const SizedBox(height: 16),
            Text('Effets', style: theme.textTheme.titleSmall),
            for (final change in move.effects)
              for (final text in effectLabels(change))
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    text,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                      color: change.isBeneficial
                          ? const Color(0xFF2EAD74)
                          : const Color(0xFFD9467A),
                    ),
                  ),
                ),
          ],
        ],
      ),
    );
  }
}

/// Une tuile de chiffre : grande valeur, libellé dessous.
class _StatTile extends StatelessWidget {
  const _StatTile({
    required this.width,
    required this.valueKey,
    required this.value,
    required this.label,
  });

  final double width;
  final String valueKey;
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      width: width,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            value,
            key: ValueKey<String>(valueKey),
            style: theme.textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          Text(label, style: theme.textTheme.bodySmall),
        ],
      ),
    );
  }
}
