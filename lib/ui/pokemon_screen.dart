import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../core/best_team.dart';
import '../core/collection.dart';
import '../core/evolution.dart';
import '../core/matchup_estimate.dart';
import '../core/meta.dart';
import '../core/moves.dart';
import '../core/poke_type.dart';
import '../core/species_repository.dart';
import '../state/collection_controller.dart';
import '../state/meta_controller.dart';
import 'format.dart';
import 'info_button.dart';
import 'move_label.dart';
import 'move_line.dart';
import 'pokemon_sprite.dart';
import 'role_chips.dart';
import 'type_badge.dart';
import 'type_chart_screen.dart';

/// Ouvre la fiche Pokémon d'une espèce.
typedef OpenPokemon = void Function(BuildContext context, Species species);

const Color _owned = Color(0xFFFFCB05);
const Color _ownedText = Color(0xFF1D2A5B);

/// Explication des meilleurs IV par ligue, dans la bulle « i ».
const String leaguesExplanation =
    'Rang 1 des IV dans chaque ligue (produit des stats, puis PC), au plus '
    'haut niveau sous la limite de PC, niveau 50 au plus, comme sur '
    'l\'accueil. Méta : rang dans tout le classement PvPoke de la ligue '
    '(« sur » : nombre de Pokémon classés), et celui de sa forme obscure si '
    'elle est classée. La Mini n\'a qu\'un classement, pas de fiche méta.';

/// Fiche Pokémon : stats, évolutions et leur coût, meilleurs IV par ligue,
/// attaques, défense, matchs de la méta et exemplaires de la collection.
class PokemonScreen extends StatefulWidget {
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

  /// Toutes les espèces (ligne évolutive, liens).
  final SpeciesRepository repository;

  /// Toutes les attaques.
  final MoveBook moves;

  /// Méta PvPoke, ou `null`.
  final MetaController? meta;

  /// Collection, ou `null` (rubrique absente).
  final CollectionController? collection;

  @override
  State<PokemonScreen> createState() => _PokemonScreenState();
}

class _PokemonScreenState extends State<PokemonScreen> {
  /// Ligue choisie pour les attaques et les matchs, ou `null` (par défaut).
  MetaLeague? _picked;

  /// Icônes shiny (en-tête et ligne évolutive).
  bool _shiny = false;

  /// Matchs estimés (coûteux), par méta et ligue.
  final Map<String, MatchupEstimate> _estimates = <String, MatchupEstimate>{};

  /// Matchs estimés si l'espèce n'est pas classée dans [board] et que la
  /// ligue a une méta.
  MatchupEstimate? _estimateFor(MetaSnapshot? data, MetaLeague board) {
    if (data == null || data.entryFor(_species.nameFr, board) != null) {
      return null;
    }
    if ((data.leagues[board] ?? const <MetaEntry>[]).isEmpty) return null;
    return _estimates.putIfAbsent(
      '${data.updated}|${board.key}',
      () => estimateMatchups(
        _species,
        board,
        data,
        widget.moves,
        widget.repository,
      ),
    );
  }

  Species get _species => widget.species;

  @override
  void initState() {
    super.initState();
    final meta = widget.meta;
    if (meta != null) unawaited(meta.ensureLoaded());
  }

  /// Ligues proposées : avec méga pour une méga, sinon sans.
  List<MetaLeague> get _boards => _species.isMega
      ? const <MetaLeague>[
          MetaLeague.megaGreat,
          MetaLeague.megaUltra,
          MetaLeague.megaMaster,
        ]
      : MetaLeague.bases;

  /// Première ligue où l'espèce est classée (Super sinon).
  MetaLeague _defaultBoard(MetaSnapshot? data) {
    for (final b in _boards) {
      if (data?.entryFor(_species.nameFr, b) != null) return b;
    }
    return _boards.first;
  }

  void _open(BuildContext context, Species species) {
    unawaited(
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => PokemonScreen(
            species: species,
            repository: widget.repository,
            moves: widget.moves,
            meta: widget.meta,
            collection: widget.collection,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final meta = widget.meta;
    final collection = widget.collection;
    return Scaffold(
      appBar: AppBar(title: Text(_species.nameFr)),
      body: SafeArea(
        child: ListenableBuilder(
          listenable: Listenable.merge(<Listenable?>[meta, collection]),
          builder: (context, _) {
            final data = meta?.data;
            final board = _picked ?? _defaultBoard(data);
            final rows = collection == null
                ? null
                : _rowsOf(collection.visibleRowsUnfiltered);
            final owned = <String>{
              for (final r
                  in collection?.visibleRowsUnfiltered ?? const <CollectionRow>[])
                r.species.nameFr,
            };
            return ListView(
              padding: const EdgeInsets.all(16),
              children: <Widget>[
                _Header(
                  species: _species,
                  shiny: _shiny,
                  onShiny: _species.sprite == null || !_species.spriteShiny
                      ? null
                      : () => setState(() => _shiny = !_shiny),
                ),
                const SizedBox(height: 14),
                _Rubric(
                  key: const ValueKey<String>('pokemon-evolutions'),
                  icon: Icons.account_tree_outlined,
                  title: 'Évolutions',
                  child: _EvolutionLine(
                    line: widget.repository.evolutionLine(_species),
                    current: _species,
                    shiny: _shiny,
                    onOpen: (s) => _open(context, s),
                  ),
                ),
                _Rubric(
                  key: const ValueKey<String>('pokemon-leagues'),
                  icon: Icons.emoji_events_outlined,
                  title: 'Meilleurs IV par ligue',
                  info: leaguesExplanation,
                  child: _LeagueGrid(species: _species, data: data),
                ),
                if (data != null && data.cups.isNotEmpty)
                  _Rubric(
                    key: const ValueKey<String>('pokemon-cups'),
                    icon: Icons.military_tech_outlined,
                    title: 'Coupes de la Ligue de combat',
                    info: cupsExplanation,
                    child: _Cups(species: _species, cups: data.cups),
                  ),
                _Rubric(
                  key: const ValueKey<String>('pokemon-roles'),
                  icon: Icons.groups_outlined,
                  title: 'Rôles en ${board.label}',
                  info: rolesExplanation,
                  child: switch (
                      data?.entryFor(_species.nameFr, board)?.roles) {
                    final r? => RoleBars(roles: r),
                    null => Text(
                        'Pas classé en ${board.label} : pas de rôles. Change de '
                        'ligue avec les puces des attaques.',
                        key: const ValueKey<String>('roles-none'),
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                  },
                ),
                _Rubric(
                  key: const ValueKey<String>('pokemon-moves'),
                  icon: Icons.flash_on_outlined,
                  title: 'Attaques',
                  child: _Moves(
                    species: _species,
                    moves: widget.moves,
                    boards: _boards,
                    board: board,
                    entry: data?.entryFor(_species.nameFr, board),
                    onBoard: (b) => setState(() => _picked = b),
                  ),
                ),
                DefenseCard(types: _species.types),
                const SizedBox(height: 12),
                _Rubric(
                  key: const ValueKey<String>('pokemon-matchups'),
                  icon: Icons.sports_kabaddi_outlined,
                  title: 'Matchs en ${board.label}',
                  child: _Matchups(
                    data: data,
                    board: board,
                    entry: data?.entryFor(_species.nameFr, board),
                    owned: owned,
                    estimate: _estimateFor(data, board),
                    onOpen: (name) {
                      final s = widget.repository.findByName(name);
                      if (s != null) _open(context, s);
                    },
                  ),
                ),
                if (rows != null)
                  _Rubric(
                    key: const ValueKey<String>('pokemon-collection'),
                    icon: Icons.catching_pokemon,
                    title: 'Dans ta collection',
                    child: _Owned(rows: rows),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }

  /// Exemplaires de l'espèce ; pour une méga, ceux de l'espèce de base qui
  /// l'ont cochée.
  List<CollectionRow> _rowsOf(List<CollectionRow> all) {
    final base = widget.repository.baseOf(_species);
    return <CollectionRow>[
      for (final r in all)
        if (r.species.nameFr == base.nameFr &&
            (!_species.isMega || r.entry.megaForms.contains(_species.nameFr)))
          r,
    ]..sort((a, b) {
        final byLeague = a.entry.league.index.compareTo(b.entry.league.index);
        return byLeague != 0 ? byLeague : a.entry.rank.compareTo(b.entry.rank);
      });
  }
}

/// Rubrique repliable d'un appui, ouverte par défaut.
class _Rubric extends StatefulWidget {
  const _Rubric({
    super.key,
    required this.icon,
    required this.title,
    required this.child,
    this.info,
  });

  final IconData icon;
  final String title;
  final Widget child;

  /// Explication dans un « i », ou `null`.
  final String? info;

  @override
  State<_Rubric> createState() => _RubricState();
}

class _RubricState extends State<_Rubric> {
  bool _open = true;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final info = widget.info;
    return Card(
      elevation: 0,
      color: scheme.surfaceContainerLow,
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 4, 8, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: Semantics(
                    button: true,
                    expanded: _open,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () => setState(() => _open = !_open),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: Row(
                          children: <Widget>[
                            CircleAvatar(
                              radius: 15,
                              backgroundColor: scheme.primaryContainer,
                              child: Icon(
                                widget.icon,
                                size: 17,
                                color: scheme.onPrimaryContainer,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                widget.title,
                                style: theme.textTheme.titleMedium
                                    ?.copyWith(fontWeight: FontWeight.w700),
                              ),
                            ),
                            Icon(
                              _open ? Icons.expand_less : Icons.expand_more,
                              size: 22,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                if (info != null) InfoButton(info),
              ],
            ),
            AnimatedSize(
              duration: const Duration(milliseconds: 180),
              alignment: Alignment.topCenter,
              child: _open
                  ? Padding(
                      padding: const EdgeInsetsDirectional.only(end: 4),
                      child: widget.child,
                    )
                  : const SizedBox(width: double.infinity),
            ),
          ],
        ),
      ),
    );
  }
}

/// Explication du PC max, dans la bulle « i ».
const String maxCpExplanation =
    'PC maximal avec des IV parfaits 15/15/15 (4★, 100 %) : au niveau 40, '
    'puis au niveau 50 (bonbons L). Le niveau 51 (meilleur ami) en ajoute '
    'un peu.';

class _Header extends StatelessWidget {
  const _Header({
    required this.species,
    required this.shiny,
    required this.onShiny,
  });

  final Species species;
  final bool shiny;

  /// Bascule normal/shiny, ou `null` sans icône shiny.
  final VoidCallback? onShiny;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final s = species;
    final first = typeColors[s.types.isEmpty ? PokeType.normal : s.types.first]!;
    final second = s.types.length > 1
        ? typeColors[s.types[1]]!
        : Color.lerp(first, Colors.white, 0.4)!;
    final dust = s.thirdMoveDust;
    final candy = s.thirdMoveCandy;
    final km = s.buddyDistance;
    return Container(
      key: const ValueKey<String>('pokemon-header'),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[
            first.withValues(alpha: dark ? 0.45 : 0.38),
            second.withValues(alpha: dark ? 0.22 : 0.16),
          ],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Stack(
                clipBehavior: Clip.none,
                children: <Widget>[
                  Container(
                    width: 124,
                    height: 124,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.white.withValues(alpha: dark ? 0.08 : 0.6),
                    ),
                    alignment: Alignment.center,
                    child: PokemonSprite(
                      s,
                      shiny: shiny,
                      size: 108,
                      imageKey: const ValueKey<String>('pokemon-sprite'),
                    ),
                  ),
                  Positioned(
                    right: -6,
                    bottom: -6,
                    child: IconButton.filledTonal(
                      key: const ValueKey<String>('sprite-shiny'),
                      tooltip: shiny ? 'Voir la forme normale' : 'Voir le shiny',
                      isSelected: shiny,
                      icon: const Icon(Icons.auto_awesome_outlined),
                      selectedIcon: const Icon(Icons.auto_awesome),
                      onPressed: onShiny,
                    ),
                  ),
                ],
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      'N° ${s.dex}',
                      style: theme.textTheme.labelLarge?.copyWith(
                        color: scheme.onSurfaceVariant,
                        letterSpacing: 0.5,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: <Widget>[for (final t in s.types) TypeChip(t)],
                    ),
                    const SizedBox(height: 10),
                    _StatBar(
                      key: const ValueKey<String>('stat-atk'),
                      label: 'Atq',
                      value: s.base.atk,
                      color: const Color(0xFFF08030),
                    ),
                    _StatBar(
                      key: const ValueKey<String>('stat-def'),
                      label: 'Déf',
                      value: s.base.def,
                      color: const Color(0xFF6890F0),
                    ),
                    _StatBar(
                      key: const ValueKey<String>('stat-sta'),
                      label: 'PV',
                      value: s.base.sta,
                      color: const Color(0xFF59B95C),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: <Widget>[
              Expanded(
                child: _MaxCpTile(
                  key: const ValueKey<String>('max-cp-40'),
                  level: 40,
                  cp: maxCp(s, 40),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _MaxCpTile(
                  key: const ValueKey<String>('max-cp-50'),
                  level: 50,
                  cp: maxCp(s, 50),
                ),
              ),
              const InfoButton(
                maxCpExplanation,
                key: ValueKey<String>('info-max-cp'),
              ),
            ],
          ),
          if ((dust != null && candy != null) || km != null) ...<Widget>[
            const SizedBox(height: 10),
            if (dust != null && candy != null)
              _InfoLine(
                icon: Icons.add_circle_outline,
                text: '2ᵉ attaque chargée : ${formatGrouped(dust)} poussières '
                    'et ${formatGrouped(candy)} bonbons',
              ),
            if (km != null)
              _InfoLine(
                icon: Icons.directions_walk,
                text: 'Copain : ${_formatKm(km)} km par bonbon',
              ),
          ],
        ],
      ),
    );
  }
}

class _StatBar extends StatelessWidget {
  const _StatBar({
    super.key,
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final int value;
  final Color color;

  /// Stat de base qui remplit la barre (rares au-delà : Leuphorie, méga).
  static const double _full = 320;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: <Widget>[
          SizedBox(
            width: 30,
            child: Text(label, style: theme.textTheme.labelMedium),
          ),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(
                value: (value / _full).clamp(0.04, 1.0),
                minHeight: 8,
                color: color,
                backgroundColor:
                    theme.colorScheme.onSurface.withValues(alpha: 0.08),
              ),
            ),
          ),
          SizedBox(
            width: 38,
            child: Text(
              '$value',
              textAlign: TextAlign.end,
              style: theme.textTheme.labelLarge
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }
}

class _MaxCpTile extends StatelessWidget {
  const _MaxCpTile({super.key, required this.level, required this.cp});

  final int level;
  final int cp;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface.withValues(alpha: 0.75),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            'PC max · niv. $level',
            style: theme.textTheme.labelSmall
                ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
          ),
          Text(
            formatGrouped(cp),
            style: theme.textTheme.titleLarge
                ?.copyWith(fontWeight: FontWeight.w800),
          ),
        ],
      ),
    );
  }
}

class _InfoLine extends StatelessWidget {
  const _InfoLine({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 2),
      child: Row(
        children: <Widget>[
          Icon(icon, size: 16, color: theme.colorScheme.onSurfaceVariant),
          const SizedBox(width: 6),
          Expanded(child: Text(text, style: theme.textTheme.bodySmall)),
        ],
      ),
    );
  }
}

String _formatKm(double km) => km == km.roundToDouble()
    ? km.toInt().toString()
    : km.toString().replaceAll('.', ',');

/// Stades suivants (sans les méga) d'un nœud de la ligne évolutive.
List<EvolutionNode> _stages(EvolutionNode node) => <EvolutionNode>[
      for (final c in node.children)
        if (!c.species.isMega) c,
    ];

/// Méga-évolutions de toute la ligne.
List<EvolutionNode> _megas(EvolutionNode node) => <EvolutionNode>[
      for (final c in node.children)
        if (c.species.isMega) c else ..._megas(c),
    ];

/// Ligne évolutive compacte : stades côte à côte, coût sur les flèches,
/// embranchements (Évoli) en cartes, méga en pastilles.
class _EvolutionLine extends StatelessWidget {
  const _EvolutionLine({
    required this.line,
    required this.current,
    required this.shiny,
    required this.onOpen,
  });

  final EvolutionNode line;
  final Species current;
  final bool shiny;
  final ValueChanged<Species> onOpen;

  @override
  Widget build(BuildContext context) {
    final megas = _megas(line);
    if (_stages(line).isEmpty && megas.isEmpty) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 4),
        child: Text(
          'N\'évolue pas.',
          style: Theme.of(context).textTheme.bodySmall,
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        _Branch(
          node: line,
          leading: false,
          current: current,
          shiny: shiny,
          onOpen: onOpen,
        ),
        if (megas.isNotEmpty) ...<Widget>[
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              for (final m in megas)
                _MegaChip(
                  species: m.species,
                  current: m.species.nameFr == current.nameFr,
                  shiny: shiny,
                  onOpen: onOpen,
                ),
            ],
          ),
        ],
      ],
    );
  }
}

/// Suite de stades à partir de [node] tant qu'il n'y a qu'une évolution,
/// puis les embranchements en cartes.
class _Branch extends StatelessWidget {
  const _Branch({
    required this.node,
    required this.leading,
    required this.current,
    required this.shiny,
    required this.onOpen,
  });

  final EvolutionNode node;

  /// Vrai pour commencer par la flèche qui mène à [node].
  final bool leading;
  final Species current;
  final bool shiny;
  final ValueChanged<Species> onOpen;

  Widget _node(EvolutionNode n) => _EvoNode(
        species: n.species,
        current: n.species.nameFr == current.nameFr,
        shiny: shiny,
        onOpen: onOpen,
      );

  @override
  Widget build(BuildContext context) {
    final chain = <Widget>[
      if (leading) _EvoArrow(via: node.via),
      _node(node),
    ];
    var n = node;
    while (true) {
      final next = _stages(n);
      if (next.length != 1) break;
      n = next.single;
      chain
        ..add(_EvoArrow(via: n.via))
        ..add(_node(n));
    }
    final branches = _stages(n);
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: chain,
          ),
        ),
        if (branches.length > 1)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: <Widget>[
                for (final b in branches)
                  Container(
                    padding: const EdgeInsets.fromLTRB(4, 4, 8, 4),
                    decoration: BoxDecoration(
                      color: scheme.surfaceContainerHighest
                          .withValues(alpha: 0.5),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: _Branch(
                      node: b,
                      leading: true,
                      current: current,
                      shiny: shiny,
                      onOpen: onOpen,
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

class _EvoNode extends StatelessWidget {
  const _EvoNode({
    required this.species,
    required this.current,
    required this.shiny,
    required this.onOpen,
  });

  final Species species;
  final bool current;
  final bool shiny;
  final ValueChanged<Species> onOpen;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return InkWell(
      key: ValueKey<String>('evo-${species.nameFr}'),
      borderRadius: BorderRadius.circular(14),
      onTap: current ? null : () => onOpen(species),
      child: SizedBox(
        width: 82,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(
            children: <Widget>[
              Container(
                width: 60,
                height: 60,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: current
                      ? scheme.primaryContainer
                      : scheme.surfaceContainerHighest.withValues(alpha: 0.7),
                  border: current
                      ? Border.all(color: scheme.primary, width: 2)
                      : null,
                ),
                child: PokemonSprite(species, shiny: shiny, size: 50),
              ),
              const SizedBox(height: 4),
              Text(
                species.nameFr,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.labelMedium?.copyWith(
                  fontWeight: current ? FontWeight.w800 : FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Flèche entre deux stades, avec le coût de l'évolution.
class _EvoArrow extends StatelessWidget {
  const _EvoArrow({required this.via});

  final Evolution? via;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final via = this.via;
    final candy = via?.candyLabel;
    final details = via?.details ?? const <String>[];
    return SizedBox(
      width: 96,
      child: Padding(
        padding: const EdgeInsets.only(top: 16),
        child: Column(
          children: <Widget>[
            Icon(
              Icons.arrow_forward_rounded,
              size: 20,
              color: theme.colorScheme.primary,
            ),
            if (candy != null)
              Text(
                candy,
                textAlign: TextAlign.center,
                style: theme.textTheme.labelMedium
                    ?.copyWith(fontWeight: FontWeight.w800),
              ),
            for (final d in details)
              Text(
                d,
                textAlign: TextAlign.center,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.labelSmall,
              ),
            if (candy == null && details.isEmpty)
              Text(
                'Coût inconnu',
                textAlign: TextAlign.center,
                style: theme.textTheme.labelSmall,
              ),
          ],
        ),
      ),
    );
  }
}

class _MegaChip extends StatelessWidget {
  const _MegaChip({
    required this.species,
    required this.current,
    required this.shiny,
    required this.onOpen,
  });

  final Species species;
  final bool current;
  final bool shiny;
  final ValueChanged<Species> onOpen;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final energy = species.megaEnergy;
    final next = species.megaEnergyNext;
    final move = species.megaMove;
    return InkWell(
      key: ValueKey<String>('evo-${species.nameFr}'),
      borderRadius: BorderRadius.circular(16),
      onTap: current ? null : () => onOpen(species),
      child: Container(
        padding: const EdgeInsets.fromLTRB(4, 4, 12, 4),
        decoration: BoxDecoration(
          color: _owned.withValues(alpha: current ? 0.45 : 0.22),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            PokemonSprite(species, shiny: shiny, size: 40),
            const SizedBox(width: 6),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(
                  species.nameFr,
                  style: theme.textTheme.labelLarge
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
                Text(
                  energy == null
                      ? 'Méga-évolution'
                      : next == null
                          ? '$energy énergie méga'
                          : '$energy énergie méga (ensuite $next)',
                  style: theme.textTheme.labelSmall,
                ),
                if (move != null)
                  Text(
                    'Avec l\'attaque $move',
                    style: theme.textTheme.labelSmall,
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Couleur de chaque ligue, comme dans le jeu.
const Map<League, Color> _leagueColors = <League, Color>{
  League.little: Color(0xFFE5578B),
  League.great: Color(0xFF2F7DE1),
  League.ultra: Color(0xFFE2A400),
  League.master: Color(0xFF8E4FD1),
};

class _LeagueGrid extends StatelessWidget {
  const _LeagueGrid({required this.species, required this.data});

  final Species species;
  final MetaSnapshot? data;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, constraints) {
          final two = constraints.maxWidth >= 330;
          final width =
              two ? (constraints.maxWidth - 8) / 2 : constraints.maxWidth;
          return Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              for (final l in League.values)
                SizedBox(
                  width: width,
                  child: _LeagueCard(species: species, league: l, data: data),
                ),
            ],
          );
        },
      );
}

class _LeagueCard extends StatelessWidget {
  const _LeagueCard({
    required this.species,
    required this.league,
    required this.data,
  });

  final Species species;
  final League league;
  final MetaSnapshot? data;

  String _metaText() {
    final data = this.data;
    final board = metaLeagueOf(league);
    final key = board == null
        ? league.key
        : (species.isMega ? board.mega : board).key;
    if (data == null) return 'Méta en chargement';
    final total = data.rankedCount(key);
    if (board == null && total == null) return 'Pas de méta en Mini';
    final normal = data.fullRankOf(species.nameFr, key);
    final shadow = data.fullRankOf('${species.nameFr} (Obscur)', key);
    if (normal == null && shadow == null) return 'Non classé';
    final of = total == null ? '' : ' sur ${formatGrouped(total)}';
    if (normal == null) return 'Méta : obscur n° ${formatGrouped(shadow!)}$of';
    final main = 'Méta n° ${formatGrouped(normal)}$of';
    return shadow == null ? main : '$main · obscur n° ${formatGrouped(shadow)}';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = _leagueColors[league]!;
    final b = leagueBest(species, league);
    final iv = b.iv;
    final meta = _metaText();
    final ranked = meta.startsWith('Méta');
    return Container(
      key: ValueKey<String>('league-${league.key}'),
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        border: Border.all(color: color.withValues(alpha: 0.45)),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(Icons.emoji_events, size: 16, color: color),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  league.label,
                  style: theme.textTheme.labelLarge
                      ?.copyWith(fontWeight: FontWeight.w800),
                ),
              ),
              Text(
                league.capLabel,
                style: theme.textTheme.labelSmall
                    ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            '${iv.atk}/${iv.def}/${iv.sta}',
            style: theme.textTheme.titleLarge
                ?.copyWith(fontWeight: FontWeight.w800),
          ),
          Text(
            'niv. ${formatLevel(b.level)} · ${formatGrouped(b.cp)} PC',
            style: theme.textTheme.bodySmall
                ?.copyWith(fontWeight: FontWeight.w600),
          ),
          Text(
            'Atq ${formatStat(b.atk)} · Déf ${formatStat(b.def)} · PV ${b.hp}',
            style: theme.textTheme.labelSmall,
          ),
          const SizedBox(height: 6),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            decoration: BoxDecoration(
              color: ranked
                  ? color.withValues(alpha: 0.25)
                  : theme.colorScheme.onSurface.withValues(alpha: 0.06),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              meta,
              style: theme.textTheme.labelSmall?.copyWith(
                fontWeight: ranked ? FontWeight.w700 : FontWeight.w400,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _BoardChips extends StatelessWidget {
  const _BoardChips({
    required this.boards,
    required this.board,
    required this.onBoard,
  });

  final List<MetaLeague> boards;
  final MetaLeague board;
  final ValueChanged<MetaLeague> onBoard;

  @override
  Widget build(BuildContext context) => Wrap(
        spacing: 6,
        runSpacing: 4,
        children: <Widget>[
          for (final b in boards)
            ChoiceChip(
              key: ValueKey<String>('moves-league-${b.key}'),
              visualDensity: VisualDensity.compact,
              avatar: b.isMega ? const Icon(Icons.bolt, size: 16) : null,
              label: Text(b.label),
              selected: b == board,
              onSelected: (_) => onBoard(b),
            ),
        ],
      );
}

/// Explication de la rubrique des rôles, dans un « i ».
const String rolesExplanation =
    'Notes PvPoke de 0 à 100 pour six rôles en combat : Ouvreur (premier '
    'envoyé), Relais (remplace un ouvreur en difficulté), Finisseur (fin de '
    'combat sans bouclier), Chargeur (profite d\'une avance d\'énergie), '
    'Attaquant (gagne avec moins de boucliers) et Régularité (dépend peu des '
    'feintes). Les deux meilleurs sont en gras. Ligue : celle des puces des '
    'attaques.';

/// Explication de la rubrique des coupes, dans un « i ».
const String cupsExplanation =
    'Rang dans tout le classement PvPoke de chaque coupe de la Ligue de '
    'combat GO où ce Pokémon est classé (sinon elle n\'apparaît pas). '
    'Flamme : coupe proposée en ce moment. Les règles de chaque coupe sont '
    'dans l\'onglet Méta, bouton « Coupes ».';

/// Rang de l'espèce dans chaque coupe où elle est classée.
class _Cups extends StatelessWidget {
  const _Cups({required this.species, required this.cups});

  final Species species;
  final List<MetaCup> cups;

  /// « n° 12 sur 340 · obscur n° 30 », ou `null` si pas classé.
  String? _rankText(MetaCup cup) {
    final normal = cup.rankOf(species.nameFr);
    final shadow = cup.rankOf('${species.nameFr} (Obscur)');
    if (normal == null && shadow == null) return null;
    final of = ' sur ${formatGrouped(cup.order.length)}';
    if (normal == null) return 'obscur n° ${formatGrouped(shadow!)}$of';
    final main = 'n° ${formatGrouped(normal)}$of';
    return shadow == null ? main : '$main · obscur n° ${formatGrouped(shadow)}';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final rows = <(MetaCup, String)>[
      for (final c in cups)
        if (_rankText(c) case final text?) (c, text),
    ];
    if (rows.isEmpty) {
      return Text(
        'Classé dans aucune coupe de PvPoke pour le moment.',
        key: const ValueKey<String>('cups-none'),
        style: theme.textTheme.bodySmall,
      );
    }
    return Column(
      children: <Widget>[
        for (final (cup, text) in rows)
          Padding(
            key: ValueKey<String>('cup-row-${cup.key}'),
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
              children: <Widget>[
                Icon(
                  cup.current
                      ? Icons.local_fire_department
                      : Icons.emoji_events_outlined,
                  size: 18,
                  color: cup.current
                      ? theme.colorScheme.tertiary
                      : theme.colorScheme.onSurfaceVariant,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '${cup.title} · ${cup.leagueLabel}',
                    key: ValueKey<String>('cup-title-${cup.key}'),
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: cup.current ? FontWeight.w700 : null,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  text,
                  key: ValueKey<String>('cup-rank-${cup.key}'),
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _Moves extends StatefulWidget {
  const _Moves({
    required this.species,
    required this.moves,
    required this.boards,
    required this.board,
    required this.entry,
    required this.onBoard,
  });

  final Species species;
  final MoveBook moves;
  final List<MetaLeague> boards;
  final MetaLeague board;
  final MetaEntry? entry;
  final ValueChanged<MetaLeague> onBoard;

  @override
  State<_Moves> createState() => _MovesState();
}

class _MovesState extends State<_Moves> {
  /// Immédiate choisie pour les compteurs d'énergie ; `null` : celle de la
  /// méta de la ligue, sinon la plus rentable.
  String? _fastId;

  @override
  void didUpdateWidget(_Moves old) {
    super.didUpdateWidget(old);
    if (old.board != widget.board || old.species != widget.species) {
      _fastId = null;
    }
  }

  Move? _fast() {
    final species = widget.species;
    final moves = widget.moves;
    for (final id in <String?>[_fastId, widget.entry?.fast.id]) {
      if (id != null && species.fastMoves.contains(id)) {
        if (moves[id] case final m?) return m;
      }
    }
    return bestFastMove(species, moves);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final species = widget.species;
    final moves = widget.moves;
    final board = widget.board;
    final entry = widget.entry;
    final fast = _fast();
    final counted = fast != null && fast.energyGain > 0 ? fast : null;
    final meta = <String>{
      if (entry != null) entry.fast.id,
      if (entry != null)
        for (final c in entry.charged) c.id,
    };
    Widget line(String id) {
      final m = moves[id];
      if (m == null) return const SizedBox.shrink();
      final moveLine = MoveLine(
        key: ValueKey<String>('move-$id'),
        move: m,
        label: moveLabel(m, species),
        bold: meta.contains(id),
        types: species.types,
        fast: m.isFast ? null : fast,
      );
      if (!m.isFast || counted == null) return moveLine;
      final selected = m.id == counted.id;
      // L'éclair choisit l'immédiate des compteurs ; la ligne ouvre le détail.
      return Row(
        children: <Widget>[
          IconButton(
            key: ValueKey<String>('fast-pick-$id'),
            tooltip: 'Compteurs avec cette attaque',
            visualDensity: VisualDensity.compact,
            isSelected: selected,
            icon: const Icon(Icons.bolt_outlined),
            selectedIcon: Icon(Icons.bolt, color: theme.colorScheme.primary),
            onPressed: () => setState(() => _fastId = id),
          ),
          Expanded(child: moveLine),
        ],
      );
    }

    final hasElite = species.eliteMoves.isNotEmpty;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        _BoardChips(
          boards: widget.boards,
          board: board,
          onBoard: widget.onBoard,
        ),
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text(
            entry == null
                ? 'Pas classé en ${board.label} : aucune attaque en gras.'
                : 'En gras : attaques conseillées par la méta ${board.label}.',
            style: theme.textTheme.bodySmall,
          ),
        ),
        if (counted != null)
          Row(
            children: <Widget>[
              Icon(
                Icons.bolt,
                size: 14,
                color: theme.colorScheme.onSurfaceVariant,
              ),
              const SizedBox(width: 2),
              Expanded(
                child: Text(
                  'Compteurs avec ${counted.nameFr} : touche l\'éclair d\'une '
                  'immédiate pour changer, la ligne pour le détail.',
                  key: const ValueKey<String>('energy-fast'),
                  style: theme.textTheme.bodySmall,
                ),
              ),
              const InfoButton(
                energyCountLegend,
                key: ValueKey<String>('info-energy-count'),
              ),
            ],
          ),
        const SizedBox(height: 6),
        Text('Immédiates', style: theme.textTheme.labelMedium),
        for (final id in species.fastMoves) line(id),
        const SizedBox(height: 6),
        Text('Chargées', style: theme.textTheme.labelMedium),
        for (final id in species.chargedMoves) line(id),
        if (hasElite)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(eliteLegend, style: theme.textTheme.bodySmall),
          ),
      ],
    );
  }
}

class _Matchups extends StatelessWidget {
  const _Matchups({
    required this.data,
    required this.board,
    required this.entry,
    required this.owned,
    required this.onOpen,
    this.estimate,
  });

  final MetaSnapshot? data;
  final MetaLeague board;
  final MetaEntry? entry;
  final Set<String> owned;
  final ValueChanged<String> onOpen;

  /// Matchs estimés quand l'espèce n'est pas classée dans la ligue.
  final MatchupEstimate? estimate;

  /// Adversaires affichés par groupe, au plus.
  static const int _shown = 8;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final entry = this.entry;
    if (data == null) {
      return Text(
        'La méta PvPoke n\'est pas encore chargée.',
        style: theme.textTheme.bodySmall,
      );
    }
    Widget group(String key, String title, List<String> names) => Padding(
          key: ValueKey<String>(key),
          padding: const EdgeInsets.only(bottom: 6),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(title, style: theme.textTheme.labelMedium),
              const SizedBox(height: 4),
              if (names.isEmpty)
                Text('Aucun', style: theme.textTheme.bodySmall)
              else
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: <Widget>[
                    for (final n in names) _matchChip(n),
                  ],
                ),
            ],
          ),
        );
    if (entry == null) {
      final e = estimate;
      if (e == null) {
        return Text(
          'Pas de méta pour cette ligue.',
          style: theme.textTheme.bodySmall,
        );
      }
      final moves = <String>[for (final m in e.moves) m.nameFr].join(' / ');
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  'Pas classé en ${board.label} : matchs estimés contre le '
                  'top 50. En jaune : tes Pokémon.',
                  style: theme.textTheme.bodySmall,
                ),
              ),
              InfoButton(
                'Estimation par le duel tour par tour de l\'appli (0, 1 et 2 '
                'boucliers, il faut en gagner deux), avec les meilleurs IV de '
                'la ligue et les attaques ${moves.isEmpty ? 'connues' : moves}'
                ' (celles de la méta d\'une autre ligue, sinon les plus '
                'rentables). Sans attaques, les types décident.',
                key: const ValueKey<String>('info-estimated-matchups'),
              ),
            ],
          ),
          const SizedBox(height: 6),
          group(
            'matchups-beats',
            'Bat',
            <String>[for (final o in e.beats.take(_shown)) o.name],
          ),
          group(
            'matchups-loses',
            'Perd contre',
            <String>[for (final o in e.losesTo.take(_shown)) o.name],
          ),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          'Méta n° ${entry.rank} en ${board.label}. En jaune : tes Pokémon.',
          style: theme.textTheme.bodySmall,
        ),
        const SizedBox(height: 6),
        group('matchups-beats', 'Bat', entry.bestMatchups),
        group('matchups-loses', 'Perd contre', entry.worstMatchups),
      ],
    );
  }

  Widget _matchChip(String name) {
    final plain = name.replaceAll(' (Obscur)', '');
    final mine = owned.contains(plain);
    return ActionChip(
      key: ValueKey<String>(mine ? 'match-owned-$name' : 'match-$name'),
      visualDensity: VisualDensity.compact,
      backgroundColor: mine ? _owned : null,
      label: Text(
        name,
        style: mine ? const TextStyle(color: _ownedText) : null,
      ),
      onPressed: () => onOpen(plain),
    );
  }
}

class _Owned extends StatelessWidget {
  const _Owned({required this.rows});

  final List<CollectionRow> rows;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (rows.isEmpty) {
      return Text(
        'Aucun dans ta collection.',
        style: theme.textTheme.bodySmall,
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        for (final r in rows)
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Text(
              '${r.entry.league.label} · rang ${formatGrouped(r.entry.rank)} · '
              'IV ${r.entry.iv.atk}/${r.entry.iv.def}/${r.entry.iv.sta}'
              '${r.entry.shadow == ShadowState.shadow ? ' · obscur' : ''}',
              style: theme.textTheme.bodyMedium,
            ),
          ),
      ],
    );
  }
}
