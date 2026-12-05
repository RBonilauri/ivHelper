import 'best_team.dart';
import 'duel.dart';
import 'meta.dart';
import 'moves.dart';
import 'moveset.dart';
import 'poke_type.dart';
import 'species_repository.dart';
import 'stats.dart';

/// Adversaire de la méta qui bat des membres de l'équipe.
class TeamThreat {
  /// Crée une menace.
  const TeamThreat({required this.opponent, required this.beaten});

  /// Adversaire de la méta.
  final MetaEntry opponent;

  /// Indices des membres qu'il bat, dans l'ordre de l'équipe.
  final List<int> beaten;
}

/// Multiplicateur « super efficace » de Pokémon GO.
const double _superEffective = 1.6;

/// Vrai si l'adversaire [o] bat le membre [m].
///
/// Si les deux sont prêts pour un duel ([TeamCandidate.fighter] et
/// [opponent]), le duel estimé décide : [o] doit gagner au moins deux des
/// trois duels (0, 1 et 2 boucliers). Sinon, les matchs PvPoke décident
/// (ceux du membre, puis ceux de l'adversaire) ; à défaut, [o] doit avoir
/// une attaque super efficace sur [m] sans en subir de sa part.
bool threatens(MetaEntry o, TeamCandidate m, {Fighter? opponent}) {
  final mine = m.fighter;
  if (mine != null && opponent != null) return beats(opponent, mine);
  if (m.losesTo.contains(o.name)) return true;
  if (m.beats.contains(o.name)) return false;
  final name = m.metaName;
  if (name != null) {
    if (o.bestMatchups.contains(name)) return true;
    if (o.worstMatchups.contains(name)) return false;
  }
  final attacks = <PokeType>[o.fast.type, for (final c in o.charged) c.type];
  final hits = attacks.any(
    (t) => effectiveness(t, m.types) >= _superEffective,
  );
  if (!hits) return false;
  return !m.moveTypes.any(
    (t) => effectiveness(t, o.types) >= _superEffective,
  );
}

/// Adversaires des [top] premiers de [opponents] qui battent le plus de
/// membres de [members] : au moins deux (ou le seul membre), du plus grand
/// nombre de membres battus au plus petit, puis du mieux classé au moins
/// bien. [opponentFighters] (même ordre que [opponents]) permet les duels
/// estimés.
List<TeamThreat> teamThreats(
  List<TeamCandidate> members,
  List<MetaEntry> opponents, {
  int top = 50,
  List<Fighter?>? opponentFighters,
}) {
  if (members.isEmpty) return const <TeamThreat>[];
  final threshold = members.length == 1 ? 1 : 2;
  final threats = <TeamThreat>[];
  final foes = opponents.take(top).toList();
  for (var i = 0; i < foes.length; i++) {
    final fighter = opponentFighters != null && i < opponentFighters.length
        ? opponentFighters[i]
        : null;
    final beaten = <int>[
      for (var j = 0; j < members.length; j++)
        if (threatens(foes[i], members[j], opponent: fighter)) j,
    ];
    if (beaten.length >= threshold) {
      threats.add(TeamThreat(opponent: foes[i], beaten: beaten));
    }
  }
  threats.sort((a, b) {
    final byCount = b.beaten.length.compareTo(a.beaten.length);
    return byCount != 0 ? byCount : a.opponent.rank.compareTo(b.opponent.rank);
  });
  return threats;
}

/// Membre de l'équipe [species] préparé pour le bilan des menaces dans
/// [board].
///
/// Attaques : celles choisies ([chosen]), sinon celles conseillées par la
/// méta ; pour les types, à défaut, les attaques apprenables. Stats : [iv]
/// au plus haut niveau sous la limite de PC (niveau [maxLevel] au plus) si
/// le Pokémon vient de la collection, sinon le rang 1 d'IV de la ligue.
TeamCandidate threatMember(
  Species species,
  MetaLeague board,
  MetaSnapshot meta,
  MoveBook moves, {
  List<Move> chosen = const <Move>[],
  Iv? iv,
  double maxLevel = 50,
  bool shadow = false,
}) {
  final entry = meta.entryFor(species.nameFr, board, shadow: shadow);
  // Ni attaque choisie ni méta : ses attaques probables, pas toutes ses
  // attaques apprenables à la fois.
  final picks = chosen.isEmpty && entry == null
      ? defaultMoveset(species, board, meta, moves)
      : chosen;
  final chosenFast = <Move>[
    for (final m in picks)
      if (m.isFast) m,
  ];
  final chosenCharged = <Move>[
    for (final m in picks)
      if (!m.isFast) m,
  ];
  final metaFast = entry == null ? null : moves[entry.fast.id];
  final metaCharged = <Move>[
    if (entry != null)
      for (final c in entry.charged)
        if (moves[c.id] case final move?) move,
  ];
  final cap = board.league.cpCap;
  final (Iv stats, double level) = iv == null
      ? bestIvUnderCap(species.base, cap)
      : (iv, levelUnderCap(species.base, iv, cap, maxLevel: maxLevel));
  final fighter = Fighter.of(
    base: species.base,
    iv: stats,
    level: level,
    types: species.types,
    fast: chosenFast.isNotEmpty ? chosenFast.first : metaFast,
    charged: chosenCharged.isNotEmpty ? chosenCharged : metaCharged,
    shadow: shadow,
  );
  final List<PokeType> moveTypes;
  if (picks.isNotEmpty) {
    moveTypes = <PokeType>[for (final m in picks) m.type];
  } else if (entry != null) {
    moveTypes = <PokeType>[
      entry.fast.type,
      for (final c in entry.charged) c.type,
    ];
  } else {
    moveTypes = <PokeType>[
      for (final id in <String>[...species.fastMoves, ...species.chargedMoves])
        if (moves[id] case final move?) move.type,
    ];
  }
  final seen = <PokeType>{};
  return TeamCandidate(
    id: species.nameFr,
    species: species.nameFr,
    shadow: shadow,
    types: species.types,
    moveTypes: <PokeType>[
      for (final t in moveTypes)
        if (seen.add(t)) t,
    ],
    ivRank: 0,
    metaName: entry?.name,
    metaRank: entry?.rank,
    metaScore: entry?.score,
    beats: entry?.bestMatchups ?? const <String>[],
    losesTo: entry?.worstMatchups ?? const <String>[],
    fighter: fighter,
  );
}
