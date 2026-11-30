import 'best_team.dart';
import 'duel.dart';
import 'meta.dart';
import 'moves.dart';
import 'species_repository.dart';
import 'team_threats.dart';

/// Matchs estimés d'une espèce hors méta contre le haut d'une ligue.
class MatchupEstimate {
  /// Crée l'estimation.
  const MatchupEstimate({
    required this.beats,
    required this.losesTo,
    required this.moves,
  });

  /// Adversaires battus, du mieux classé au moins bien.
  final List<MetaEntry> beats;

  /// Adversaires qui le battent, du mieux classé au moins bien.
  final List<MetaEntry> losesTo;

  /// Attaques prêtées à l'espèce pour l'estimation.
  final List<Move> moves;
}

/// Attaques à prêter à [species] hors méta : celles que PvPoke lui conseille
/// dans une autre ligue, sinon l'immédiate qui rapporte le plus (dégâts
/// avec le bonus de même type, plus énergie, par tour) et les deux chargées
/// les plus rentables (dégâts par énergie).
List<Move> defaultMoveset(
  Species species,
  MetaLeague board,
  MetaSnapshot meta,
  MoveBook moves,
) {
  final fromMeta = <Move>[
    for (final id in meta.movesetForAnyLeague(species.nameFr, board.key))
      if (moves[id] case final move?) move,
  ];
  if (fromMeta.isNotEmpty) return fromMeta;
  double stab(Move m) => species.types.contains(m.type) ? 1.2 : 1;
  final fast = bestFastMove(species, moves);
  final charged = <Move>[
    for (final id in species.chargedMoves)
      if (moves[id] case final m? when m.energy > 0) m,
  ]..sort(
      (a, b) => (b.power * stab(b) / b.energy)
          .compareTo(a.power * stab(a) / a.energy),
    );
  return <Move>[
    if (fast != null) fast,
    ...charged.take(2),
  ];
}

/// Immédiate de [species] qui rapporte le plus par tour : dégâts avec le
/// bonus de même type plus énergie, divisés par la durée ; `null` sans
/// immédiate connue.
Move? bestFastMove(Species species, MoveBook moves) {
  double stab(Move m) => species.types.contains(m.type) ? 1.2 : 1;
  Move? fast;
  var fastScore = double.negativeInfinity;
  for (final id in species.fastMoves) {
    final m = moves[id];
    if (m == null || m.turns <= 0) continue;
    final score = (m.power * stab(m) + m.energyGain) / m.turns;
    if (score > fastScore) {
      fast = m;
      fastScore = score;
    }
  }
  return fast;
}

/// Matchs estimés de [species] contre les [top] premiers de [board] :
/// rang 1 d'IV de la ligue et attaques de [defaultMoveset], duel estimé
/// tour par tour (0, 1 et 2 boucliers, au moins deux victoires) ; à défaut,
/// les types (attaque ×1,6 sans en subir).
MatchupEstimate estimateMatchups(
  Species species,
  MetaLeague board,
  MetaSnapshot meta,
  MoveBook moves,
  SpeciesRepository repository, {
  int top = 50,
}) {
  final chosen = defaultMoveset(species, board, meta, moves);
  final member = threatMember(species, board, meta, moves, chosen: chosen);
  final beats = <MetaEntry>[];
  final losesTo = <MetaEntry>[];
  for (final o in (meta.leagues[board] ?? const <MetaEntry>[]).take(top)) {
    if (o.species == species.nameFr) continue;
    final fighter = metaFighter(o, board.league, repository, moves);
    if (threatens(o, member, opponent: fighter)) {
      losesTo.add(o);
    } else if (counters(member, o, opponent: fighter)) {
      beats.add(o);
    }
  }
  return MatchupEstimate(beats: beats, losesTo: losesTo, moves: chosen);
}
