import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../core/best_team.dart';
import '../core/collection.dart';
import '../core/duel.dart';
import '../core/meta.dart';
import '../core/roles.dart';
import '../core/moves.dart';
import '../core/poke_type.dart';
import '../core/species_repository.dart';
import '../core/team_threats.dart';
import '../state/collection_controller.dart';
import '../state/meta_controller.dart';
import '../state/team_controller.dart';
import 'collection_widgets.dart';
import 'format.dart';
import 'move_label.dart';
import 'pokemon_screen.dart';
import 'pokemon_sprite.dart';
import 'battle_screen.dart';
import 'best_team_sheet.dart';
import 'search_field.dart';
import 'type_badge.dart';
import 'info_button.dart';
import 'role_chips.dart';

const Color _good = Color(0xFF2EAD74);
const Color _bad = Color(0xFFE5484D);

/// Explication des « Pires adversaires », dans la bulle « i ».
const String threatsExplanation =
    'Les adversaires du top 50 de la méta PvPoke de la ligue choisie qui '
    'battent le plus de membres de ton équipe (au moins deux, ou ton seul '
    'Pokémon). Duel estimé tour par tour, avec 0, 1 et 2 boucliers : '
    'l\'adversaire bat ton Pokémon s\'il gagne au moins deux fois sur '
    'trois. Ton Pokémon a les attaques choisies (sinon celles de la méta) '
    'et, s\'il vient de ta collection, ses IV ; sinon les meilleurs IV de '
    'la ligue. Sans attaques connues : matchs PvPoke, puis types. Ligue par '
    'défaut : celle de tes Pokémon importés, en version méga si l\'équipe '
    'a une méga.';

/// Nombre de pires adversaires affichés.
const int _threatsShown = 8;

/// Team builder : trois Pokémon, leurs attaques, et l'analyse des types.
class TeamBuilderScreen extends StatelessWidget {
  /// Crée la page pour l'équipe tenue par [team].
  const TeamBuilderScreen({
    super.key,
    required this.team,
    required this.collection,
    this.meta,
    this.openPokemon,
  });

  /// Ouvre la fiche Pokémon d'une espèce, ou `null` (boutons absents).
  final OpenPokemon? openPokemon;

  /// État de l'équipe.
  final TeamController team;

  /// Collection, source des imports.
  final CollectionController collection;

  /// Méta PvPoke, pour « Ma meilleure équipe » (bouton absent si `null`).
  final MetaController? meta;

  @override
  Widget build(BuildContext context) {
    final meta = this.meta;
    return Scaffold(
      appBar: AppBar(title: const Text('Team builder')),
      body: SafeArea(
        child: ListenableBuilder(
          listenable: team,
          builder: (context, _) {
            final board = team.league ??
                defaultTeamBoard(
                  <TeamSlot>[
                    for (final s in team.slots)
                      if (s.species != null) s,
                  ],
                  collection,
                );
            return Column(
              children: <Widget>[
                _TeamHeader(
                  board: board,
                  onLeague: team.setLeague,
                  onBestTeam: meta == null
                      ? null
                      : () => _openBestTeam(context, meta, board),
                  onBattle: meta == null
                      ? null
                      : () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => BattleScreen(
                                team: team,
                                collection: collection,
                                meta: meta,
                              ),
                            ),
                          ),
                ),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                    children: <Widget>[
                      for (var i = 0; i < TeamController.size; i++) ...<Widget>[
                        _SlotCard(
                          team: team,
                          collection: collection,
                          index: i,
                          board: board,
                          openPokemon: openPokemon,
                          meta: meta,
                        ),
                        const SizedBox(height: 12),
                      ],
                      _SummaryCard(
                        team: team,
                        collection: collection,
                        meta: meta,
                        openPokemon: openPokemon,
                      ),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Future<void> _openBestTeam(
    BuildContext context,
    MetaController meta,
    MetaLeague board,
  ) async {
    unawaited(meta.ensureLoaded());
    final pick = await showModalBottomSheet<TeamProposal>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (context) => BestTeamSheet(
        meta: meta,
        board: board,
        rows: collection.visibleRowsUnfiltered,
        repository: collection.repository,
        moves: collection.moves,
      ),
    );
    if (pick == null) return;
    // Vider d'abord : un membre peut déjà occuper un autre emplacement.
    for (var i = 0; i < TeamController.size; i++) {
      team.setSpecies(i, null);
    }
    // Dans l'ordre du combat : ouvreur, relais, finisseur.
    for (var i = 0; i < pick.positions.length; i++) {
      final row = collection.rowOf(pick.positions[i].id);
      if (row == null) continue;
      final e = row.entry;
      team.importFromCollection(
        i,
        e.id,
        row.species,
        fastId: e.fastMove,
        chargedIds: <String>[
          if (e.chargedMove1 != null) e.chargedMove1!,
          if (e.chargedMove2 != null) e.chargedMove2!,
        ],
      );
    }
  }
}

/// Haut du team builder, fixe : la ligue de toute la page (import, rôles,
/// meilleure équipe, pires adversaires, simulation) et les deux actions.
class _TeamHeader extends StatelessWidget {
  const _TeamHeader({
    required this.board,
    required this.onLeague,
    required this.onBestTeam,
    required this.onBattle,
  });

  final MetaLeague board;
  final ValueChanged<MetaLeague> onLeague;

  /// Ouvre « Ma meilleure équipe », ou `null` sans méta.
  final VoidCallback? onBestTeam;

  /// Ouvre la simulation, ou `null` sans méta.
  final VoidCallback? onBattle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      key: const ValueKey<String>('team-header'),
      color: theme.colorScheme.surface,
      elevation: 1,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
        child: Column(
          children: <Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: SegmentedButton<MetaLeague>(
                    key: const ValueKey<String>('team-league'),
                    showSelectedIcon: false,
                    segments: <ButtonSegment<MetaLeague>>[
                      for (final l in MetaLeague.bases)
                        ButtonSegment<MetaLeague>(
                          value: l,
                          label: Text(
                            l.label,
                            key: ValueKey<String>('team-league-${l.key}'),
                          ),
                        ),
                    ],
                    selected: <MetaLeague>{board.base},
                    onSelectionChanged: (s) =>
                        onLeague(board.isMega ? s.first.mega : s.first),
                  ),
                ),
                const SizedBox(width: 8),
                FilterChip(
                  key: const ValueKey<String>('team-league-mega'),
                  avatar: const Icon(Icons.bolt, size: 18),
                  label: const Text('Méga'),
                  showCheckmark: false,
                  selected: board.isMega,
                  tooltip: 'Ligue méga (méga-évolutions admises)',
                  onSelected: (on) =>
                      onLeague(on ? board.base.mega : board.base),
                ),
              ],
            ),
            if (onBestTeam != null || onBattle != null) ...<Widget>[
              const SizedBox(height: 8),
              Row(
                children: <Widget>[
                  Expanded(
                    child: FilledButton.tonalIcon(
                      key: const ValueKey<String>('best-team'),
                      onPressed: onBestTeam,
                      icon: const Icon(Icons.auto_awesome, size: 20),
                      label: const Text('Meilleure équipe'),
                    ),
                  ),
                  const InfoButton(
                    bestTeamExplanation,
                    key: ValueKey<String>('info-best-team'),
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: OutlinedButton.icon(
                      key: const ValueKey<String>('battle-open'),
                      onPressed: onBattle,
                      icon: const Icon(Icons.sports_mma, size: 20),
                      label: const Text('Simuler'),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _SlotCard extends StatelessWidget {
  const _SlotCard({
    required this.team,
    required this.collection,
    required this.index,
    required this.board,
    this.openPokemon,
    this.meta,
  });

  final TeamController team;
  final CollectionController collection;
  final int index;

  /// Ligue du team builder (rôles, import).
  final MetaLeague board;

  /// Méta PvPoke, pour les rôles du Pokémon (ou `null`).
  final MetaController? meta;

  /// Rôles du Pokémon de l'emplacement dans la ligue du team builder ;
  /// `null` hors méta.
  (RoleScores, String)? _roles() {
    final species = team.slots[index].species;
    final data = meta?.data;
    if (species == null || data == null) return null;
    final id = team.slots[index].collectionId;
    final row = id == null ? null : collection.rowOf(id);
    final roles = data
        .entryFor(
          species.nameFr,
          board,
          shadow: row?.entry.shadow == ShadowState.shadow,
        )
        ?.roles;
    return roles == null ? null : (roles, board.label);
  }

  /// Ouvre la fiche Pokémon, ou `null` (bouton absent).
  final OpenPokemon? openPokemon;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final slot = team.slots[index];
    final species = slot.species;
    final defense = team.defenseOf(index);
    final offense = team.offenseOf(index);
    final types = species?.types ?? const <PokeType>[];
    return Card(
      key: ValueKey<String>('slot-$index'),
      margin: EdgeInsets.zero,
      color: species == null ? null : typeTint(context, types),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(
          color: types.isEmpty
              ? theme.colorScheme.outlineVariant
              : typeColors[types.first]!.withValues(alpha: 0.6),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Container(
                  width: 52,
                  height: 52,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: theme.colorScheme.surface.withValues(alpha: 0.7),
                  ),
                  child: PokemonSprite(species, size: 46),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        species?.nameFr ?? 'Pokémon ${index + 1}',
                        key: ValueKey<String>('slot-title-$index'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleMedium
                            ?.copyWith(fontWeight: FontWeight.bold),
                      ),
                      if (species != null)
                        Text(
                          'Pokémon ${index + 1}',
                          style: theme.textTheme.labelSmall,
                        ),
                    ],
                  ),
                ),
                if (species != null) ...<Widget>[
                  for (final t in species.types)
                    Padding(
                      padding: const EdgeInsetsDirectional.only(start: 4),
                      child: TypeBadge(t, size: 26),
                    ),
                  if (openPokemon case final open?)
                    IconButton(
                      key: ValueKey<String>('slot-pokemon-$index'),
                      tooltip: 'Fiche Pokémon',
                      icon: const Icon(Icons.menu_book_outlined),
                      onPressed: () => open(context, species),
                    ),
                  IconButton(
                    tooltip: 'Retirer le Pokémon ${index + 1}',
                    icon: const Icon(Icons.close),
                    onPressed: () => team.setSpecies(index, null),
                  ),
                ],
              ],
            ),
            if (meta case final m?)
              ListenableBuilder(
                listenable: m,
                builder: (context, _) => switch (_roles()) {
                  (final r, final label) => Padding(
                      key: ValueKey<String>('slot-roles-$index'),
                      padding: const EdgeInsets.only(top: 6),
                      child: RoleChips(roles: r, boardLabel: label),
                    ),
                  null => const SizedBox.shrink(),
                },
              ),
            const SizedBox(height: 8),
            _SpeciesField(
              key: ValueKey<String>('species-$index-${species?.nameFr}'),
              repository: team.repository,
              initial: species?.nameFr ?? '',
              label: 'Pokémon ${index + 1} (nom ou numéro)',
              onSelected: (s) => team.setSpecies(index, s),
            ),
            const SizedBox(height: 6),
            Row(
              children: <Widget>[
                if (slot.collectionId != null)
                  Tooltip(
                    key: ValueKey<String>('imported-$index'),
                    message: 'Importé de ta collection',
                    triggerMode: TooltipTriggerMode.tap,
                    showDuration: const Duration(seconds: 30),
                    child: Padding(
                      padding: const EdgeInsets.all(6),
                      child: Icon(
                        Icons.collections_bookmark,
                        size: 20,
                        color: theme.colorScheme.primary,
                      ),
                    ),
                  ),
                const Spacer(),
                TextButton.icon(
                  onPressed: () => _import(context),
                  icon: const Icon(Icons.collections_bookmark_outlined),
                  label: const Text('Importer de ma collection'),
                ),
              ],
            ),
            if (species != null) ...<Widget>[
              const SizedBox(height: 10),
              _MovePicker(
                species: species,
                label: 'Attaque immédiate',
                value: slot.fast,
                options: team.fastOptions(index),
                onChanged: (m) => team.setFast(index, m),
              ),
              const SizedBox(height: 8),
              _MovePicker(
                species: species,
                label: 'Attaque chargée 1',
                value: slot.charged1,
                options: team.chargedOptionsFor(index, 1),
                onChanged: (m) => team.setCharged(index, 1, m),
              ),
              const SizedBox(height: 8),
              _MovePicker(
                species: species,
                label: 'Attaque chargée 2',
                value: slot.charged2,
                options: team.chargedOptionsFor(index, 2),
                onChanged: (m) => team.setCharged(index, 2, m),
              ),
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: InfoButton(
                  '$eliteLegend · nombre : puissance en combat',
                  key: ValueKey<String>('info-moves-$index'),
                ),
              ),
            ],
            if (defense != null) ...<Widget>[
              const SizedBox(height: 14),
              _SectionTitle('Défense · selon ses types'),
              _ChipLine(
                label: 'Faible à',
                color: _bad,
                children: <Widget>[
                  for (final w in defense.weaknesses)
                    TypeChip(w.type, factor: w.factor),
                ],
              ),
              _ChipLine(
                label: 'Résiste à',
                color: _good,
                children: <Widget>[
                  for (final r in defense.resistances)
                    TypeChip(r.type, factor: r.factor),
                ],
              ),
            ],
            if (species != null) ...<Widget>[
              const SizedBox(height: 10),
              _SectionTitle('Attaque · selon ses attaques'),
              if (offense == null)
                Text(
                  'Choisis ses attaques pour voir ses cibles.',
                  style: theme.textTheme.bodySmall,
                )
              else ...<Widget>[
                _ChipLine(
                  label: 'Efficace contre',
                  color: _good,
                  children: <Widget>[
                    for (final t in offense.effectiveAgainst) TypeChip(t),
                  ],
                ),
                _ChipLine(
                  label: 'En difficulté contre',
                  color: _bad,
                  children: <Widget>[
                    for (final t in offense.strugglesAgainst) TypeChip(t),
                  ],
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }

  Future<void> _import(BuildContext context) async {
    final taken = team.importedIds(except: index);
    final entry = await showModalBottomSheet<CollectionEntry>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (context) => _ImportSheet(
        rows: collection.visibleRowsUnfiltered,
        taken: taken,
        current: team.slots[index].collectionId,
        league: board.league,
      ),
    );
    if (entry == null) return;
    final species = team.repository.findByName(entry.speciesName);
    if (species == null) return;
    team.importFromCollection(
      index,
      entry.id,
      species,
      fastId: entry.fastMove,
      chargedIds: <String>[
        if (entry.chargedMove1 != null) entry.chargedMove1!,
        if (entry.chargedMove2 != null) entry.chargedMove2!,
      ],
    );
  }
}

class _SpeciesField extends StatelessWidget {
  const _SpeciesField({
    super.key,
    required this.repository,
    required this.initial,
    required this.label,
    required this.onSelected,
  });

  final SpeciesRepository repository;
  final String initial;
  final String label;
  final ValueChanged<Species> onSelected;

  @override
  Widget build(BuildContext context) {
    return Autocomplete<Species>(
      initialValue: TextEditingValue(text: initial),
      displayStringForOption: (s) => s.nameFr,
      optionsBuilder: (value) {
        final text = value.text.trim();
        if (text.isEmpty) return const <Species>[];
        final exact = repository.lookup(text);
        final list = <Species>[
          if (exact != null) exact,
          for (final s in repository.suggest(text, max: 8))
            if (!identical(s, exact)) s,
        ];
        return list;
      },
      onSelected: onSelected,
      fieldViewBuilder: (context, controller, focus, onSubmit) => SearchField(
        controller: controller,
        focusNode: focus,
        label: label,
        onSubmitted: (_) => onSubmit(),
      ),
    );
  }
}

class _MovePicker extends StatelessWidget {
  const _MovePicker({
    required this.species,
    required this.label,
    required this.value,
    required this.options,
    required this.onChanged,
  });

  final Species species;
  final String label;
  final Move? value;
  final List<Move> options;
  final ValueChanged<Move?> onChanged;

  @override
  Widget build(BuildContext context) {
    final current = value;
    final small = Theme.of(context).textTheme.bodySmall;
    return DropdownButtonFormField<String>(
      key: ValueKey<String>('$label-${current?.id}'),
      initialValue: current?.id,
      isExpanded: true,
      decoration: InputDecoration(
        labelText: label,
        isDense: true,
      ),
      items: <DropdownMenuItem<String>>[
        const DropdownMenuItem<String>(child: Text('Aucune')),
        for (final m in options)
          DropdownMenuItem<String>(
            value: m.id,
            child: Row(
              children: <Widget>[
                TypeBadge(m.type, size: 22),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    moveLabel(m, species),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                Text('${m.power}', style: small),
              ],
            ),
          ),
      ],
      onChanged: (id) {
        Move? picked;
        for (final m in options) {
          if (m.id == id) picked = m;
        }
        onChanged(picked);
      },
    );
  }
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({
    required this.team,
    required this.collection,
    required this.meta,
    this.openPokemon,
  });

  final TeamController team;
  final CollectionController collection;

  /// Méta PvPoke, pour les pires adversaires (rubrique absente si `null`).
  final MetaController? meta;

  /// Ouvre la fiche Pokémon d'un adversaire, ou `null`.
  final OpenPokemon? openPokemon;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final filled = team.slots.where((s) => s.species != null).length;
    if (filled == 0) {
      return Text(
        'Ajoute tes Pokémon pour voir le bilan de l\'équipe.',
        style: theme.textTheme.bodyMedium,
      );
    }
    final summary = team.summary;
    return Card(
      margin: EdgeInsets.zero,
      color: theme.colorScheme.primaryContainer,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              'Bilan de l\'équipe',
              style: theme.textTheme.titleMedium?.copyWith(
                color: theme.colorScheme.onPrimaryContainer,
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: <Widget>[
                _Stat(
                  key: const ValueKey<String>('stat-coverage'),
                  value: '${summary.coverage.length}/18',
                  label: 'types touchés\nen super efficace',
                ),
                const SizedBox(width: 8),
                _Stat(
                  key: const ValueKey<String>('stat-resisted'),
                  value: '${summary.resisted.length}/18',
                  label: 'types résistés\npar au moins un',
                ),
                const SizedBox(width: 8),
                _Stat(
                  key: const ValueKey<String>('stat-shared'),
                  value: '${summary.sharedWeaknesses.length}',
                  label: 'faiblesses\npartagées',
                ),
              ],
            ),
            const SizedBox(height: 10),
            _ChipLine(
              collapsible: true,
              label: 'Super efficace contre (${summary.coverage.length}/18)',
              color: _good,
              empty: 'Choisis des attaques pour voir la couverture',
              children: <Widget>[
                for (final t in summary.coverage) TypeChip(t),
              ],
            ),
            _ChipLine(
              collapsible: true,
              label: 'Types d\'attaque de l\'équipe',
              color: _good,
              empty: 'Aucune attaque choisie',
              children: <Widget>[
                for (final t in summary.moveTypes) TypeChip(t),
              ],
            ),
            _ChipLine(
              collapsible: true,
              label: 'Au moins un résiste à (${summary.resisted.length}/18)',
              color: _good,
              children: <Widget>[
                for (final t in summary.resisted) TypeChip(t),
              ],
            ),
            _ChipLine(
              collapsible: true,
              label: 'Faiblesses partagées',
              color: _bad,
              empty: 'Aucune : bonne complémentarité',
              children: <Widget>[
                for (final t in summary.sharedWeaknesses) TypeChip(t),
              ],
            ),
            _ChipLine(
              collapsible: true,
              label: 'Personne ne résiste à',
              color: _bad,
              empty: 'Chaque type est résisté par au moins un',
              children: <Widget>[
                for (final t in summary.unresisted) TypeChip(t),
              ],
            ),
            _ChipLine(
              collapsible: true,
              label: 'Aucune attaque efficace contre',
              color: _bad,
              empty: 'Les 18 types sont couverts',
              children: <Widget>[
                for (final t in summary.uncovered) TypeChip(t),
              ],
            ),
            if (meta case final meta?)
              _ThreatsSection(
                team: team,
                collection: collection,
                meta: meta,
                openPokemon: openPokemon,
              ),
          ],
        ),
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({super.key, required this.value, required this.label});

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
        decoration: BoxDecoration(
          color: theme.colorScheme.surface.withValues(alpha: 0.7),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          children: <Widget>[
            Text(
              value,
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            Text(
              label,
              textAlign: TextAlign.center,
              style: theme.textTheme.labelSmall,
            ),
          ],
        ),
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Text(
        text,
        style: theme.textTheme.labelLarge?.copyWith(
          color: theme.colorScheme.primary,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _ChipLine extends StatefulWidget {
  const _ChipLine({
    required this.label,
    required this.color,
    required this.children,
    this.empty = 'Aucun',
    this.collapsible = false,
    this.count,
  });

  final String label;
  final Color color;
  final List<Widget> children;
  final String empty;

  /// Nombre affiché quand la rubrique est repliée (sinon le nombre
  /// d'éléments).
  final int? count;

  /// Vrai pour une rubrique repliable d'un appui (ouverte par défaut).
  final bool collapsible;

  @override
  State<_ChipLine> createState() => _ChipLineState();
}

class _ChipLineState extends State<_ChipLine> {
  bool _open = true;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final header = Row(
      children: <Widget>[
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: widget.color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Expanded(child: Text(widget.label, style: theme.textTheme.labelMedium)),
        if (widget.collapsible) ...<Widget>[
          if (!_open)
            Text(
              '${widget.count ?? widget.children.length}',
              style: theme.textTheme.labelMedium?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
          Icon(_open ? Icons.expand_less : Icons.expand_more, size: 20),
        ],
      ],
    );
    return Padding(
      padding: EdgeInsets.symmetric(vertical: widget.collapsible ? 2 : 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          if (widget.collapsible)
            Semantics(
              button: true,
              expanded: _open,
              child: InkWell(
                borderRadius: BorderRadius.circular(8),
                onTap: () => setState(() => _open = !_open),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: header,
                ),
              ),
            )
          else
            header,
          AnimatedSize(
            duration: const Duration(milliseconds: 180),
            alignment: Alignment.topCenter,
            child: !_open
                ? const SizedBox(width: double.infinity)
                : Padding(
                    padding: const EdgeInsets.only(top: 4, bottom: 4),
                    child: widget.children.isEmpty
                        ? Text(widget.empty, style: theme.textTheme.bodySmall)
                        : Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: widget.children,
                          ),
                  ),
          ),
        ],
      ),
    );
  }
}

/// Feuille « Importer de ma collection » : les Pokémon tagués dans la ligue
/// du team builder, avec recherche dans le nom, par ordre alphabétique.
class _ImportSheet extends StatefulWidget {
  const _ImportSheet({
    required this.rows,
    required this.taken,
    required this.current,
    required this.league,
  });

  final List<CollectionRow> rows;
  final Set<String> taken;
  final String? current;

  /// Ligue du team builder : seuls ses Pokémon sont proposés.
  final League league;

  @override
  State<_ImportSheet> createState() => _ImportSheetState();
}

class _ImportSheetState extends State<_ImportSheet> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final rows = filterAndSort(
      widget.rows,
      CollectionFilter(query: _query, league: widget.league),
      CollectionSort.name,
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  'Importer de ma collection',
                  style: theme.textTheme.titleMedium,
                ),
              ),
              Chip(
                avatar: const Icon(Icons.emoji_events_outlined, size: 18),
                label: Text(
                  'Ligue ${widget.league.label}',
                  key: const ValueKey<String>('import-board'),
                ),
                visualDensity: VisualDensity.compact,
              ),
            ],
          ),
        ),
        if (widget.rows.isEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            child: Text(
              'Ta collection est vide : enregistre d\'abord des Pokémon '
              'depuis l\'écran de rang.',
              style: theme.textTheme.bodyMedium,
            ),
          )
        else ...<Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: SearchField(
              key: const ValueKey<String>('import-search'),
              label: 'Rechercher un Pokémon',
              dense: true,
              onChanged: (v) => setState(() => _query = v),
            ),
          ),
          if (rows.isEmpty)
            Padding(
              key: const ValueKey<String>('import-empty'),
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              child: Text(
                'Aucun Pokémon tagué en ligue ${widget.league.label} ne '
                'correspond. La ligue se choisit en haut du team builder.',
                style: theme.textTheme.bodyMedium,
              ),
            )
          else
            Flexible(
              child: ListView.builder(
                shrinkWrap: true,
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                itemCount: rows.length,
                itemBuilder: (context, i) => _importTile(context, rows[i]),
              ),
            ),
        ],
      ],
    );
  }

  Widget _importTile(BuildContext context, CollectionRow row) {
    final e = row.entry;
    final inTeam = widget.taken.contains(e.id);
    final here = e.id == widget.current;
    return Opacity(
      opacity: inTeam ? 0.45 : 1,
      child: Card(
        key: ValueKey<String>('import-${e.id}'),
        margin: const EdgeInsets.only(bottom: 8),
        color: tileColor(context, row),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: tileBorder(context, row),
        ),
        child: ListTile(
          enabled: !inTeam,
          onTap: inTeam ? null : () => Navigator.of(context).pop(e),
          leading: TypeBadge(
            row.species.types.isEmpty
                ? PokeType.normal
                : row.species.types.first,
            size: 32,
          ),
          title: Text(row.species.nameFr),
          subtitle: Text(
            inTeam
                ? 'Déjà dans l\'équipe'
                : '${e.league.label} · rang ${formatGrouped(e.rank)}'
                    ' · ${e.iv.atk}/${e.iv.def}/${e.iv.sta}'
                    '${here ? ' · ici' : ''}',
          ),
          trailing: EntryAttributes(e),
        ),
      ),
    );
  }
}

/// Rubrique « Pires adversaires » du bilan : choix de la ligue et
/// adversaires de la méta qui battent le plus de membres de l'équipe.
class _ThreatsSection extends StatefulWidget {
  const _ThreatsSection({
    required this.team,
    required this.collection,
    required this.meta,
    this.openPokemon,
  });

  final TeamController team;
  final CollectionController collection;
  final MetaController meta;
  final OpenPokemon? openPokemon;

  @override
  State<_ThreatsSection> createState() => _ThreatsSectionState();
}

class _ThreatsSectionState extends State<_ThreatsSection> {
  /// Adversaires prêts pour les duels, par méta et ligue (coûteux).
  final Map<String, List<Fighter?>> _fighters = <String, List<Fighter?>>{};

  @override
  void initState() {
    super.initState();
    unawaited(widget.meta.ensureLoaded());
  }


  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.meta,
      builder: (context, _) {
        final theme = Theme.of(context);
        final slots = <TeamSlot>[
          for (final s in widget.team.slots)
            if (s.species != null) s,
        ];
        final board =
            widget.team.league ?? defaultTeamBoard(slots, widget.collection);
        final data = widget.meta.data;
        final foes = data == null
            ? const <MetaEntry>[]
            : (data.leagues[board] ?? const <MetaEntry>[]).take(50).toList();
        final collection = widget.collection;
        final members = data == null
            ? const <TeamCandidate>[]
            : <TeamCandidate>[
                for (final s in slots)
                  slotMember(s, board, data, collection),
              ];
        final threats = data == null || foes.isEmpty
            ? const <TeamThreat>[]
            : teamThreats(
                members,
                foes,
                opponentFighters: _fighters.putIfAbsent(
                  '${data.updated}|${board.key}',
                  () => <Fighter?>[
                    for (final o in foes)
                      metaFighter(
                        o,
                        board.league,
                        collection.repository,
                        collection.moves,
                      ),
                  ],
                ),
              );
        final String? message;
        if (data == null) {
          message = 'La méta PvPoke n\'est pas encore chargée.';
        } else if (foes.isEmpty) {
          message = 'Pas de méta pour cette ligue.';
        } else if (threats.isEmpty) {
          message = members.length == 1
              ? 'Aucun adversaire du top 50 ne bat ton Pokémon.'
              : 'Aucun adversaire du top 50 ne bat deux de tes Pokémon.';
        } else {
          message = null;
        }
        return _ChipLine(
          collapsible: true,
          label: 'Pires adversaires (top 50 ${board.label})',
          color: _bad,
          count: threats.length,
          children: <Widget>[
            // La ligue est celle choisie en haut du team builder.
            const Align(
              alignment: AlignmentDirectional.centerStart,
              child: InfoButton(
                threatsExplanation,
                key: ValueKey<String>('info-threats'),
              ),
            ),
            if (message != null)
              SizedBox(
                width: double.infinity,
                child: Text(message, style: theme.textTheme.bodySmall),
              ),
            for (var i = 0; i < threats.length && i < _threatsShown; i++)
              SizedBox(
                width: double.infinity,
                child: _ThreatRow(
                  key: ValueKey<String>('threat-$i'),
                  threat: threats[i],
                  members: members,
                  onTap: _openerFor(threats[i].opponent),
                ),
              ),
          ],
        );
      },
    );
  }

  /// Ouvre la fiche de l'adversaire, ou `null` si impossible.
  VoidCallback? _openerFor(MetaEntry opponent) {
    final open = widget.openPokemon;
    final name = opponent.species ?? opponent.name;
    final species = widget.collection.repository.findByName(name);
    if (open == null || species == null) return null;
    return () => open(context, species);
  }

}

class _ThreatRow extends StatelessWidget {
  const _ThreatRow({
    super.key,
    required this.threat,
    required this.members,
    this.onTap,
  });

  final TeamThreat threat;
  final List<TeamCandidate> members;

  /// Ouvre la fiche de l'adversaire, ou `null`.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final o = threat.opponent;
    final names = <String>[
      for (final i in threat.beaten) members[i].species,
    ].join(', ');
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: _threatBox(theme, o, names),
    );
  }

  Widget _threatBox(ThemeData theme, MetaEntry o, String names) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 8),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface.withValues(alpha: 0.7),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: <Widget>[
          for (final t in o.types)
            Padding(
              padding: const EdgeInsetsDirectional.only(end: 4),
              child: TypeBadge(t, size: 22),
            ),
          const SizedBox(width: 4),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  o.name,
                  style: theme.textTheme.bodyMedium
                      ?.copyWith(fontWeight: FontWeight.w600),
                ),
                Text(
                  'Méta n° ${o.rank} · bat $names',
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(
            '${threat.beaten.length}/${members.length}',
            style: theme.textTheme.titleSmall?.copyWith(
              color: _bad,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}

/// Membre de l'emplacement [slot] dans [board] : attaques choisies (sinon
/// celles de la méta, sinon probables), IV de la collection s'il en vient
/// (sinon rang 1 de la ligue).
TeamCandidate slotMember(
  TeamSlot slot,
  MetaLeague board,
  MetaSnapshot data,
  CollectionController collection,
) {
  final id = slot.collectionId;
  final entry = id == null ? null : collection.rowOf(id)?.entry;
  return threatMember(
    slot.species!,
    board,
    data,
    collection.moves,
    chosen: slot.moves,
    iv: entry?.iv,
    maxLevel: entry?.maxLevel ?? 50,
    shadow: entry?.shadow == ShadowState.shadow,
  );
}

/// Ligue des Pokémon importés s'ils en ont tous la même (sinon Super),
/// en version méga si l'équipe a une méga.
MetaLeague defaultTeamBoard(
  List<TeamSlot> slots,
  CollectionController collection,
) {
  MetaLeague? tagged;
  var same = true;
  for (final s in slots) {
    final id = s.collectionId;
    if (id == null) continue;
    final league = collection.rowOf(id)?.entry.league;
    final board = league == null ? null : metaLeagueOf(league);
    if (board == null) continue;
    if (tagged == null) {
      tagged = board;
    } else if (tagged != board) {
      same = false;
    }
  }
  final board = same && tagged != null ? tagged : MetaLeague.great;
  final hasMega = slots.any((s) => s.species?.isMega ?? false);
  return hasMega ? board.mega : board;
}
