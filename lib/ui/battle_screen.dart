import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../core/duel.dart';
import '../core/meta.dart';
import '../core/poke_type.dart';
import '../core/species_repository.dart';
import '../state/collection_controller.dart';
import '../state/meta_controller.dart';
import '../state/team_controller.dart';
import 'info_button.dart';
import 'pokemon_sprite.dart';
import 'search_field.dart';
import 'team_builder_screen.dart';
import 'type_badge.dart';

/// Explication de la simulation, dans le « i » de la barre du haut.
const String battleExplanation =
    'Duels estimés tour par tour (0,5 s), avec le moteur de « Ma meilleure '
    'équipe » (environ 83 % d\'accord avec les matchs publiés par PvPoke). '
    'Ton équipe : les Pokémon du team builder, avec leurs attaques (sinon '
    'celles de la méta) et, s\'ils viennent de ta collection, leurs IV ; '
    'sinon les meilleurs IV de la ligue. Adversaires : la méta PvPoke de la '
    'ligue, attaques conseillées et meilleurs IV. Chaque case : ton Pokémon '
    'contre l\'adversaire, autant de boucliers de chaque côté ; note de 0 à '
    '1000, au-dessus de 500 ton Pokémon gagne. La ligue est celle choisie en '
    'haut du team builder, et les adversaires restent choisis.';

/// Nombre maximal d'adversaires.
const int maxBattleOpponents = 3;

const Color _win = Color(0xFF2EAD74);
const Color _loss = Color(0xFFE5484D);

/// Simulation de combat : matrice des duels de ton équipe (1 à 3) contre 1
/// à 3 Pokémon de la méta. Ligue partagée avec le bilan du team builder,
/// adversaires gardés dans [TeamController].
class BattleScreen extends StatefulWidget {
  /// Crée l'écran.
  const BattleScreen({
    super.key,
    required this.team,
    required this.collection,
    required this.meta,
  });

  /// Ton équipe, la ligue choisie et les adversaires.
  final TeamController team;

  /// Collection (IV des Pokémon importés).
  final CollectionController collection;

  /// Méta PvPoke (adversaires).
  final MetaController meta;

  @override
  State<BattleScreen> createState() => _BattleScreenState();
}

class _BattleScreenState extends State<BattleScreen> {
  int _shields = 1;

  @override
  void initState() {
    super.initState();
    unawaited(widget.meta.ensureLoaded());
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
    final team = widget.team;
    final collection = widget.collection;
    final slots = <TeamSlot>[
      for (final s in team.slots)
        if (s.species != null) s,
    ];
    final board = team.league ?? defaultTeamBoard(slots, collection);
    final members = <BattleMember>[];
    final memberSpecies = <Species?>[];
    for (final slot in slots) {
      final m = slotMember(slot, board, data, collection);
      if (m.fighter == null) continue;
      members.add(
        BattleMember(
          m.shadow ? '${m.species} (Obscur)' : m.species,
          m.fighter!,
        ),
      );
      memberSpecies.add(slot.species);
    }
    final entries = data.leagues[board] ?? const <MetaEntry>[];
    final names = team.opponents;
    final opponents = <BattleMember>[];
    final opponentSpecies = <Species?>[];
    final missing = <String>[];
    for (final name in names) {
      final entry = entries.where((e) => e.name == name).firstOrNull;
      final fighter = entry == null
          ? null
          : metaFighter(
              entry,
              board.league,
              collection.repository,
              collection.moves,
            );
      if (fighter == null) {
        missing.add(name);
      } else {
        opponents.add(BattleMember(name, fighter));
        opponentSpecies.add(
          collection.repository.findByName(entry!.species ?? entry.name),
        );
      }
    }
    final byName = <String, MetaEntry>{
      for (final e in data.leagues.values.expand((l) => l)) e.name: e,
    };

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: <Widget>[
        Row(
          children: <Widget>[
            Chip(
              avatar: Icon(
                board.isMega ? Icons.bolt : Icons.emoji_events_outlined,
                size: 18,
              ),
              label: Text(
                'Ligue ${board.label}',
                key: const ValueKey<String>('battle-league'),
              ),
              visualDensity: VisualDensity.compact,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Se change en haut du team builder.',
                style: theme.textTheme.bodySmall,
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Text('Ton équipe', style: theme.textTheme.labelLarge),
        const SizedBox(height: 4),
        Wrap(
          spacing: 6,
          runSpacing: 4,
          children: <Widget>[
            for (final slot in slots)
              TypeChipTint(
                types: slot.species!.types,
                chip: Chip(
                  avatar: PokemonSprite(slot.species, size: 22),
                  label: Text(slot.species!.nameFr),
                  backgroundColor:
                      typeChipColor(context, slot.species!.types),
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  visualDensity: VisualDensity.compact,
                ),
              ),
          ],
        ),
        const SizedBox(height: 10),
        Text('Adversaires', style: theme.textTheme.labelLarge),
        const SizedBox(height: 4),
        Wrap(
          spacing: 6,
          runSpacing: 4,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: <Widget>[
            for (var i = 0; i < names.length; i++)
              TypeChipTint(
                types: byName[names[i]]?.types ?? const <PokeType>[],
                chip: InputChip(
                  key: ValueKey<String>('battle-opponent-$i'),
                  avatar: PokemonSprite(
                    collection.repository
                        .findByName(byName[names[i]]?.species ?? names[i]),
                    size: 22,
                  ),
                  label: Text(names[i]),
                  backgroundColor: typeChipColor(
                    context,
                    byName[names[i]]?.types ?? const <PokeType>[],
                  ),
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  deleteIcon: const Icon(Icons.cancel, size: 18),
                  onDeleted: () =>
                      team.setOpponents(<String>[...names]..removeAt(i)),
                ),
              ),
            ActionChip(
              key: const ValueKey<String>('battle-add-opponent'),
              avatar: const Icon(Icons.add, size: 18),
              label: const Text('Ajouter'),
              onPressed: names.length >= maxBattleOpponents
                  ? null
                  : () => _pickOpponent(context, entries, board),
            ),
          ],
        ),
        if (missing.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              'Absent de la méta ${board.label} : ${missing.join(', ')}.',
              key: const ValueKey<String>('battle-missing'),
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.error,
              ),
            ),
          ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: <Widget>[
            Text('Boucliers', style: theme.textTheme.labelLarge),
            for (final n in const <int>[0, 1, 2])
              ChoiceChip(
                key: ValueKey<String>('battle-matrix-shields-$n'),
                avatar: const Icon(Icons.shield_outlined, size: 16),
                label: Text('$n contre $n'),
                showCheckmark: false,
                visualDensity: VisualDensity.compact,
                selected: _shields == n,
                onSelected: (_) => setState(() => _shields = n),
              ),
          ],
        ),
        const SizedBox(height: 12),
        if (members.isEmpty)
          const _Empty(
            key: ValueKey<String>('battle-empty-team'),
            text: 'Ajoute au moins un Pokémon, avec ses attaques, dans le '
                'team builder.',
          )
        else if (opponents.isEmpty)
          _Empty(
            key: const ValueKey<String>('battle-empty-opponents'),
            text: 'Ajoute 1 à $maxBattleOpponents adversaires de la méta '
                '${board.label}.',
          )
        else
          _Matrix(
            members: members,
            opponents: opponents,
            memberSpecies: memberSpecies,
            opponentSpecies: opponentSpecies,
            shields: _shields,
          ),
      ],
    );
  }

  Future<void> _pickOpponent(
    BuildContext context,
    List<MetaEntry> entries,
    MetaLeague board,
  ) async {
    final picked = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => _OpponentPicker(
        entries: entries,
        taken: widget.team.opponents.toSet(),
        board: board,
        repository: widget.collection.repository,
      ),
    );
    if (picked == null || !mounted) return;
    widget.team.setOpponents(<String>[...widget.team.opponents, picked]);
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

/// Choix d'un adversaire dans la méta de la ligue, avec recherche ; cartes
/// teintées par type, comme la liste méta.
class _OpponentPicker extends StatefulWidget {
  const _OpponentPicker({
    required this.entries,
    required this.taken,
    required this.board,
    required this.repository,
  });

  final List<MetaEntry> entries;
  final Set<String> taken;
  final MetaLeague board;
  final SpeciesRepository repository;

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
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              itemCount: list.length,
              itemBuilder: (context, i) => _pickTile(context, list[i]),
            ),
          ),
        ],
      ),
    );
  }

  Widget _pickTile(BuildContext context, MetaEntry e) {
    final theme = Theme.of(context);
    final taken = widget.taken.contains(e.name);
    return Opacity(
      key: ValueKey<String>('battle-pick-${e.rank}'),
      opacity: taken ? 0.45 : 1,
      child: TypeCard(
        margin: const EdgeInsets.only(bottom: 8),
        types: e.types,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: taken ? null : () => Navigator.of(context).pop(e.name),
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Row(
              children: <Widget>[
                SizedBox(
                  width: 34,
                  child: Text(
                    '${e.rank}',
                    style: theme.textTheme.titleMedium
                        ?.copyWith(fontWeight: FontWeight.w800),
                  ),
                ),
                Container(
                  width: 46,
                  height: 46,
                  margin: const EdgeInsetsDirectional.only(end: 10),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: theme.colorScheme.surface.withValues(alpha: 0.7),
                  ),
                  child: PokemonSprite(
                    widget.repository.findByName(e.species ?? e.name),
                    size: 40,
                  ),
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          Flexible(
                            child: Text(
                              e.name,
                              style: theme.textTheme.titleSmall,
                            ),
                          ),
                          for (final t in e.types)
                            Padding(
                              padding:
                                  const EdgeInsetsDirectional.only(start: 4),
                              child: TypeBadge(t, size: 20),
                            ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        taken
                            ? 'Déjà choisi'
                            : <String>[
                                e.fast.label,
                                for (final c in e.charged) c.label,
                              ].join(' · '),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Matrice des duels : chaque membre contre chaque adversaire.
class _Matrix extends StatelessWidget {
  const _Matrix({
    required this.members,
    required this.opponents,
    required this.memberSpecies,
    required this.opponentSpecies,
    required this.shields,
  });

  final List<BattleMember> members;
  final List<BattleMember> opponents;

  /// Espèces (icônes), dans l'ordre de [members] et [opponents].
  final List<Species?> memberSpecies;
  final List<Species?> opponentSpecies;
  final int shields;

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
    final results = <List<DuelResult>>[
      for (final m in members)
        <DuelResult>[
          for (final o in opponents)
            duelResult(m.fighter, o.fighter, shields: shields),
        ],
    ];
    final wins = results
        .expand((r) => r)
        .where((r) => r.outcome == DuelOutcome.win)
        .length;
    final total = members.length * opponents.length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Card(
          margin: EdgeInsets.zero,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(8, 10, 8, 10),
            child: Table(
              columnWidths: const <int, TableColumnWidth>{
                0: FlexColumnWidth(1.3),
              },
              defaultVerticalAlignment: TableCellVerticalAlignment.middle,
              children: <TableRow>[
                TableRow(
                  children: <Widget>[
                    const SizedBox.shrink(),
                    for (var j = 0; j < opponents.length; j++)
                      Column(
                        children: <Widget>[
                          PokemonSprite(opponentSpecies[j], size: 34),
                          name(opponents[j].name, align: TextAlign.center),
                        ],
                      ),
                  ],
                ),
                for (var i = 0; i < members.length; i++)
                  TableRow(
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          PokemonSprite(memberSpecies[i], size: 30),
                          Expanded(child: name(members[i].name)),
                        ],
                      ),
                      for (var j = 0; j < opponents.length; j++)
                        _cell(context, i, j, results[i][j]),
                    ],
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),
        Text(
          'Ton équipe gagne $wins duel${wins > 1 ? 's' : ''} sur $total.',
          key: const ValueKey<String>('battle-wins'),
          style: theme.textTheme.titleSmall,
        ),
        const SizedBox(height: 4),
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
