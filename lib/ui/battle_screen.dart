import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../core/duel.dart';
import '../core/meta.dart';
import '../core/species_repository.dart';
import '../state/collection_controller.dart';
import '../state/meta_controller.dart';
import '../state/team_controller.dart';
import 'format.dart';
import 'info_button.dart';
import 'search_field.dart';
import 'team_builder_screen.dart';

/// Explication de la simulation, dans le « i » de la barre du haut.
const String battleExplanation =
    'Combat estimé tour par tour (0,5 s), avec le moteur de « Ma meilleure '
    'équipe » (environ 83 % d\'accord avec les matchs publiés par PvPoke). '
    'Ton équipe : les Pokémon du team builder, dans l\'ordre des '
    'emplacements, avec leurs attaques (sinon celles de la méta) et, s\'ils '
    'viennent de ta collection, leurs IV ; sinon les meilleurs IV de la '
    'ligue. Adversaires : la méta PvPoke de la ligue, attaques conseillées '
    'et meilleurs IV. Matrice : chaque duel un contre un, même nombre de '
    'boucliers des deux côtés ; note de 0 à 1000, au-dessus de 500 ton '
    'Pokémon gagne. Combat : les premiers ouvrent, le suivant entre au '
    'K.O. (pas de changement volontaire), boucliers partagés par équipe et '
    'toujours utilisés.';

/// Nombre maximal d'adversaires.
const int maxBattleOpponents = 3;

/// Délai entre deux étapes en lecture.
const Duration _playDelay = Duration(milliseconds: 900);

const Color _win = Color(0xFF2EAD74);
const Color _loss = Color(0xFFE5484D);

/// Simulation de combat : ton équipe (1 à 3) contre 1 à 3 Pokémon de la
/// méta, en matrice des duels et en combat complet rejoué pas à pas (deux
/// vues qu'on fait glisser).
class BattleScreen extends StatefulWidget {
  /// Crée l'écran.
  const BattleScreen({
    super.key,
    required this.team,
    required this.collection,
    required this.meta,
  });

  /// Ton équipe.
  final TeamController team;

  /// Collection (IV des Pokémon importés).
  final CollectionController collection;

  /// Méta PvPoke (adversaires).
  final MetaController meta;

  @override
  State<BattleScreen> createState() => _BattleScreenState();
}

class _BattleScreenState extends State<BattleScreen> {
  late MetaLeague _board = _defaultBoard();
  final List<String> _opponents = <String>[];
  int _shieldsA = 2;
  int _shieldsB = 2;
  int _matrixShields = 1;
  int _page = 0;
  int _step = 0;
  Timer? _timer;
  final PageController _pages = PageController();

  String? _battleKey;
  TeamBattleResult? _battle;

  @override
  void dispose() {
    _timer?.cancel();
    _pages.dispose();
    super.dispose();
  }

  /// Ligue des Pokémon importés si elle est commune, sinon Super.
  MetaLeague _defaultBoard() {
    final leagues = <MetaLeague>{
      for (final s in widget.team.slots)
        if (s.collectionId case final id?)
          if (widget.collection.rowOf(id)?.entry.league case final l?)
            for (final b in MetaLeague.bases)
              if (b.league == l) b,
    };
    return leagues.length == 1 ? leagues.single : MetaLeague.great;
  }

  /// Change un réglage : le combat repart du début.
  void _set(VoidCallback change) {
    _timer?.cancel();
    _timer = null;
    setState(() {
      change();
      _step = 0;
    });
  }

  void _togglePlay(int count) {
    if (_timer != null) {
      _timer!.cancel();
      setState(() => _timer = null);
      return;
    }
    if (_step >= count - 1) _step = 0;
    setState(() {
      _timer = Timer.periodic(_playDelay, (t) {
        if (!mounted) return;
        setState(() {
          if (_step < count - 1) _step++;
          if (_step >= count - 1) {
            t.cancel();
            _timer = null;
          }
        });
      });
    });
  }

  void _goTo(int step) {
    _timer?.cancel();
    setState(() {
      _timer = null;
      _step = step;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      key: const ValueKey<String>('battle-screen'),
      appBar: AppBar(
        title: const Text('Simulation de combat'),
        actions: const <Widget>[
          InfoButton(
            battleExplanation,
            key: ValueKey<String>('info-battle'),
            size: 22,
          ),
          SizedBox(width: 8),
        ],
      ),
      body: SafeArea(
        child: ListenableBuilder(
          listenable: Listenable.merge(
            <Listenable>[widget.team, widget.meta, widget.collection],
          ),
          builder: (context, _) {
            final data = widget.meta.data;
            if (data == null) {
              return const Center(child: Text('Chargement de la méta…'));
            }
            return _body(context, data);
          },
        ),
      ),
    );
  }

  Widget _body(BuildContext context, MetaSnapshot data) {
    final theme = Theme.of(context);
    final collection = widget.collection;
    final members = <BattleMember>[
      for (final slot in widget.team.slots)
        if (slot.species != null)
          if (slotMember(slot, _board, data, collection) case final m
              when m.fighter != null)
            BattleMember(_label(m.species, m.shadow), m.fighter!),
    ];
    final entries = data.leagues[_board] ?? const <MetaEntry>[];
    final opponents = <BattleMember>[];
    final missing = <String>[];
    for (final name in _opponents) {
      final entry = entries.where((e) => e.name == name).firstOrNull;
      final fighter = entry == null
          ? null
          : metaFighter(
              entry,
              _board.league,
              collection.repository,
              collection.moves,
            );
      if (fighter == null) {
        missing.add(name);
      } else {
        opponents.add(BattleMember(name, fighter));
      }
    }

    final settings = Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          SizedBox(
            width: double.infinity,
            child: SegmentedButton<MetaLeague>(
              key: const ValueKey<String>('battle-league'),
              showSelectedIcon: false,
              segments: <ButtonSegment<MetaLeague>>[
                for (final b in MetaLeague.bases)
                  ButtonSegment<MetaLeague>(
                    value: b,
                    label: Text(
                      b.label,
                      key: ValueKey<String>('battle-league-${b.key}'),
                    ),
                  ),
              ],
              selected: <MetaLeague>{_board},
              onSelectionChanged: (s) => _set(() => _board = s.first),
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              Text('Adversaires', style: theme.textTheme.labelLarge),
              for (var i = 0; i < _opponents.length; i++)
                InputChip(
                  key: ValueKey<String>('battle-opponent-$i'),
                  label: Text(_opponents[i]),
                  deleteIcon: const Icon(Icons.cancel, size: 18),
                  onDeleted: () => _set(() => _opponents.removeAt(i)),
                ),
              ActionChip(
                key: const ValueKey<String>('battle-add-opponent'),
                avatar: const Icon(Icons.add, size: 18),
                label: const Text('Ajouter'),
                onPressed: _opponents.length >= maxBattleOpponents
                    ? null
                    : () => _pickOpponent(context, entries),
              ),
            ],
          ),
          if (missing.isNotEmpty)
            Text(
              'Absent de la méta ${_board.label} : ${missing.join(', ')}.',
              key: const ValueKey<String>('battle-missing'),
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.error,
              ),
            ),
          const SizedBox(height: 6),
          _ShieldsLine(
            label: 'Tes boucliers',
            keyPrefix: 'battle-shields-a',
            value: _shieldsA,
            onChanged: (v) => _set(() => _shieldsA = v),
          ),
          _ShieldsLine(
            label: 'Boucliers adverses',
            keyPrefix: 'battle-shields-b',
            value: _shieldsB,
            onChanged: (v) => _set(() => _shieldsB = v),
          ),
          const SizedBox(height: 6),
          SizedBox(
            width: double.infinity,
            child: SegmentedButton<int>(
              key: const ValueKey<String>('battle-tabs'),
              showSelectedIcon: false,
              segments: const <ButtonSegment<int>>[
                ButtonSegment<int>(
                  value: 0,
                  icon: Icon(Icons.grid_view),
                  label: Text('Matrice'),
                ),
                ButtonSegment<int>(
                  value: 1,
                  icon: Icon(Icons.sports_mma),
                  label: Text('Combat'),
                ),
              ],
              selected: <int>{_page},
              onSelectionChanged: (s) {
                if (_pages.hasClients) {
                  unawaited(
                    _pages.animateToPage(
                      s.first,
                      duration: const Duration(milliseconds: 250),
                      curve: Curves.easeOut,
                    ),
                  );
                }
                setState(() => _page = s.first);
              },
            ),
          ),
        ],
      ),
    );

    final Widget content;
    if (members.isEmpty) {
      content = _Empty(
        key: const ValueKey<String>('battle-empty-team'),
        text: 'Ajoute au moins un Pokémon, avec ses attaques, dans le team '
            'builder.',
      );
    } else if (opponents.isEmpty) {
      content = _Empty(
        key: const ValueKey<String>('battle-empty-opponents'),
        text: 'Ajoute 1 à $maxBattleOpponents adversaires de la méta '
            '${_board.label}.',
      );
    } else {
      final key = '${_board.key}|${_shieldsA}|${_shieldsB}|'
          '${members.map((m) => m.name).join(',')}|'
          '${opponents.map((m) => m.name).join(',')}|'
          '${members.map((m) => '${m.fighter.atk},${m.fighter.fast.id},'
              '${m.fighter.charged.map((c) => c.id).join('+')}').join(';')}';
      if (key != _battleKey) {
        _battleKey = key;
        _battle = teamBattle(
          members,
          opponents,
          shieldsA: _shieldsA,
          shieldsB: _shieldsB,
        );
      }
      final battle = _battle!;
      final step = _step.clamp(0, battle.steps.length - 1);
      content = PageView(
        key: const ValueKey<String>('battle-pages'),
        controller: _pages,
        onPageChanged: (p) => setState(() => _page = p),
        children: <Widget>[
          _Matrix(
            members: members,
            opponents: opponents,
            shields: _matrixShields,
            onShields: (v) => setState(() => _matrixShields = v),
          ),
          _Fight(
            members: members,
            opponents: opponents,
            battle: battle,
            step: step,
            playing: _timer != null,
            onStep: _goTo,
            onPlay: () => _togglePlay(battle.steps.length),
          ),
        ],
      );
    }
    return Column(
      children: <Widget>[
        settings,
        const SizedBox(height: 8),
        Expanded(child: content),
      ],
    );
  }

  String _label(String species, bool shadow) =>
      shadow ? '$species (Obscur)' : species;

  Future<void> _pickOpponent(
    BuildContext context,
    List<MetaEntry> entries,
  ) async {
    final picked = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => _OpponentPicker(
        entries: entries,
        taken: _opponents.toSet(),
        board: _board,
      ),
    );
    if (picked == null || !mounted) return;
    _set(() => _opponents.add(picked));
  }
}

class _Empty extends StatelessWidget {
  const _Empty({super.key, required this.text});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.all(24),
        child: Text(
          text,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodyMedium,
        ),
      );
}

/// Ligne de choix du nombre de boucliers (0, 1 ou 2).
class _ShieldsLine extends StatelessWidget {
  const _ShieldsLine({
    required this.label,
    required this.keyPrefix,
    required this.value,
    required this.onChanged,
  });

  final String label;
  final String keyPrefix;
  final int value;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        Expanded(
          child: Text(label, style: Theme.of(context).textTheme.bodyMedium),
        ),
        for (final n in const <int>[0, 1, 2])
          Padding(
            padding: const EdgeInsetsDirectional.only(start: 6),
            child: ChoiceChip(
              key: ValueKey<String>('$keyPrefix-$n'),
              avatar: const Icon(Icons.shield_outlined, size: 16),
              label: Text('$n'),
              showCheckmark: false,
              visualDensity: VisualDensity.compact,
              selected: value == n,
              onSelected: (_) => onChanged(n),
            ),
          ),
      ],
    );
  }
}

/// Choix d'un adversaire dans la méta de la ligue, avec recherche.
class _OpponentPicker extends StatefulWidget {
  const _OpponentPicker({
    required this.entries,
    required this.taken,
    required this.board,
  });

  final List<MetaEntry> entries;
  final Set<String> taken;
  final MetaLeague board;

  @override
  State<_OpponentPicker> createState() => _OpponentPickerState();
}

class _OpponentPickerState extends State<_OpponentPicker> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final q = normalizeName(_query);
    final list = <MetaEntry>[
      for (final e in widget.entries)
        if (q.isEmpty || normalizeName(e.name).contains(q)) e,
    ];
    return SizedBox(
      height: MediaQuery.sizeOf(context).height * 0.75,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Text(
              'Adversaire (méta ${widget.board.label})',
              style: theme.textTheme.titleMedium,
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: SearchField(
              key: const ValueKey<String>('battle-pick-search'),
              label: 'Rechercher un Pokémon',
              dense: true,
              onChanged: (v) => setState(() => _query = v),
            ),
          ),
          Expanded(
            child: ListView.builder(
              itemCount: list.length,
              itemBuilder: (context, i) {
                final e = list[i];
                final taken = widget.taken.contains(e.name);
                return ListTile(
                  key: ValueKey<String>('battle-pick-${e.rank}'),
                  enabled: !taken,
                  leading: Text('${e.rank}', style: theme.textTheme.titleSmall),
                  title: Text(e.name),
                  subtitle: Text(
                    taken
                        ? 'Déjà choisi'
                        : '${e.fast.nameFr} · '
                            '${e.charged.map((c) => c.nameFr).join(' · ')}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  onTap: () => Navigator.of(context).pop(e.name),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

/// Matrice des duels : chaque membre contre chaque adversaire.
class _Matrix extends StatelessWidget {
  const _Matrix({
    required this.members,
    required this.opponents,
    required this.shields,
    required this.onShields,
  });

  final List<BattleMember> members;
  final List<BattleMember> opponents;
  final int shields;
  final ValueChanged<int> onShields;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    Widget name(String text, {TextAlign align = TextAlign.start}) => Padding(
          padding: const EdgeInsets.all(6),
          child: Text(
            text,
            textAlign: align,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.labelMedium,
          ),
        );
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
      children: <Widget>[
        Wrap(
          spacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: <Widget>[
            Text('Boucliers', style: theme.textTheme.labelLarge),
            for (final n in const <int>[0, 1, 2])
              ChoiceChip(
                key: ValueKey<String>('battle-matrix-shields-$n'),
                label: Text('$n contre $n'),
                showCheckmark: false,
                visualDensity: VisualDensity.compact,
                selected: shields == n,
                onSelected: (_) => onShields(n),
              ),
          ],
        ),
        const SizedBox(height: 8),
        Table(
          columnWidths: const <int, TableColumnWidth>{
            0: FlexColumnWidth(1.3),
          },
          defaultVerticalAlignment: TableCellVerticalAlignment.middle,
          children: <TableRow>[
            TableRow(
              children: <Widget>[
                const SizedBox.shrink(),
                for (final o in opponents)
                  name(o.name, align: TextAlign.center),
              ],
            ),
            for (var i = 0; i < members.length; i++)
              TableRow(
                children: <Widget>[
                  name(members[i].name),
                  for (var j = 0; j < opponents.length; j++)
                    _cell(
                      context,
                      i,
                      j,
                      duelResult(
                        members[i].fighter,
                        opponents[j].fighter,
                        shields: shields,
                      ),
                    ),
                ],
              ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          'Note de duel de 0 à 1000 (comme PvPoke) : au-dessus de 500, ton '
          'Pokémon gagne ; vert gagné, rouge perdu.',
          style: theme.textTheme.bodySmall,
        ),
      ],
    );
  }

  Widget _cell(BuildContext context, int i, int j, DuelResult r) {
    final color = switch (r.outcome) {
      DuelOutcome.win => _win,
      DuelOutcome.loss => _loss,
      DuelOutcome.draw => Colors.grey,
    };
    return Padding(
      padding: const EdgeInsets.all(3),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.18),
          border: Border.all(color: color, width: 1.5),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Text(
            '${r.rating}',
            key: ValueKey<String>('battle-cell-$i-$j'),
            textAlign: TextAlign.center,
            style: Theme.of(context)
                .textTheme
                .titleMedium
                ?.copyWith(fontWeight: FontWeight.bold),
          ),
        ),
      ),
    );
  }
}

/// Combat complet : vainqueur, état des équipes à l'étape en cours,
/// commandes de lecture et journal.
class _Fight extends StatelessWidget {
  const _Fight({
    required this.members,
    required this.opponents,
    required this.battle,
    required this.step,
    required this.playing,
    required this.onStep,
    required this.onPlay,
  });

  final List<BattleMember> members;
  final List<BattleMember> opponents;
  final TeamBattleResult battle;
  final int step;
  final bool playing;
  final ValueChanged<int> onStep;
  final VoidCallback onPlay;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final steps = battle.steps;
    final current = steps[step];
    final state = current.state;
    final end = steps.last.state;
    final left = <int>[
      for (final hp in end.hpA)
        if (hp > 0) hp,
    ];
    final (title, color) = switch (battle.winner) {
      BattleWinner.ally => ('Victoire de ton équipe', _win),
      BattleWinner.enemy => ('Défaite', _loss),
      BattleWinner.draw => ('Égalité', Colors.grey),
    };
    final rest = battle.winner == BattleWinner.ally
        ? 'Il te reste ${left.length} Pokémon '
            '(${left.fold<int>(0, (a, b) => a + b)} PV).'
        : 'Il reste ${end.hpB.where((hp) => hp > 0).length} Pokémon adverse(s).';
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
      children: <Widget>[
        Card(
          color: color.withValues(alpha: 0.15),
          margin: EdgeInsets.zero,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: <Widget>[
                Icon(Icons.emoji_events, color: color),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        title,
                        key: const ValueKey<String>('battle-winner'),
                        style: theme.textTheme.titleMedium
                            ?.copyWith(fontWeight: FontWeight.bold),
                      ),
                      Text(rest, style: theme.textTheme.bodySmall),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        _TeamPanel(
          title: 'Ton équipe',
          side: 'a',
          members: members,
          hp: state.hpA,
          active: state.activeA,
          energy: state.energyA,
          shields: state.shieldsA,
        ),
        const SizedBox(height: 8),
        _TeamPanel(
          title: 'Adversaires',
          side: 'b',
          members: opponents,
          hp: state.hpB,
          active: state.activeB,
          energy: state.energyB,
          shields: state.shieldsB,
        ),
        const SizedBox(height: 12),
        Card(
          margin: EdgeInsets.zero,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  current.text,
                  key: const ValueKey<String>('battle-step-text'),
                  style: theme.textTheme.bodyLarge,
                ),
                const SizedBox(height: 4),
                Text(
                  '${step + 1} / ${steps.length} · '
                  '${formatScore(current.seconds)} s',
                  key: const ValueKey<String>('battle-step-count'),
                  style: theme.textTheme.bodySmall,
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: <Widget>[
                    IconButton(
                      key: const ValueKey<String>('battle-restart'),
                      tooltip: 'Recommencer',
                      onPressed: step == 0 ? null : () => onStep(0),
                      icon: const Icon(Icons.replay),
                    ),
                    IconButton(
                      key: const ValueKey<String>('battle-prev'),
                      tooltip: 'Étape précédente',
                      onPressed: step == 0 ? null : () => onStep(step - 1),
                      icon: const Icon(Icons.skip_previous),
                    ),
                    IconButton.filledTonal(
                      key: const ValueKey<String>('battle-play'),
                      tooltip: playing ? 'Pause' : 'Lecture',
                      onPressed: onPlay,
                      icon: Icon(playing ? Icons.pause : Icons.play_arrow),
                    ),
                    IconButton(
                      key: const ValueKey<String>('battle-next'),
                      tooltip: 'Étape suivante',
                      onPressed: step >= steps.length - 1
                          ? null
                          : () => onStep(step + 1),
                      icon: const Icon(Icons.skip_next),
                    ),
                    IconButton(
                      key: const ValueKey<String>('battle-end'),
                      tooltip: 'Fin du combat',
                      onPressed: step >= steps.length - 1
                          ? null
                          : () => onStep(steps.length - 1),
                      icon: const Icon(Icons.last_page),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),
        ExpansionTile(
          key: const ValueKey<String>('battle-log'),
          title: const Text('Journal du combat'),
          tilePadding: EdgeInsets.zero,
          children: <Widget>[
            for (var i = 0; i < steps.length; i++)
              ListTile(
                key: ValueKey<String>('battle-log-$i'),
                dense: true,
                selected: i == step,
                leading: Text('${formatScore(steps[i].seconds)} s'),
                title: Text(steps[i].text),
                onTap: () => onStep(i),
              ),
          ],
        ),
      ],
    );
  }
}

/// Une équipe à une étape : PV de chaque membre, énergie du membre en jeu,
/// boucliers restants.
class _TeamPanel extends StatelessWidget {
  const _TeamPanel({
    required this.title,
    required this.side,
    required this.members,
    required this.hp,
    required this.active,
    required this.energy,
    required this.shields,
  });

  final String title;
  final String side;
  final List<BattleMember> members;
  final List<int> hp;
  final int active;
  final int energy;
  final int shields;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(title, style: theme.textTheme.titleSmall),
                ),
                Row(
                  key: ValueKey<String>('battle-shields-state-$side'),
                  children: <Widget>[
                    for (var i = 0; i < 2; i++)
                      Icon(
                        i < shields ? Icons.shield : Icons.shield_outlined,
                        size: 18,
                        color: i < shields
                            ? theme.colorScheme.primary
                            : theme.colorScheme.outlineVariant,
                      ),
                  ],
                ),
              ],
            ),
            for (var i = 0; i < members.length; i++) ...<Widget>[
              const SizedBox(height: 6),
              Row(
                children: <Widget>[
                  SizedBox(
                    width: 18,
                    child: i == active && hp[i] > 0
                        ? const Icon(Icons.play_arrow, size: 16)
                        : null,
                  ),
                  Expanded(
                    flex: 4,
                    child: Text(
                      members[i].name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: i == active ? FontWeight.bold : null,
                        decoration:
                            hp[i] <= 0 ? TextDecoration.lineThrough : null,
                      ),
                    ),
                  ),
                  Expanded(
                    flex: 5,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        ClipRRect(
                          borderRadius: BorderRadius.circular(4),
                          child: LinearProgressIndicator(
                            key: ValueKey<String>('battle-hp-$side-$i'),
                            value: members[i].fighter.hp == 0
                                ? 0
                                : hp[i] / members[i].fighter.hp,
                            minHeight: 8,
                            color: _hpColor(hp[i], members[i].fighter.hp),
                            backgroundColor:
                                theme.colorScheme.surfaceContainerHighest,
                          ),
                        ),
                        if (i == active && hp[i] > 0) ...<Widget>[
                          const SizedBox(height: 3),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(4),
                            child: LinearProgressIndicator(
                              key: ValueKey<String>('battle-energy-$side'),
                              value: energy / 100,
                              minHeight: 4,
                              color: theme.colorScheme.tertiary,
                              backgroundColor:
                                  theme.colorScheme.surfaceContainerHighest,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  SizedBox(
                    width: 76,
                    child: Text(
                      '${hp[i]} / ${members[i].fighter.hp}',
                      textAlign: TextAlign.end,
                      style: theme.textTheme.bodySmall,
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

  static Color _hpColor(int hp, int max) {
    final part = max == 0 ? 0 : hp / max;
    if (part > 0.5) return _win;
    if (part > 0.2) return const Color(0xFFF5A524);
    return _loss;
  }
}
