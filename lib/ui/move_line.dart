import 'package:material_ui/material_ui.dart';

import '../core/duel.dart';
import '../core/energy_count.dart';
import '../core/move_roles.dart';
import '../core/moves.dart';
import '../core/poke_type.dart';
import 'format.dart';
import 'move_detail_sheet.dart';
import 'move_label.dart';
import 'type_badge.dart';

/// Explication de « puissance → dégâts », dans une bulle « i ».
const String damageLegend =
    'À droite : puissance de l\'attaque → ses dégâts de base pour ce Pokémon '
    '(×1,2 si elle est de son type, ×1,3 pour une attaque « + » d\'un '
    'super-méga), comme les « damage » de PvPoke. Les dégâts réels dépendent '
    'ensuite de l\'attaque, de la défense et des types de l\'adversaire.';

/// Explication des compteurs d'énergie, dans une bulle « i ».
const String energyCountLegend =
    'Compteurs d\'énergie (éclair) : nombre d\'attaques immédiates à lancer '
    'avant la 1re, la 2e puis la 3e attaque chargée, lancées dès que '
    'possible. L\'énergie en trop est gardée d\'une fois sur l\'autre, '
    'd\'où « 5 · 4 · 5 ». Utile pour savoir quand l\'adversaire peut '
    'lancer la sienne.';

/// Une attaque dans une fiche : type, nom, barres d'énergie (chargée),
/// puissance, dégâts de base et changements de stats.
class MoveLine extends StatelessWidget {
  /// Crée la ligne de [move], affichée sous le nom [label] ; avec [types]
  /// (ceux du Pokémon), les dégâts de base suivent la puissance.
  const MoveLine({
    required this.move,
    required this.label,
    super.key,
    this.bold = false,
    this.types,
    this.fast,
    this.showDetail = true,
  });

  /// Vrai pour ouvrir le détail de l'attaque au toucher ([showMoveDetail]).
  final bool showDetail;

  /// Attaque immédiate du Pokémon : pour une chargée, affiche les compteurs
  /// d'énergie (`energy-count-<id>`, « 5 · 4 · 5 »).
  final Move? fast;

  /// Types du Pokémon qui lance l'attaque, ou `null` pour la puissance seule.
  final List<PokeType>? types;

  /// Attaque affichée.
  final Move move;

  /// Nom affiché (avec l'astérisque d'une attaque d'événement).
  final String label;

  /// Vrai pour mettre le nom en gras (attaque de la méta).
  final bool bold;

  @override
  Widget build(BuildContext context) {
    final line = _line(context);
    if (!showDetail) return line;
    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: () => showMoveDetail(
        context,
        move: move,
        label: label,
        types: types,
        fast: move.isFast ? null : fast,
      ),
      child: line,
    );
  }

  Widget _line(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              TypeBadge(move.type, size: 26),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  label,
                  style: theme.textTheme.bodyLarge?.copyWith(
                    fontWeight: bold ? FontWeight.w800 : null,
                  ),
                ),
              ),
              if (move.chargeBars > 0) ...<Widget>[
                ChargeBars(move: move),
                const SizedBox(width: 12),
              ],
              ConstrainedBox(
                constraints: const BoxConstraints(minWidth: 36),
                child: Text(
                  '${move.power}',
                  textAlign: TextAlign.end,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
              if (types case final t?)
                ..._damage(theme, moveDamage(move, t)),
            ],
          ),
          if (types case final t?)
            Padding(
              padding: const EdgeInsetsDirectional.only(start: 36),
              child: Text(
                <String>[for (final tag in moveTags(move, t)) tag.label]
                    .join(' · '),
                key: ValueKey<String>('move-tags-${move.id}'),
                style: theme.textTheme.labelSmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          if (_counts() case final counts?)
            Padding(
              padding: const EdgeInsetsDirectional.only(start: 36, top: 2),
              child: Row(
                children: <Widget>[
                  Icon(
                    Icons.bolt,
                    size: 14,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: 2),
                  Text(
                    counts,
                    key: ValueKey<String>('energy-count-${move.id}'),
                    style: theme.textTheme.bodySmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          for (final change in move.effects)
            for (final text in effectLabels(change))
              Padding(
                padding: const EdgeInsetsDirectional.only(start: 36, top: 2),
                child: _Effect(text: text, good: change.isBeneficial),
              ),
        ],
      ),
    );
  }

  /// Compteurs d'énergie de [fast] vers cette chargée, ou `null`.
  String? _counts() {
    final f = fast;
    if (f == null) return null;
    final counts = energyCounts(f, move);
    return counts.isEmpty ? null : formatEnergyCounts(counts);
  }

  /// « → 78 » quand les dégâts diffèrent de la puissance, sinon rien.
  List<Widget> _damage(ThemeData theme, double damage) {
    final text = formatDamage(damage);
    if (text == '${move.power}') return const <Widget>[];
    return <Widget>[
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: Icon(
          Icons.arrow_forward,
          size: 14,
          color: theme.colorScheme.onSurfaceVariant,
        ),
      ),
      Text(
        text,
        key: ValueKey<String>('move-damage-${move.id}'),
        style: theme.textTheme.bodyMedium?.copyWith(
          fontWeight: FontWeight.w700,
        ),
      ),
    ];
  }
}

class _Effect extends StatelessWidget {
  const _Effect({required this.text, required this.good});

  final String text;
  final bool good;

  static const Color _good = Color(0xFF2EAD74);
  static const Color _bad = Color(0xFFD9467A);

  @override
  Widget build(BuildContext context) {
    final color = good ? _good : _bad;
    final down = text.contains('−');
    return Row(
      children: <Widget>[
        Icon(
          down ? Icons.arrow_downward : Icons.arrow_upward,
          size: 14,
          color: color,
        ),
        const SizedBox(width: 4),
        Flexible(
          child: Text(
            text,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: color,
                  fontWeight: FontWeight.w600,
                ),
          ),
        ),
      ],
    );
  }
}

/// Barres d'énergie d'une attaque chargée, de la couleur de son type : une
/// longue barre pour une attaque coûteuse, deux ou trois pour une courte.
class ChargeBars extends StatelessWidget {
  /// Crée les barres de [move].
  const ChargeBars({required this.move, super.key});

  /// Attaque chargée.
  final Move move;

  /// Largeur totale, quel que soit le nombre de barres.
  static const double width = 72;

  @override
  Widget build(BuildContext context) {
    final count = move.chargeBars;
    const gap = 4.0;
    final segment = (width - gap * (count - 1)) / count;
    final color = typeColors[move.type]!;
    return Semantics(
      label: '$count barre${count > 1 ? 's' : ''} d\'énergie',
      child: Row(
        key: ValueKey<String>('charge-bars-${move.id}'),
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          for (var i = 0; i < count; i++) ...<Widget>[
            if (i > 0) const SizedBox(width: gap),
            Transform(
              transform: Matrix4.skewX(-0.35),
              alignment: Alignment.center,
              child: Container(
                key: const ValueKey<String>('charge-bar'),
                width: segment,
                height: 10,
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
