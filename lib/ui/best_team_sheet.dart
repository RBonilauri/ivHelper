import 'package:material_ui/material_ui.dart';

import '../core/best_team.dart';
import '../core/collection.dart';
import '../core/duel.dart';
import '../core/meta.dart';
import '../core/moves.dart';
import '../core/roles.dart';
import '../core/species_repository.dart';
import '../state/meta_controller.dart';
import 'format.dart';
import 'info_button.dart';
import 'role_chips.dart';
import 'search_field.dart';
import 'type_badge.dart';

/// Explication de « Ma meilleure équipe », dans la bulle « i ».
const String bestTeamExplanation =
    'Parmi tes Pokémon tagués dans la ligue, les trois espèces différentes '
    'qui contrent le plus d\'adversaires du top 50 (ou 100) de la méta PvPoke (le haut '
    'du classement compte davantage). Contre chaque adversaire (meilleurs IV '
    'de la ligue, attaques conseillées par PvPoke), un duel est estimé tour '
    'par tour avec tes IV et tes attaques : dégâts selon les stats, le type '
    'et le bonus de même type, énergie de l\'attaque immédiate, coût des '
    'chargées. Ton Pokémon le contre s\'il gagne avec 0, 1 et 2 boucliers au '
    'moins deux fois sur trois. Sans attaques connues, on se rabat sur les '
    'matchs PvPoke et les types. À égalité : meilleure note méta, puis '
    'meilleur rang d\'IV. En ligue méga, un Pokémon dont la case « Méga » '
    'est cochée se bat sous cette forme. Tu peux imposer un ou deux '
    'Pokémon (épingle) : chaque équipe proposée les contient, et le reste '
    'est choisi autour d\'eux.';

/// Nombre maximal de Pokémon imposés.
const int maxImposed = 2;

/// Nombre de menaces affichées par proposition.
const int _threatsShown = 5;

/// Feuille « Ma meilleure équipe » : choix de la ligue et jusqu'à trois
/// équipes tirées de [rows] ; renvoie celle choisie.
class BestTeamSheet extends StatefulWidget {
  /// Crée la feuille.
  const BestTeamSheet({
    super.key,
    required this.meta,
    required this.board,
    required this.rows,
    required this.repository,
    required this.moves,
  });

  /// Méta PvPoke.
  final MetaController meta;

  /// Ligue du team builder (avec ou sans méga ; pas de méta en Mini).
  final MetaLeague board;

  /// Toute la collection.
  final List<CollectionRow> rows;

  /// Espèces, pour les stats des adversaires de la méta.
  final SpeciesRepository repository;

  /// Attaques, pour les duels estimés.
  final MoveBook moves;

  @override
  State<BestTeamSheet> createState() => _BestTeamSheetState();
}

class _BestTeamSheetState extends State<BestTeamSheet> {
  /// Nombre d'adversaires du haut de la méta pris en compte.
  int _top = 50;

  /// Choix proposés pour [_top].
  static const List<int> _tops = <int>[50, 100];

  /// Style des équipes proposées : offensif par défaut.
  TeamStyle _style = TeamStyle.offense;

  /// Pokémon imposés (clés [TeamCandidate.key]), par ligue.
  final Map<MetaLeague, List<String>> _imposed = <MetaLeague, List<String>>{};

  /// Pokémon exclus par ligue (clés [TeamCandidate.key]), sans limite : leur
  /// espèce n'est jamais proposée.
  final Map<MetaLeague, List<String>> _excluded = <MetaLeague, List<String>>{};

  /// Candidats et adversaires déjà préparés, par méta et ligue.
  final Map<String, List<TeamCandidate>> _candidates =
      <String, List<TeamCandidate>>{};
  final Map<String, List<Fighter?>> _fighters = <String, List<Fighter?>>{};

  /// Propositions déjà calculées, par méta, ligue et imposés (les duels sont
  /// coûteux).
  final Map<String, List<TeamProposal>> _cache = <String, List<TeamProposal>>{};

  List<TeamCandidate> _candidatesOf(MetaSnapshot data, MetaLeague board) =>
      _candidates.putIfAbsent(
        '${data.updated}|${board.key}',
        () => teamCandidates(
          widget.rows,
          board.league,
          data,
          moves: widget.moves,
          board: board,
          repository: widget.repository,
        ),
      );

  /// Imposés de [board] encore présents dans [candidates].
  List<TeamCandidate> _imposedOf(
    MetaLeague board,
    List<TeamCandidate> candidates,
  ) {
    final keys = _imposed[board] ?? const <String>[];
    return <TeamCandidate>[
      for (final k in keys)
        for (final c in candidates)
          if (c.key == k) c,
    ];
  }

  /// Exclus de [board] encore présents dans [candidates].
  List<TeamCandidate> _excludedOf(
    MetaLeague board,
    List<TeamCandidate> candidates,
  ) {
    final keys = _excluded[board] ?? const <String>[];
    return <TeamCandidate>[
      for (final k in keys)
        for (final c in candidates)
          if (c.key == k) c,
    ];
  }

  List<TeamProposal> _proposals(
    MetaSnapshot data,
    MetaLeague board,
    List<TeamCandidate> candidates,
    List<TeamCandidate> imposed,
    List<TeamCandidate> excludedList,
  ) {
    final keys = <String>[for (final c in imposed) c.key];
    final excluded = <String>[for (final c in excludedList) c.key];
    final top = _top;
    final style = _style;
    return _cache.putIfAbsent(
        '${data.updated}|${board.key}|$top|${style.name}|${keys.join(',')}'
        '|${excluded.join(',')}',
        () {
      final opponents = data.leagues[board] ?? const <MetaEntry>[];
      final foes = opponents.take(top).toList();
      final fighters = _fighters.putIfAbsent(
        '${data.updated}|${board.key}|$top',
        () => <Fighter?>[
          for (final o in foes)
            metaFighter(o, board.league, widget.repository, widget.moves),
        ],
      );
      return bestTeams(
        candidates,
        foes,
        top: top,
        opponentFighters: fighters,
        imposed: keys.toSet(),
        excluded: excluded.toSet(),
        style: style,
      );
    });
  }

  Future<void> _addImposed(
    List<TeamCandidate> candidates,
    List<TeamCandidate> imposed,
    List<TeamCandidate> excluded,
  ) async {
    final available = <TeamCandidate>[
      for (final c in candidates)
        if (!imposed.any(
              (i) => i.species == c.species || i.id == c.id,
            ) &&
            !excluded.any((e) => _sameForm(e, c)))
          c,
    ]..sort((a, b) {
        final byName =
            normalizeName(a.species).compareTo(normalizeName(b.species));
        if (byName != 0) return byName;
        if (a.shadow != b.shadow) return a.shadow ? 1 : -1;
        return a.ivRank.compareTo(b.ivRank);
      });
    final key = await showDialog<String>(
      context: context,
      builder: (context) => _ImposePicker(candidates: available),
    );
    if (key == null || !mounted) return;
    setState(() {
      _imposed[widget.board] = <String>[
        for (final c in imposed) c.key,
        key,
      ];
    });
  }

  /// Exclure une espèce : une ligne par espèce et état obscur (son meilleur
  /// exemplaire), sans les imposés ni les déjà exclus.
  Future<void> _addExcluded(
    List<TeamCandidate> candidates,
    List<TeamCandidate> imposed,
    List<TeamCandidate> excluded,
  ) async {
    final byForm = <String, TeamCandidate>{};
    for (final c in candidates) {
      if (imposed.any((i) => _sameForm(i, c))) continue;
      if (excluded.any((e) => _sameForm(e, c))) continue;
      final form = '${c.species}|${c.shadow}';
      final kept = byForm[form];
      if (kept == null || c.ivRank < kept.ivRank) byForm[form] = c;
    }
    final available = byForm.values.toList()
      ..sort((a, b) {
        final byName =
            normalizeName(a.species).compareTo(normalizeName(b.species));
        if (byName != 0) return byName;
        return a.shadow == b.shadow ? 0 : (a.shadow ? 1 : -1);
      });
    final key = await showDialog<String>(
      context: context,
      builder: (context) => _ImposePicker(
        candidates: available,
        title: 'Exclure un Pokémon',
        keyPrefix: 'best-exclude-pick',
      ),
    );
    if (key == null || !mounted) return;
    setState(() {
      _excluded[widget.board] = <String>[
        for (final c in excluded) c.key,
        key,
      ];
    });
  }

  void _removeExcluded(List<TeamCandidate> excluded, TeamCandidate gone) {
    setState(() {
      _excluded[widget.board] = <String>[
        for (final c in excluded)
          if (c.key != gone.key) c.key,
      ];
    });
  }

  void _removeImposed(List<TeamCandidate> imposed, TeamCandidate gone) {
    setState(() {
      _imposed[widget.board] = <String>[
        for (final c in imposed)
          if (c.key != gone.key) c.key,
      ];
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListenableBuilder(
      listenable: widget.meta,
      builder: (context, _) {
        final data = widget.meta.data;
        final candidates = data == null
            ? const <TeamCandidate>[]
            : _candidatesOf(data, widget.board);
        final imposed = _imposedOf(widget.board, candidates);
        final excluded = _excludedOf(widget.board, candidates);
        final proposals = data == null
            ? const <TeamProposal>[]
            : _proposals(data, widget.board, candidates, imposed, excluded);
        final imposedKeys = <String>{for (final c in imposed) c.key};
        // Toute la feuille défile d'un bloc : les puces du haut ne prennent
        // jamais la place des équipes.
        return ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.only(bottom: 16),
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Row(
                children: <Widget>[
                  Flexible(
                    child: Text(
                      'Ma meilleure équipe',
                      style: theme.textTheme.titleMedium,
                    ),
                  ),
                  const InfoButton(
                    bestTeamRanking,
                    key: ValueKey<String>('info-best-ranking'),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: Chip(
                  avatar: Icon(
                    widget.board.isMega
                        ? Icons.bolt
                        : Icons.emoji_events_outlined,
                    size: 18,
                  ),
                  label: Text(
                    'Ligue ${widget.board.label}',
                    key: const ValueKey<String>('best-board'),
                  ),
                  visualDensity: VisualDensity.compact,
                ),
              ),
            ),
            if (candidates.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        children: <Widget>[
                          for (final style in TeamStyle.values)
                            ChoiceChip(
                              key: ValueKey<String>('best-style-${style.name}'),
                              avatar: Icon(
                                style == TeamStyle.offense
                                    ? Icons.flash_on
                                    : Icons.shield_outlined,
                                size: 18,
                              ),
                              label: Text(style.label),
                              selected: style == _style,
                              showCheckmark: false,
                              onSelected: (_) =>
                                  setState(() => _style = style),
                            ),
                        ],
                      ),
                    ),
                    const InfoButton(
                      bestTeamStyles,
                      key: ValueKey<String>('info-best-style'),
                    ),
                  ],
                ),
              ),
            if (candidates.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  children: <Widget>[
                    for (final t in _tops)
                      ChoiceChip(
                        key: ValueKey<String>('best-top-$t'),
                        label: Text('Top $t'),
                        tooltip: 'Adversaires pris en compte : les $t premiers '
                            'de la méta',
                        selected: t == _top,
                        showCheckmark: false,
                        onSelected: (_) => setState(() => _top = t),
                      ),
                    for (final c in imposed)
                      InputChip(
                        key: ValueKey<String>('best-imposed-${c.key}'),
                        avatar: const Icon(Icons.push_pin, size: 18),
                        label: Text(
                          '${_displayName(c)} · IV n° '
                          '${formatGrouped(c.ivRank)}',
                        ),
                        deleteIcon: const Icon(Icons.close, size: 18),
                        deleteButtonTooltipMessage: 'Ne plus imposer',
                        onDeleted: () => _removeImposed(imposed, c),
                      ),
                    if (imposed.length < maxImposed)
                      ActionChip(
                        key: const ValueKey<String>('best-impose-add'),
                        avatar: const Icon(Icons.push_pin_outlined, size: 18),
                        label: Text(
                          imposed.isEmpty
                              ? 'Imposer un Pokémon'
                              : 'En imposer un autre',
                        ),
                        onPressed: () =>
                            _addImposed(candidates, imposed, excluded),
                      ),
                    for (final c in excluded)
                      InputChip(
                        key: ValueKey<String>('best-excluded-${c.key}'),
                        avatar: const Icon(Icons.block, size: 18),
                        label: Text(_displayName(c)),
                        deleteIcon: const Icon(Icons.close, size: 18),
                        deleteButtonTooltipMessage: 'Ne plus exclure',
                        onDeleted: () => _removeExcluded(excluded, c),
                      ),
                    ActionChip(
                      key: const ValueKey<String>('best-exclude-add'),
                      avatar: const Icon(Icons.block, size: 18),
                      label: Text(
                        excluded.isEmpty
                            ? 'Exclure un Pokémon'
                            : 'En exclure un autre',
                      ),
                      onPressed: () =>
                          _addExcluded(candidates, imposed, excluded),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 8),
            if (data == null)
              const _Message('La méta PvPoke n\'est pas encore chargée.')
            else if (proposals.isEmpty)
              _Message(
                'Il faut au moins trois espèces différentes tagguées en '
                'ligue ${widget.board.league.label} dans ta collection.',
              )
            else
              for (var i = 0; i < proposals.length; i++)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: _ProposalCard(
                    index: i,
                    proposal: proposals[i],
                    imposed: imposedKeys,
                  ),
                ),
          ],
        );
      },
    );
  }
}

class _Message extends StatelessWidget {
  const _Message(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        child: Text(text, style: Theme.of(context).textTheme.bodyMedium),
      );
}

/// Ligne du plan de jeu d'une carte : « Ouverture : bat 7/10 ouvreurs ·
/// relais : rattrape 2/3 · fin : bat 6/10 finisseurs ».
String gamePlanLine(GamePlan plan) {
  final relay = plan.switchNeeded == 0
      ? 'relais : rien à rattraper'
      : 'relais : rattrape ${plan.switchSaves}/${plan.switchNeeded}';
  return 'Ouverture : bat ${plan.leadWins}/${plan.leadTotal} ouvreurs · '
      '$relay · fin : bat ${plan.closerWins}/${plan.closerTotal} finisseurs';
}

/// Les deux styles d'équipe, dans le « i » à côté de leurs puces.
const String bestTeamStyles =
    'Offensive : les équipes qui battent le plus d\'adversaires du haut de '
    'la méta, et le plus largement. Défensive : les équipes qui perdent le '
    'moins, où presque aucun adversaire ne bat deux de tes membres, qui '
    'tiennent bien en moyenne et qui n\'ont pas de faiblesse partagée.';

/// Comment les équipes sont classées, dans le « i » du titre.
const String bestTeamRanking =
    'Style offensif. Note de chaque équipe : 40 % pour la couverture du top 50 ou 100 (au '
    'moins un membre bat l\'adversaire, le haut de la méta compte '
    'davantage), 15 % pour la marge (note du meilleur duel contre chaque '
    'adversaire, de 0 à 1000 comme PvPoke : gagner largement vaut mieux que '
    'de justesse), 20 % pour la force de ses membres (note PvPoke, 0 hors '
    'méta), 15 % pour les rôles (chaque équipe est placée en ouvreur, relais '
    'et finisseur, au mieux selon les notes PvPoke de ces rôles, et '
    'l\'appli les met dans cet ordre) et 10 % pour la solidité (adversaires '
    'battus par au moins deux membres). Jusqu\'à 10 % de moins si deux '
    'membres sont faibles au même '
    'type, selon la présence de ce type dans les attaques adverses. Duels '
    'estimés avec tes attaques enregistrées, sinon celles de la méta, sinon '
    'ses attaques les plus probables.\n\n'
    'Style défensif : 35 % pour la sûreté (adversaires qui ne battent pas '
    'deux de tes membres), 20 % pour la tenue (note moyenne des trois '
    'membres contre chaque adversaire), 15 % pour la couverture, 15 % pour '
    'la force, 15 % pour les rôles, et jusqu\'à 20 % de moins pour une '
    'faiblesse partagée.\n\n'
    'Dans les deux styles, 10 % de plus pour le plan de jeu : ton ouvreur '
    'contre les 10 meilleurs ouvreurs de la méta (2 boucliers chacun), ton '
    'relais contre les ouvreurs qui battent ton ouvreur (il doit les battre '
    'pour changer sans risque), ton finisseur contre les 10 meilleurs '
    'finisseurs (sans bouclier). Les meilleurs ouvreurs et finisseurs sont '
    'ceux que PvPoke note le mieux dans ces rôles. Le plan ne compte que '
    'si tes trois Pokémon ont des notes de rôle PvPoke.';

class _ProposalCard extends StatelessWidget {
  const _ProposalCard({
    required this.index,
    required this.proposal,
    required this.imposed,
  });

  final int index;
  final TeamProposal proposal;

  /// Clés des Pokémon imposés, marqués d'une épingle.
  final Set<String> imposed;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final p = proposal;
    final percent = (p.coverage * 100).round();
    final threats = p.threats.take(_threatsShown).join(', ');
    return Card(
      key: ValueKey<String>('best-team-$index'),
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              'Couvre $percent % du top ${p.total}',
              style: theme.textTheme.titleSmall,
            ),
            Text(
              '${p.covered} adversaires contrés sur ${p.total}',
              style: theme.textTheme.bodySmall,
            ),
            Text(
              p.doubled == 0
                  ? 'Aucun battu par au moins deux membres'
                  : '${p.doubled} battus par au moins deux membres',
              key: ValueKey<String>('best-depth-$index'),
              style: theme.textTheme.bodySmall,
            ),
            Text(
              p.exposed == 0
                  ? 'Aucun adversaire ne bat deux membres'
                  : p.exposed == 1
                      ? '1 adversaire bat au moins deux membres'
                      : '${p.exposed} adversaires battent au moins deux '
                          'membres',
              key: ValueKey<String>('best-exposed-$index'),
              style: theme.textTheme.bodySmall?.copyWith(
                color: p.exposed == 0 ? null : theme.colorScheme.error,
              ),
            ),
            Text(
              gamePlanLine(p.plan),
              key: ValueKey<String>('best-plan-$index'),
              style: theme.textTheme.bodySmall,
            ),
            Text(
              'Marge moyenne : ${(p.margin * 1000).round()} / 1000',
              key: ValueKey<String>('best-margin-$index'),
              style: theme.textTheme.bodySmall,
            ),
            if (p.sharedWeaknesses.isNotEmpty)
              Text(
                'Faiblesse partagée : '
                '${p.sharedWeaknesses.map((t) => t.nameFr).join(', ')}',
                key: ValueKey<String>('best-shared-$index'),
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.error,
                ),
              ),
            const SizedBox(height: 8),
            for (var i = 0; i < p.positions.length; i++)
              _MemberLine(
                member: p.positions[i],
                imposed: imposed.contains(p.positions[i].key),
                role: PokemonRole.positions[i],
                roleKey: 'best-role-$index-$i',
              ),
            if (threats.isNotEmpty) ...<Widget>[
              const SizedBox(height: 6),
              Text(
                'À surveiller : $threats',
                style: theme.textTheme.bodySmall,
              ),
            ],
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: TextButton(
                key: ValueKey<String>('best-use-$index'),
                onPressed: () => Navigator.of(context).pop(p),
                child: const Text('Utiliser cette équipe'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MemberLine extends StatelessWidget {
  const _MemberLine({
    required this.member,
    required this.role,
    required this.roleKey,
    this.imposed = false,
  });

  final TeamCandidate member;

  /// Place dans l'équipe : ouvreur, relais ou finisseur.
  final PokemonRole role;

  /// Clé du libellé de la place.
  final String roleKey;

  /// Vrai si ce Pokémon est imposé.
  final bool imposed;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final m = member;
    final rank = m.metaRank;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: <Widget>[
          for (final t in m.types)
            Padding(
              padding: const EdgeInsetsDirectional.only(end: 4),
              child: TypeBadge(t, size: 24),
            ),
          const SizedBox(width: 4),
          if (imposed)
            const Padding(
              padding: EdgeInsetsDirectional.only(end: 4),
              child: Tooltip(
                message: 'Imposé',
                child: Icon(Icons.push_pin, size: 16),
              ),
            ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                InkWell(
                  onTap: () => showRoleInfo(
                    context,
                    role,
                    score: m.roles?.of(role),
                  ),
                  child: Text(
                    role.label,
                    key: ValueKey<String>(roleKey),
                    style: theme.textTheme.labelSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: theme.colorScheme.primary,
                      decoration: TextDecoration.underline,
                      decorationStyle: TextDecorationStyle.dotted,
                    ),
                  ),
                ),
                Text(
                  _displayName(m),
                  style: theme.textTheme.bodyMedium
                      ?.copyWith(fontWeight: FontWeight.w600),
                ),
              ],
            ),
          ),
          Text(
            '${rank == null ? 'Hors méta' : 'Méta n° $rank'}'
            ' · IV n° ${formatGrouped(m.ivRank)}',
            style: theme.textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}

/// Vrai si [a] et [b] sont la même espèce sous le même état obscur.
bool _sameForm(TeamCandidate a, TeamCandidate b) =>
    a.species == b.species && a.shadow == b.shadow;

/// Nom affiché d'un candidat, avec « (Obscur) ».
String _displayName(TeamCandidate c) =>
    c.shadow ? '${c.species} (Obscur)' : c.species;

/// Choix d'un Pokémon à imposer (ou à exclure) parmi [candidates], avec
/// recherche par nom ; renvoie sa clé.
class _ImposePicker extends StatefulWidget {
  const _ImposePicker({
    required this.candidates,
    this.title = 'Imposer un Pokémon',
    this.keyPrefix = 'best-impose-pick',
  });

  final List<TeamCandidate> candidates;

  /// Titre de la fenêtre.
  final String title;

  /// Préfixe des clés des lignes.
  final String keyPrefix;

  @override
  State<_ImposePicker> createState() => _ImposePickerState();
}

class _ImposePickerState extends State<_ImposePicker> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final q = normalizeName(_query.trim());
    final shown = <TeamCandidate>[
      for (final c in widget.candidates)
        if (q.isEmpty || normalizeName(c.species).contains(q)) c,
    ];
    return AlertDialog(
      title: Text(widget.title),
      contentPadding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      content: SizedBox(
        width: double.maxFinite,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            SearchField(
              label: 'Rechercher un Pokémon',
              dense: true,
              onChanged: (v) => setState(() => _query = v),
            ),
            const SizedBox(height: 8),
            Flexible(
              child: shown.isEmpty
                  ? Padding(
                      padding: const EdgeInsets.all(16),
                      child: Text(
                        'Aucun Pokémon de la ligue ne correspond.',
                        style: theme.textTheme.bodyMedium,
                      ),
                    )
                  : ListView.builder(
                      shrinkWrap: true,
                      itemCount: shown.length,
                      itemBuilder: (context, i) {
                        final c = shown[i];
                        final rank = c.metaRank;
                        return ListTile(
                          key: ValueKey<String>('${widget.keyPrefix}-${c.key}'),
                          contentPadding: EdgeInsets.zero,
                          dense: true,
                          leading: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: <Widget>[
                              for (final t in c.types)
                                Padding(
                                  padding:
                                      const EdgeInsetsDirectional.only(end: 2),
                                  child: TypeBadge(t, size: 22),
                                ),
                            ],
                          ),
                          title: Text(_displayName(c)),
                          subtitle: Text(
                            '${rank == null ? 'Hors méta' : 'Méta n° $rank'}'
                            ' · IV n° ${formatGrouped(c.ivRank)}',
                          ),
                          onTap: () => Navigator.of(context).pop(c.key),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Annuler'),
        ),
      ],
    );
  }
}
