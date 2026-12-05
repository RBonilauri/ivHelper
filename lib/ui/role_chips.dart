import 'package:material_ui/material_ui.dart';

import '../core/roles.dart';
import 'format.dart';
import 'info_button.dart';

/// Icône de chaque rôle.
const Map<PokemonRole, IconData> roleIcons = <PokemonRole, IconData>{
  PokemonRole.lead: Icons.flag_outlined,
  PokemonRole.closer: Icons.sports_score,
  PokemonRole.switcher: Icons.swap_horiz,
  PokemonRole.charger: Icons.bolt,
  PokemonRole.attacker: Icons.sports_mma_outlined,
  PokemonRole.consistency: Icons.balance,
};

/// Les deux meilleurs rôles d'un Pokémon en pastilles (`role-<clé>`) ; un
/// appui ouvre le détail des six ([showRoleDetail]).
class RoleChips extends StatelessWidget {
  /// Crée les pastilles des meilleurs rôles de [roles] dans [boardLabel].
  const RoleChips({required this.roles, required this.boardLabel, super.key});

  /// Notes PvPoke.
  final RoleScores roles;

  /// Ligue ou coupe des notes (« Super », « Coupe Rétro (Super) »).
  final String boardLabel;

  @override
  Widget build(BuildContext context) => Wrap(
        spacing: 6,
        runSpacing: 4,
        children: <Widget>[
          for (final r in roles.best())
            ActionChip(
              key: ValueKey<String>('role-${r.key}'),
              avatar: Icon(roleIcons[r], size: 18),
              label: Text('${r.label} · ${formatScore(roles.of(r))}'),
              tooltip: 'Rôles en $boardLabel',
              visualDensity: VisualDensity.compact,
              onPressed: () => showRoleInfo(
                context,
                r,
                score: roles.of(r),
                boardLabel: boardLabel,
                all: roles,
              ),
            ),
        ],
      );
}

/// Explique [role] dans une fenêtre (`role-info`), avec sa note [score]
/// dans [boardLabel] si connue ; avec [all], un bouton `role-info-all`
/// ouvre les six rôles.
Future<void> showRoleInfo(
  BuildContext context,
  PokemonRole role, {
  double? score,
  String? boardLabel,
  RoleScores? all,
}) =>
    showDialog<void>(
      context: context,
      builder: (dialog) {
        final theme = Theme.of(dialog);
        return AlertDialog(
          key: const ValueKey<String>('role-info'),
          icon: Icon(roleIcons[role]),
          title: Text(role.label),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(role.explanation),
              if (score != null) ...<Widget>[
                const SizedBox(height: 12),
                Text(
                  boardLabel == null
                      ? 'Note PvPoke : ${formatScore(score)}'
                      : 'Note PvPoke en $boardLabel : ${formatScore(score)}',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ],
          ),
          actions: <Widget>[
            if (all != null)
              TextButton(
                key: const ValueKey<String>('role-info-all'),
                onPressed: () {
                  Navigator.of(dialog).pop();
                  showRoleDetail(context, all, boardLabel ?? '');
                },
                child: const Text('Voir les 6 rôles'),
              ),
            TextButton(
              onPressed: () => Navigator.of(dialog).pop(),
              child: const Text('OK'),
            ),
          ],
        );
      },
    );

/// Ouvre le détail des six rôles de [roles] dans [boardLabel].
Future<void> showRoleDetail(
  BuildContext context,
  RoleScores roles,
  String boardLabel,
) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: ListView(
          key: const ValueKey<String>('role-detail'),
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          children: <Widget>[
            Text(
              'Rôles en $boardLabel',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            Text(
              'Notes PvPoke de 0 à 100. Les deux meilleures sont en gras.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 12),
            RoleBars(roles: roles, explain: true, boardLabel: boardLabel),
          ],
        ),
      ),
    );

/// Les six rôles en barres, les deux meilleurs en gras (`role-best-<clé>`),
/// avec leur explication si [explain] ; une ligne touchée explique son rôle
/// ([showRoleInfo]).
class RoleBars extends StatelessWidget {
  /// Crée les barres de [roles].
  const RoleBars({
    required this.roles,
    super.key,
    this.explain = false,
    this.boardLabel,
  });

  /// Notes PvPoke.
  final RoleScores roles;

  /// Ligue ou coupe des notes, pour l'explication.
  final String? boardLabel;

  /// Vrai pour écrire l'explication de chaque rôle sous sa barre.
  final bool explain;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final best = roles.best().toSet();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        for (final r in PokemonRole.values)
          InkWell(
            key: ValueKey<String>('role-row-${r.key}'),
            borderRadius: BorderRadius.circular(8),
            onTap: () => showRoleInfo(
              context,
              r,
              score: roles.of(r),
              boardLabel: boardLabel,
            ),
            child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Icon(roleIcons[r], size: 18),
                    const SizedBox(width: 6),
                    SizedBox(
                      width: 92,
                      child: Text(
                        r.label,
                        key: best.contains(r)
                            ? ValueKey<String>('role-best-${r.key}')
                            : null,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          fontWeight: best.contains(r) ? FontWeight.w800 : null,
                        ),
                      ),
                    ),
                    Expanded(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: LinearProgressIndicator(
                          value: (roles.of(r) / 100).clamp(0.0, 1.0),
                          minHeight: 8,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    SizedBox(
                      width: 40,
                      child: Text(
                        formatScore(roles.of(r)),
                        key: ValueKey<String>('role-score-${r.key}'),
                        textAlign: TextAlign.end,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
                if (explain)
                  Padding(
                    padding: const EdgeInsetsDirectional.only(start: 24, top: 2),
                    child: Text(r.explanation, style: theme.textTheme.bodySmall),
                  ),
              ],
            ),
            ),
          ),
      ],
    );
  }
}

/// Filtre par rôle : une pastille par rôle avec le nombre de Pokémon dont il
/// est un des deux meilleurs ; plusieurs cochés = un seul suffit.
class RoleFilterRow extends StatelessWidget {
  /// Crée le filtre.
  const RoleFilterRow({
    required this.counts,
    required this.selected,
    required this.onChanged,
    required this.keyPrefix,
    required this.infoKey,
    required this.boardLabel,
    super.key,
  });

  /// Nombre de Pokémon par rôle (parmi leurs deux meilleurs).
  final Map<PokemonRole, int> counts;

  /// Rôles cochés.
  final Set<PokemonRole> selected;

  /// Appelé avec la nouvelle sélection.
  final ValueChanged<Set<PokemonRole>> onChanged;

  /// Préfixe des clés des pastilles (`<prefix>-<rôle>`).
  final String keyPrefix;

  /// Clé du « i » d'explication.
  final String infoKey;

  /// Classement d'où viennent les notes (« Super », « la ligue du tag »).
  final String boardLabel;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final n = selected.length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          children: <Widget>[
            Flexible(
              child: Text(
                n == 0 ? 'Rôles' : 'Rôles · $n choisi${n > 1 ? 's' : ''}',
                style: theme.textTheme.labelLarge,
              ),
            ),
            InfoButton(
              'Garde les Pokémon dont un des rôles cochés est parmi leurs deux '
              'meilleurs (notes PvPoke en $boardLabel). Plusieurs rôles cochés '
              ': un seul suffit. Les Pokémon sans note de rôle sont écartés.',
              key: ValueKey<String>(infoKey),
            ),
            const Spacer(),
            if (n > 0)
              TextButton(
                onPressed: () => onChanged(const <PokemonRole>{}),
                child: const Text('Tous les rôles'),
              ),
          ],
        ),
        Wrap(
          spacing: 6,
          runSpacing: 2,
          children: <Widget>[
            for (final r in PokemonRole.values)
              FilterChip(
                key: ValueKey<String>('$keyPrefix-${r.key}'),
                avatar: Icon(roleIcons[r], size: 18),
                label: Text('${r.label} (${counts[r] ?? 0})'),
                tooltip: r.explanation,
                showCheckmark: false,
                visualDensity: VisualDensity.compact,
                selected: selected.contains(r),
                onSelected: (on) => onChanged(
                  on
                      ? <PokemonRole>{...selected, r}
                      : <PokemonRole>{...selected}..remove(r),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

/// Nombre de Pokémon par rôle parmi leurs deux meilleurs, pour [roles].
Map<PokemonRole, int> roleCounts(Iterable<RoleScores?> roles) {
  final counts = <PokemonRole, int>{};
  for (final r in roles) {
    if (r == null) continue;
    for (final role in r.best()) {
      counts[role] = (counts[role] ?? 0) + 1;
    }
  }
  return counts;
}
