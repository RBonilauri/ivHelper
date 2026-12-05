import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../core/league.dart';
import '../core/meta.dart';
import '../core/moves.dart';
import '../core/poke_type.dart';
import '../core/roles.dart';
import '../core/species_repository.dart';
import '../state/meta_controller.dart';
import 'format.dart';
import 'move_line.dart';
import 'role_chips.dart';
import 'pokemon_sprite.dart';
import 'search_field.dart';
import 'type_badge.dart';
import 'type_filter_row.dart';
import 'info_button.dart';

const Color _owned = Color(0xFFFFCB05);
const Color _ownedText = Color(0xFF1D2A5B);

/// Actions proposées depuis la fiche d'un Pokémon de la méta.
class MetaActions {
  /// Crée les actions.
  const MetaActions({
    required this.checkIvs,
    required this.addToTeam,
    required this.isOwned,
    required this.ownedRank,
    this.moves,
    this.openPokemon,
    this.speciesOf,
  });

  /// Espèce exactement nommée (icône du Pokémon), ou `null`.
  final Species? Function(String name)? speciesOf;

  /// Espèce d'une entrée de la méta, pour son icône.
  Species? speciesFor(MetaEntry entry) =>
      speciesOf?.call(entry.species ?? entry.name.replaceFirst(' (Obscur)', ''));

  /// Ouvre la fiche Pokémon de l'espèce nommée, ou `null` (bouton absent).
  final void Function(BuildContext context, String speciesName)? openPokemon;

  /// Recueil des attaques (énergie et effets), s'il est connu.
  final MoveBook? moves;

  /// Meilleur rang d'un Pokémon de la collection correspondant à [entry]
  /// (même espèce, obscur ou non, tag de [league]), ou `null`.
  final int? Function(MetaEntry entry, MetaLeague league) ownedRank;

  /// Vrai si l'espèce nommée [name] est dans la collection.
  final bool Function(String name) isOwned;

  /// Ouvre le calcul du rang des IV pour cette entrée.
  final void Function(BuildContext context, MetaEntry entry) checkIvs;

  /// Ajoute cette entrée au team builder.
  final void Function(BuildContext context, MetaEntry entry) addToTeam;
}

/// Onglet Méta : classement PvPoke en Super, Hyper et Master.
class MetaScreen extends StatefulWidget {
  /// Crée l'onglet.
  const MetaScreen({
    super.key,
    required this.meta,
    required this.actions,
    this.collectionChanges,
  });

  /// Notifié quand la collection change (mise à jour des Pokémon possédés).
  final Listenable? collectionChanges;

  /// État de la méta.
  final MetaController meta;

  /// Actions de la fiche détaillée.
  final MetaActions actions;

  @override
  State<MetaScreen> createState() => _MetaScreenState();
}

class _MetaScreenState extends State<MetaScreen> {
  MetaLeague _league = MetaLeague.great;

  /// Vrai pour la variante méga de la ligue (méga-évolutions admises).
  bool _mega = false;

  /// Classement affiché : la ligue choisie ou sa variante méga.
  MetaLeague get _board => _mega ? _league.mega : _league;
  String _filter = '';
  Set<PokeType> _types = const <PokeType>{};
  Set<PokeType> _moveTypes = const <PokeType>{};
  bool _ownedOnly = false;
  Set<PokemonRole> _roles = const <PokemonRole>{};

  /// Vrai si le panneau des filtres (hors recherche) est ouvert.
  bool _filtersOpen = false;

  /// Nombre de filtres actifs du panneau.
  int get _activeFilters =>
      (_ownedOnly ? 1 : 0) +
      (_types.isEmpty ? 0 : 1) +
      (_moveTypes.isEmpty ? 0 : 1) +
      (_roles.isEmpty ? 0 : 1);

  /// Vrai pour afficher les coupes de la Ligue de combat au lieu des ligues.
  bool _cupMode = false;

  /// Coupe choisie (nom PvPoke) ; `null` : la première (celle du moment).
  String? _cupName;

  /// Limite de PC choisie pour une coupe jouée dans plusieurs ligues.
  int? _cupCp;

  /// Limites de PC qui ont au moins une coupe, croissantes.
  List<int> _cupCps(MetaSnapshot data) =>
      <int>{for (final c in data.cups) c.cp}.toList()..sort();

  /// Ligue des coupes affichée : celle choisie, sinon celle des ligues
  /// (Super, Hyper, Master), sinon celle de la coupe du moment, sinon Super,
  /// sinon la première ; `null` sans coupe classée.
  int? _cupLeague(MetaSnapshot data) {
    final cps = _cupCps(data);
    if (cps.isEmpty) return null;
    for (final cp in <int?>[_cupCp, _league.league.cpCap]) {
      if (cp != null && cps.contains(cp)) return cp;
    }
    for (final c in data.cups) {
      if (c.current) return c.cp;
    }
    return cps.contains(1500) ? 1500 : cps.first;
  }

  /// Coupes de la ligue affichée, dans l'ordre PvPoke (celles du moment en
  /// tête).
  List<MetaCup> _cupsOf(MetaSnapshot data) {
    final cp = _cupLeague(data);
    return <MetaCup>[
      for (final c in data.cups)
        if (c.cp == cp) c,
    ];
  }

  /// Coupe affichée : celle choisie si elle se joue dans cette ligue, sinon
  /// celle du moment, sinon la première ; `null` sans coupe classée.
  MetaCup? _cupOf(MetaSnapshot data) {
    final cups = _cupsOf(data);
    if (cups.isEmpty) return null;
    for (final c in cups) {
      if (c.name == _cupName) return c;
    }
    for (final c in cups) {
      if (c.current) return c;
    }
    return cups.first;
  }

  /// Choisit la ligue [cp] des coupes ; Super, Hyper et Master suivent aussi
  /// le choix de ligue hors coupes.
  void _pickCupLeague(int cp) => _show(() {
        _cupCp = cp;
        for (final l in MetaLeague.bases) {
          if (l.league.cpCap == cp) _league = l;
        }
      });

  /// Défilement de la liste, remis en haut au changement de classement.
  final ScrollController _scroll = ScrollController();

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    unawaited(widget.meta.ensureLoaded());
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Méta'),
        actions: <Widget>[
          // Date et état de la méta : dans la barre, pas dans la liste.
          ListenableBuilder(
            listenable: widget.meta,
            builder: (context, _) => switch (widget.meta.data) {
              final data? => InfoButton(
                  'Classement PvPoke · mis à jour le ${data.updatedFr}'
                  '${widget.meta.message != null && !widget.meta.messageIsError ? '\n${widget.meta.message}' : ''}',
                  key: const ValueKey<String>('info-meta-date'),
                  size: 22,
                ),
              null => const SizedBox.shrink(),
            },
          ),
          ListenableBuilder(
            listenable: widget.meta,
            builder: (context, _) => widget.meta.refreshing
                ? const Padding(
                    padding: EdgeInsets.all(16),
                    child: SizedBox.square(
                      dimension: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  )
                : IconButton(
                    tooltip: 'Vérifier les mises à jour',
                    icon: const Icon(Icons.refresh),
                    onPressed: () => unawaited(widget.meta.refresh()),
                  ),
          ),
        ],
      ),
      body: SafeArea(
        child: ListenableBuilder(
          listenable: Listenable.merge(<Listenable?>[
            widget.meta,
            widget.collectionChanges,
          ]),
          builder: (context, _) {
            final data = widget.meta.data;
            if (data == null) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: widget.meta.message == null
                      ? const CircularProgressIndicator()
                      : Text(widget.meta.message!, textAlign: TextAlign.center),
                ),
              );
            }
            final cup = _cupMode ? _cupOf(data) : null;
            final league = _cupMode
                ? cup?.entries ?? const <MetaEntry>[]
                : data.leagues[_board] ?? const <MetaEntry>[];
            // Ligue des Pokémon possédés : celle de même limite de PC que la
            // coupe (aucune en Mini).
            final owner = _cupMode ? cup?.league : _board;
            int? ownedRank(MetaEntry e) =>
                owner == null ? null : widget.actions.ownedRank(e, owner);
            // Tous les filtres sauf les rôles : base des nombres de rôles.
            final beforeRoles = filterMeta(
              league,
              query: _filter,
              types: _types,
              moveTypes: _moveTypes,
              keep: _ownedOnly ? (e) => ownedRank(e) != null : null,
            );
            final entries = filterMeta(beforeRoles, roles: _roles);
            return Column(
              children: <Widget>[
                _selector(theme, data, cup),
                Expanded(
                  child: ListView.builder(
              controller: _scroll,
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
              itemCount: entries.length + 1,
              itemBuilder: (context, i) {
                if (i == 0) {
                  return _header(
                    theme,
                    league,
                    cup: cup,
                    empty: entries.isEmpty,
                    beforeRoles: beforeRoles,
                  );
                }
                final e = entries[i - 1];
                return _MetaTile(
                  entry: e,
                  species: widget.actions.speciesFor(e),
                  ownedRank: ownedRank(e),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => MetaDetailScreen(
                        entry: e,
                        league: owner ?? MetaLeague.great,
                        boardLabel: cup == null
                            ? null
                            : '${cup.title} (${cup.leagueLabel})',
                        actions: widget.actions,
                      ),
                    ),
                  ),
                );
              },
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  /// Revient en haut de la liste après un changement de classement.
  void _show(VoidCallback change) {
    setState(change);
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  /// Choix du classement, toujours visible au-dessus de la liste : les trois
  /// ligues avec Méga et Coupes, ou les coupes sur une ligne.
  Widget _selector(ThemeData theme, MetaSnapshot data, MetaCup? cup) {
    final cupsChip = FilterChip(
      key: const ValueKey<String>('meta-cups'),
      avatar: const Icon(Icons.emoji_events_outlined, size: 18),
      label: const Text('Coupes'),
      tooltip: 'Coupes de la Ligue de combat GO',
      selected: _cupMode,
      showCheckmark: false,
      onSelected: (v) => _show(() => _cupMode = v),
    );
    return Material(
      key: const ValueKey<String>('meta-selector'),
      color: theme.colorScheme.surface,
      elevation: 1,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
        child: _cupMode
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  // D'abord la ligue, puis les coupes de cette ligue
                  // seulement (demandé par Pickles).
                  if (cup != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: SegmentedButton<int>(
                        key: const ValueKey<String>('cup-leagues'),
                        showSelectedIcon: false,
                        segments: <ButtonSegment<int>>[
                          for (final cp in _cupCps(data))
                            ButtonSegment<int>(
                              value: cp,
                              label: Text(
                                League.values
                                    .firstWhere(
                                      (l) => l.cpCap == cp,
                                      orElse: () => League.master,
                                    )
                                    .label,
                                key: ValueKey<String>('cup-league-$cp'),
                              ),
                            ),
                        ],
                        selected: <int>{cup.cp},
                        onSelectionChanged: (s) => _pickCupLeague(s.first),
                      ),
                    ),
                  Row(
                    children: <Widget>[
                      cupsChip,
                      const SizedBox(width: 8),
                      if (cup != null)
                        Expanded(
                          child: _CupPicker(
                            cups: _cupsOf(data),
                            cup: cup,
                            onPick: (name) => _show(() => _cupName = name),
                          ),
                        ),
                    ],
                  ),
                ],
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  SegmentedButton<MetaLeague>(
                    showSelectedIcon: false,
                    segments: <ButtonSegment<MetaLeague>>[
                      for (final l in MetaLeague.bases)
                        ButtonSegment<MetaLeague>(
                          value: l,
                          label: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: <Widget>[
                              Text(l.label),
                              Text(l.cap, style: theme.textTheme.labelSmall),
                            ],
                          ),
                        ),
                    ],
                    selected: <MetaLeague>{_league},
                    onSelectionChanged: (s) => _show(() {
                      _league = s.first;
                      _cupCp = null;
                    }),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    children: <Widget>[
                      FilterChip(
                        key: const ValueKey<String>('meta-mega'),
                        avatar: const Icon(Icons.bolt, size: 18),
                        label: Text(
                          _mega ? '${_board.label} (méga admises)' : 'Méga',
                        ),
                        tooltip: 'Classement avec les méga-évolutions admises',
                        selected: _mega,
                        showCheckmark: false,
                        onSelected: (v) => _show(() => _mega = v),
                      ),
                      cupsChip,
                    ],
                  ),
                ],
              ),
      ),
    );
  }

  Widget _header(
    ThemeData theme,
    List<MetaEntry> league, {
    required MetaCup? cup,
    required bool empty,
    required List<MetaEntry> beforeRoles,
  }) {
    final typeCounts = <PokeType, int>{};
    final moveCounts = <PokeType, int>{};
    for (final e in league) {
      for (final t in e.types) {
        typeCounts[t] = (typeCounts[t] ?? 0) + 1;
      }
      for (final t in <PokeType>{e.fast.type, for (final c in e.charged) c.type}) {
        moveCounts[t] = (moveCounts[t] ?? 0) + 1;
      }
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        if (_cupMode) ...<Widget>[
          if (cup == null)
            Text(
              'Aucune coupe de la Ligue de combat classée par PvPoke pour le '
              'moment.',
              key: const ValueKey<String>('cups-empty'),
              style: theme.textTheme.bodyMedium,
            )
          else ...<Widget>[
            CupRules(cup: cup),
          ],
        ],
        if (widget.meta.message != null && widget.meta.messageIsError)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              widget.meta.message!,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.error,
              ),
            ),
          ),
        const SizedBox(height: 8),
        // Recherche toujours visible ; les autres filtres dans un panneau
        // replié par défaut (demandé par Pickles).
        Row(
          children: <Widget>[
            Expanded(
              child: SearchField(
                label: 'Filtrer par nom',
                dense: true,
                onChanged: (v) => setState(() => _filter = v),
              ),
            ),
            const SizedBox(width: 8),
            Badge(
              isLabelVisible: _activeFilters > 0,
              label: Text('$_activeFilters'),
              child: FilledButton.tonalIcon(
                key: const ValueKey<String>('meta-filters-toggle'),
                onPressed: () => setState(() => _filtersOpen = !_filtersOpen),
                icon: Icon(_filtersOpen ? Icons.expand_less : Icons.tune),
                label: const Text('Filtres'),
              ),
            ),
          ],
        ),
        AnimatedSize(
          duration: const Duration(milliseconds: 200),
          alignment: Alignment.topCenter,
          child: !_filtersOpen
              ? const SizedBox(width: double.infinity)
              : Card(
                  margin: const EdgeInsets.only(top: 8),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        FilterChip(
                          key: const ValueKey<String>('meta-owned'),
                          avatar:
                              const Icon(Icons.check_circle_outline, size: 18),
                          label: Text(
                            'Possédés en ${_cupMode ? cup?.leagueLabel ?? 'Super' : _board.label}',
                          ),
                          selected: _ownedOnly,
                          onSelected: (on) => setState(() => _ownedOnly = on),
                        ),
                        const SizedBox(height: 8),
                        TypeFilterRow(
                          title: 'Types du Pokémon',
                          hint: 'Types du Pokémon (touche pour filtrer)',
                          keyPrefix: 'meta-type',
                          counts: typeCounts,
                          selected: _types,
                          onChanged: (s) => setState(() => _types = s),
                        ),
                        const SizedBox(height: 4),
                        TypeFilterRow(
                          title: "Types d'attaque",
                          hint: "Types d'attaque (jeu recommandé)",
                          keyPrefix: 'meta-move',
                          counts: moveCounts,
                          selected: _moveTypes,
                          onChanged: (s) => setState(() => _moveTypes = s),
                        ),
                        if (league.any((e) => e.roles != null)) ...<Widget>[
                          const SizedBox(height: 4),
                          RoleFilterRow(
                            keyPrefix: 'meta-role',
                            infoKey: 'info-meta-role-filter',
                            boardLabel: cup == null ? _board.label : cup.title,
                            // Nombres selon les autres filtres, zéros compris.
                            counts: roleCounts(<RoleScores?>[
                              for (final e in beforeRoles) e.roles,
                            ]),
                            selected: _roles,
                            onChanged: (s) => setState(() => _roles = s),
                          ),
                        ],
                        if (_activeFilters > 0)
                          Align(
                            alignment: AlignmentDirectional.centerEnd,
                            child: TextButton.icon(
                              key: const ValueKey<String>('meta-filters-clear'),
                              onPressed: () => setState(() {
                                _ownedOnly = false;
                                _types = const <PokeType>{};
                                _moveTypes = const <PokeType>{};
                                _roles = const <PokemonRole>{};
                              }),
                              icon: const Icon(Icons.filter_alt_off, size: 18),
                              label: const Text('Effacer les filtres'),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
        ),
        // Même espace avant la liste, filtres repliés ou ouverts.
        const SizedBox(height: 12),
        if (empty)
          Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              'Aucun Pokémon ne correspond à ces filtres.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium,
            ),
          ),
      ],
    );
  }
}

class _MetaTile extends StatelessWidget {
  const _MetaTile({
    required this.entry,
    required this.species,
    required this.ownedRank,
    required this.onTap,
  });

  final MetaEntry entry;
  final int? ownedRank;
  final VoidCallback onTap;

  /// Espèce de l'entrée (icône), ou `null`.
  final Species? species;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final score = entry.score;
    final owned = ownedRank;
    final tint = entry.types.isEmpty
        ? theme.colorScheme.outlineVariant
        : typeColors[entry.types.first]!.withValues(alpha: 0.6);
    return Card(
      key: ValueKey<String>('meta-${entry.rank}'),
      margin: const EdgeInsets.only(bottom: 8),
      color: typeTint(context, entry.types),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: owned != null
            ? const BorderSide(color: _owned, width: 3)
            : BorderSide(color: tint),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: <Widget>[
              SizedBox(
                width: 34,
                child: Text(
                  '${entry.rank}',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              Container(
                width: 52,
                height: 52,
                margin: const EdgeInsetsDirectional.only(end: 10),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: theme.colorScheme.surface.withValues(alpha: 0.7),
                ),
                child: PokemonSprite(species, size: 46),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Flexible(
                          child: Text(
                            entry.name,
                            style: theme.textTheme.titleSmall,
                          ),
                        ),
                        for (final t in entry.types)
                          Padding(
                            padding: const EdgeInsetsDirectional.only(start: 4),
                            child: TypeBadge(t, size: 20),
                          ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      <String>[
                        entry.fast.label,
                        for (final c in entry.charged) c.label,
                      ].join(' · '),
                      style: theme.textTheme.bodySmall,
                    ),
                    if (owned != null) ...<Widget>[
                      const SizedBox(height: 6),
                      Container(
                        key: const ValueKey<String>('owned-badge'),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: _owned,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            const Icon(
                              Icons.check_circle,
                              size: 14,
                              color: _ownedText,
                            ),
                            const SizedBox(width: 4),
                            // Écran étroit ou grande police : le texte passe
                            // à la ligne dans le fond jaune au lieu d'en
                            // sortir.
                            Flexible(
                              child: Text(
                                'Dans ta collection · rang ${formatGrouped(owned)}',
                                style: const TextStyle(
                                  color: _ownedText,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              if (score != null)
                Text(
                  score.toStringAsFixed(1).replaceAll('.', ','),
                  style: theme.textTheme.titleSmall,
                ),
              const Icon(Icons.chevron_right),
            ],
          ),
        ),
      ),
    );
  }
}

/// Fiche d'un Pokémon de la méta.
class MetaDetailScreen extends StatelessWidget {
  /// Crée la fiche de [entry] dans [league].
  const MetaDetailScreen({
    super.key,
    required this.entry,
    required this.league,
    required this.actions,
    this.boardLabel,
  });

  /// Nom du classement affiché à la place de la ligue (« Coupe Rétro
  /// (Super) »), ou `null`.
  final String? boardLabel;

  /// Pokémon affiché.
  final MetaEntry entry;

  /// Ligue du classement.
  final MetaLeague league;

  /// Actions proposées.
  final MetaActions actions;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final score = entry.score;
    return Scaffold(
      appBar: AppBar(
        title: Text(entry.name),
        actions: <Widget>[
          if (actions.openPokemon case final open?)
            IconButton(
              key: const ValueKey<String>('meta-open-pokemon'),
              tooltip: 'Fiche Pokémon',
              icon: const Icon(Icons.menu_book_outlined),
              onPressed: () => open(context, entry.species ?? entry.name),
            ),
          const InfoButton(
            'Source : classement général PvPoke (pvpoke.com).',
            key: ValueKey<String>('info-meta-source'),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: <Widget>[
            Row(
              children: <Widget>[
                PokemonSprite(actions.speciesFor(entry), size: 80),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        '${boardLabel ?? league.label} · rang ${entry.rank}',
                        key: const ValueKey<String>('meta-detail-board'),
                        style: theme.textTheme.titleMedium,
                      ),
                      if (score != null)
                        Text(
                          'Note ${score.toStringAsFixed(1).replaceAll('.', ',')} / 100',
                          style: theme.textTheme.bodySmall,
                        ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        children: <Widget>[
                          for (final t in entry.types) TypeBadge(t, size: 32),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (entry.roles case final r?) ...<Widget>[
              const SizedBox(height: 10),
              RoleChips(roles: r, boardLabel: boardLabel ?? league.label),
            ],
            const SizedBox(height: 20),
            Row(
              children: <Widget>[
                Flexible(
                  child: Text(
                    'Attaques recommandées',
                    style: theme.textTheme.titleSmall,
                  ),
                ),
                const InfoButton(
                  damageLegend,
                  key: ValueKey<String>('info-damage'),
                ),
              ],
            ),
            const SizedBox(height: 4),
            _MoveGroup(
              label: 'Immédiate',
              moves: <MetaMove>[entry.fast],
              book: actions.moves,
              types: entry.types,
            ),
            _MoveGroup(
              label: 'Chargée(s)',
              moves: entry.charged,
              book: actions.moves,
              types: entry.types,
              fast: actions.moves?[entry.fast.id],
            ),
            if (<MetaMove>[entry.fast, ...entry.charged].any((m) => m.elite))
              ...<Widget>[const SizedBox(height: 10), Text(
                '* attaque d\'événement (Élite)',
                style: theme.textTheme.bodySmall,
              )],
            const SizedBox(height: 16),
            _NameList(
              info: <String>[...entry.bestMatchups, ...entry.worstMatchups]
                      .any(actions.isOwned)
                  ? 'En jaune : tu l\'as dans ta collection'
                  : null,
              title: 'Meilleurs matchs',
              icon: Icons.thumb_up_alt_outlined,
              color: const Color(0xFF2EAD74),
              names: entry.bestMatchups,
              isOwned: actions.isOwned,
            ),
            _NameList(
              title: 'Pires adversaires',
              icon: Icons.thumb_down_alt_outlined,
              color: const Color(0xFFE5484D),
              names: entry.worstMatchups,
              isOwned: actions.isOwned,
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: entry.species == null
                  ? null
                  : () => actions.checkIvs(context, entry),
              icon: const Icon(Icons.leaderboard),
              label: const Text('Voir le rang de mes IV'),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: entry.species == null
                  ? null
                  : () => actions.addToTeam(context, entry),
              icon: const Icon(Icons.group_add),
              label: const Text('Ajouter à mon équipe'),
            ),
          ],
        ),
      ),
    );
  }
}

class _MoveGroup extends StatelessWidget {
  const _MoveGroup({
    required this.label,
    required this.moves,
    required this.book,
    required this.types,
    this.fast,
  });

  final String label;
  final List<MetaMove> moves;
  final MoveBook? book;

  /// Immédiate de la méta, pour les compteurs d'énergie des chargées.
  final Move? fast;

  /// Types du Pokémon, pour les dégâts de base.
  final List<PokeType> types;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (moves.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text(
            label,
            style: theme.textTheme.labelSmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
        for (final m in moves)
          MoveLine(
            move: book?[m.id] ??
                Move(
                  id: m.id,
                  nameFr: m.nameFr,
                  type: m.type,
                  isFast: label == 'Immédiate',
                  power: m.power,
                ),
            label: m.label,
            types: types,
            fast: fast,
          ),
      ],
    );
  }
}

class _NameList extends StatelessWidget {
  const _NameList({
    required this.title,
    required this.icon,
    required this.color,
    required this.names,
    required this.isOwned,
    this.info,
  });

  /// Explication dans un « i » à côté du titre, ou `null`.
  final String? info;
  final String title;
  final IconData icon;
  final Color color;
  final List<String> names;
  final bool Function(String name) isOwned;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (names.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(icon, size: 18, color: color),
              const SizedBox(width: 6),
              Flexible(
                child: Text(title, style: theme.textTheme.titleSmall),
              ),
              if (info != null)
                InfoButton(info!, key: const ValueKey<String>('info-owned')),
            ],
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: <Widget>[
              for (final n in names)
                if (isOwned(n))
                  Chip(
                    key: ValueKey<String>('owned-$n'),
                    avatar: const Icon(
                      Icons.check_circle,
                      size: 18,
                      color: _ownedText,
                    ),
                    label: Text(
                      n,
                      style: const TextStyle(
                        color: _ownedText,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    backgroundColor: _owned,
                    visualDensity: VisualDensity.compact,
                    side: BorderSide(color: color),
                  )
                else
                  Chip(
                    label: Text(n),
                    visualDensity: VisualDensity.compact,
                    side: BorderSide(color: color.withValues(alpha: 0.5)),
                  ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Règles d'une coupe, repliées par défaut sous une ligne de titre (avec
/// « En cours » pour celle du moment).
class CupRules extends StatefulWidget {
  /// Crée la carte des règles de [cup].
  const CupRules({required this.cup, super.key});

  /// Coupe affichée.
  final MetaCup cup;

  @override
  State<CupRules> createState() => _CupRulesState();
}

class _CupRulesState extends State<CupRules> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cup = widget.cup;
    return Card(
      key: const ValueKey<String>('cup-rules'),
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          InkWell(
            key: const ValueKey<String>('cup-rules-toggle'),
            onTap: () => setState(() => _open = !_open),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 10, 10, 10),
              child: Row(
                children: <Widget>[
                  const Icon(Icons.emoji_events, size: 18),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      '${cup.title} · ${cup.leagueLabel}',
                      style: theme.textTheme.titleSmall,
                    ),
                  ),
                  if (cup.current)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.tertiaryContainer,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        'En cours',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: theme.colorScheme.onTertiaryContainer,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  const SizedBox(width: 6),
                  Text('Règles', style: theme.textTheme.labelMedium),
                  Icon(_open ? Icons.expand_less : Icons.expand_more),
                ],
              ),
            ),
          ),
          if (_open)
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  for (final rule in cup.rules)
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Padding(
                            padding: const EdgeInsets.only(top: 3, right: 6),
                            child: Icon(
                              Icons.circle,
                              size: 6,
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                          Expanded(
                            child: Text(rule, style: theme.textTheme.bodySmall),
                          ),
                        ],
                      ),
                    ),
                  const SizedBox(height: 4),
                  Text(
                    'Classement PvPoke de ${formatGrouped(cup.order.length)} '
                    'Pokémon admis.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// Bouton compact qui montre la coupe choisie et ouvre la liste des coupes
/// (une entrée par coupe, celle du moment en tête avec une flamme).
class _CupPicker extends StatelessWidget {
  const _CupPicker({
    required this.cups,
    required this.cup,
    required this.onPick,
  });

  /// Coupes de la ligue affichée.
  final List<MetaCup> cups;

  /// Coupe affichée.
  final MetaCup cup;

  /// Appelé avec le nom PvPoke de la coupe choisie.
  final ValueChanged<String> onPick;

  static Widget _icon(ThemeData theme, bool current) => Icon(
        current ? Icons.local_fire_department : Icons.emoji_events_outlined,
        size: 20,
        color: current
            ? theme.colorScheme.tertiary
            : theme.colorScheme.onSurfaceVariant,
      );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return PopupMenuButton<String>(
      key: const ValueKey<String>('cup-picker'),
      tooltip: 'Choisir la coupe',
      initialValue: cup.name,
      onSelected: onPick,
      itemBuilder: (_) => <PopupMenuEntry<String>>[
        for (final c in cups)
          PopupMenuItem<String>(
            value: c.name,
            child: Row(
              key: ValueKey<String>('cup-${c.name}'),
              children: <Widget>[
                _icon(theme, c.current),
                const SizedBox(width: 10),
                Expanded(child: Text(c.title)),
              ],
            ),
          ),
      ],
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          border: Border.all(color: theme.colorScheme.outline),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: <Widget>[
            _icon(theme, cup.current),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                cup.title,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.titleSmall,
              ),
            ),
            const Icon(Icons.arrow_drop_down),
          ],
        ),
      ),
    );
  }
}
