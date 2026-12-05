import 'best_team.dart';
import 'duel.dart';
import 'meta.dart';
import 'moves.dart';
import 'moveset.dart';
import 'species_repository.dart';
import 'team_threats.dart';

export 'moveset.dart' show bestFastMove, defaultMoveset;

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
