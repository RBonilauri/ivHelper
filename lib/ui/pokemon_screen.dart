import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../core/best_team.dart';
import '../core/collection.dart';
import '../core/evolution.dart';
import '../core/league.dart';
import '../core/meta.dart';
import '../core/moves.dart';
import '../core/species_repository.dart';
import '../state/collection_controller.dart';
import '../state/meta_controller.dart';
import 'format.dart';
import 'info_button.dart';
import 'move_label.dart';
import 'move_line.dart';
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
    'l\'accueil. Méta : rang PvPoke de l\'espèce, et de sa forme obscure si '
    'elle est classée.';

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
                _Header(species: _species),
                const SizedBox(height: 12),
                _Rubric(
                  key: const ValueKey<String>('pokemon-evolutions'),
                  title: 'Évolutions',
                  child: _EvolutionTree(
                    line: widget.repository.evolutionLine(_species),
                    current: _species,
                    onOpen: (s) => _open(context, s),
                  ),
                ),
                _Rubric(
                  key: const ValueKey<String>('pokemon-leagues'),
                  title: 'Meilleurs IV par ligue',
                  info: leaguesExplanation,
                  child: Column(
                    children: <Widget>[
                      for (final l in League.values)
                        _LeagueRow(species: _species, league: l, data: data),
                    ],
                  ),
                ),
                _Rubric(
                  key: const ValueKey<String>('pokemon-moves'),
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
                  title: 'Matchs en ${board.label}',
                  child: _Matchups(
                    data: data,
                    board: board,
                    entry: data?.entryFor(_species.nameFr, board),
                    owned: owned,
                    onOpen: (name) {
                      final s = widget.repository.findByName(name);
                      if (s != null) _open(context, s);
                    },
                  ),
                ),
                if (rows != null)
                  _Rubric(
                    key: const ValueKey<String>('pokemon-collection'),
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
    required this.title,
    required this.child,
    this.info,
  });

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
    final info = widget.info;
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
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
                      borderRadius: BorderRadius.circular(8),
                      onTap: () => setState(() => _open = !_open),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: Row(
                          children: <Widget>[
                            Expanded(
                              child: Text(
                                widget.title,
                                style: theme.textTheme.titleMedium,
                              ),
                            ),
                            Icon(
                              _open ? Icons.expand_less : Icons.expand_more,
                              size: 20,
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
                  ? widget.child
                  : const SizedBox(width: double.infinity),
            ),
          ],
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.species});

  final Species species;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final s = species;
    final dust = s.thirdMoveDust;
    final candy = s.thirdMoveCandy;
    final km = s.buddyDistance;
    return Card(
      key: const ValueKey<String>('pokemon-header'),
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            for (final t in s.types)
              Padding(
                padding: const EdgeInsetsDirectional.only(end: 6),
                child: TypeBadge(t, size: 40),
              ),
            const SizedBox(width: 6),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text('N° ${s.dex}', style: theme.textTheme.titleSmall),
                  Text(
                    s.types.map((t) => t.nameFr).join(' / '),
                    style: theme.textTheme.bodySmall,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Atq ${s.base.atk} · Déf ${s.base.def} · PV ${s.base.sta}',
                    style: theme.textTheme.bodyMedium
                        ?.copyWith(fontWeight: FontWeight.w600),
                  ),
                  if (dust != null && candy != null)
                    Text(
                      '2ᵉ attaque chargée : ${formatGrouped(dust)} poussières '
                      'et ${formatGrouped(candy)} bonbons',
                      style: theme.textTheme.bodySmall,
                    ),
                  if (km != null)
                    Text(
                      'Copain : ${_formatKm(km)} km par bonbon',
                      style: theme.textTheme.bodySmall,
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

String _formatKm(double km) => km == km.roundToDouble()
    ? km.toInt().toString()
    : km.toString().replaceAll('.', ',');

class _EvolutionTree extends StatelessWidget {
  const _EvolutionTree({
    required this.line,
    required this.current,
    required this.onOpen,
  });

  final EvolutionNode line;
  final Species current;
  final ValueChanged<Species> onOpen;

  @override
  Widget build(BuildContext context) {
    if (line.children.isEmpty) {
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
      children: _rows(line, 0),
    );
  }

  List<Widget> _rows(EvolutionNode node, int depth) => <Widget>[
        _EvolutionRow(
          node: node,
          depth: depth,
          current: node.species.nameFr == current.nameFr,
          onOpen: onOpen,
        ),
        for (final c in node.children) ..._rows(c, depth + 1),
      ];
}

class _EvolutionRow extends StatelessWidget {
  const _EvolutionRow({
    required this.node,
    required this.depth,
    required this.current,
    required this.onOpen,
  });

  final EvolutionNode node;
  final int depth;
  final bool current;
  final ValueChanged<Species> onOpen;

  /// Coût affiché au-dessus du stade : bonbons et conditions, énergie méga.
  List<(String, bool)> get _costs {
    final s = node.species;
    final via = node.via;
    if (via != null) {
      final candy = via.candyLabel;
      final details = via.details;
      if (candy == null && details.isEmpty) {
        return const <(String, bool)>[('Coût inconnu', false)];
      }
      return <(String, bool)>[
        if (candy != null) (candy, true),
        for (final d in details) (d, false),
      ];
    }
    if (!s.isMega) return const <(String, bool)>[];
    final energy = s.megaEnergy;
    final next = s.megaEnergyNext;
    final move = s.megaMove;
    return <(String, bool)>[
      if (energy != null)
        (
          next == null
              ? '$energy énergie méga'
              : '$energy énergie méga (ensuite $next)',
          true,
        )
      else
        ('Méga-évolution', true),
      if (move != null) ('Avec l\'attaque $move', false),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final s = node.species;
    final costs = _costs;
    return Padding(
      padding: EdgeInsetsDirectional.only(start: depth * 18.0, bottom: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          if (costs.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 2),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Icon(
                    s.isMega && node.via == null
                        ? Icons.bolt
                        : Icons.subdirectory_arrow_right,
                    size: 18,
                    color: theme.colorScheme.primary,
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 2,
                      children: <Widget>[
                        for (final (text, strong) in costs)
                          Text(
                            text,
                            style: strong
                                ? theme.textTheme.bodySmall
                                    ?.copyWith(fontWeight: FontWeight.w700)
                                : theme.textTheme.bodySmall,
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          InkWell(
            key: ValueKey<String>('evo-${s.nameFr}'),
            borderRadius: BorderRadius.circular(8),
            onTap: current ? null : () => onOpen(s),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: current
                    ? theme.colorScheme.primaryContainer
                    : theme.colorScheme.surfaceContainerHighest
                        .withValues(alpha: 0.5),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  for (final t in s.types)
                    Padding(
                      padding: const EdgeInsetsDirectional.only(end: 4),
                      child: TypeBadge(t, size: 20),
                    ),
                  Text(
                    s.nameFr,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: current ? FontWeight.w800 : FontWeight.w500,
                    ),
                  ),
                  if (!current) ...<Widget>[
                    const SizedBox(width: 2),
                    const Icon(Icons.chevron_right, size: 18),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _LeagueRow extends StatelessWidget {
  const _LeagueRow({
    required this.species,
    required this.league,
    required this.data,
  });

  final Species species;
  final League league;
  final MetaSnapshot? data;

  String _metaText() {
    var board = metaLeagueOf(league);
    if (board == null) return 'Pas de méta en Mini';
    if (species.isMega) board = board.mega;
    final data = this.data;
    if (data == null) return 'Méta en chargement';
    int? normal;
    int? shadow;
    for (final e in data.leagues[board] ?? const <MetaEntry>[]) {
      if (e.species != species.nameFr) continue;
      if (e.shadow) {
        shadow ??= e.rank;
      } else {
        normal ??= e.rank;
      }
    }
    if (normal == null && shadow == null) return 'Hors méta';
    if (normal == null) return 'Méta : obscur n° $shadow';
    if (shadow == null) return 'Méta n° $normal';
    return 'Méta n° $normal · obscur n° $shadow';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final b = leagueBest(species, league);
    final iv = b.iv;
    return Container(
      key: ValueKey<String>('league-${league.key}'),
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            '${league.label} (${league.capLabel})',
            style: theme.textTheme.labelLarge
                ?.copyWith(fontWeight: FontWeight.w700),
          ),
          Text(
            '${iv.atk}/${iv.def}/${iv.sta} · niv. ${formatLevel(b.level)} · '
            '${formatGrouped(b.cp)} PC',
            style: theme.textTheme.bodyMedium,
          ),
          Text(
            'Atq ${formatStat(b.atk)} · Déf ${formatStat(b.def)} · PV ${b.hp}',
            style: theme.textTheme.bodySmall,
          ),
          Text(_metaText(), style: theme.textTheme.bodySmall),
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

class _Moves extends StatelessWidget {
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
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final entry = this.entry;
    final meta = <String>{
      if (entry != null) entry.fast.id,
      if (entry != null)
        for (final c in entry.charged) c.id,
    };
    Widget line(String id) {
      final m = moves[id];
      if (m == null) return const SizedBox.shrink();
      return MoveLine(
        key: ValueKey<String>('move-$id'),
        move: m,
        label: moveLabel(m, species),
        bold: meta.contains(id),
        types: species.types,
      );
    }

    final hasElite = species.eliteMoves.isNotEmpty;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        _BoardChips(boards: boards, board: board, onBoard: onBoard),
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text(
            entry == null
                ? 'Pas classé en ${board.label} : aucune attaque en gras.'
                : 'En gras : attaques conseillées par la méta ${board.label}.',
            style: theme.textTheme.bodySmall,
          ),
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
  });

  final MetaSnapshot? data;
  final MetaLeague board;
  final MetaEntry? entry;
  final Set<String> owned;
  final ValueChanged<String> onOpen;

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
    if (entry == null) {
      return Text(
        'Pas classé dans la méta ${board.label}.',
        style: theme.textTheme.bodySmall,
      );
    }
    Widget group(String title, List<String> names) => Padding(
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
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          'Méta n° ${entry.rank} en ${board.label}. En jaune : tes Pokémon.',
          style: theme.textTheme.bodySmall,
        ),
        const SizedBox(height: 6),
        group('Bat', entry.bestMatchups),
        group('Perd contre', entry.worstMatchups),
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
