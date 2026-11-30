import 'meta.dart';
import 'moves.dart';
import 'species_repository.dart';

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

/// Attaques à prêter à [species] hors méta.
List<Move> defaultMoveset(
  Species species,
  MetaLeague board,
  MetaSnapshot meta,
  MoveBook moves,
) =>
    const <Move>[];

/// Matchs estimés de [species] contre les [top] premiers de [board].
MatchupEstimate estimateMatchups(
  Species species,
  MetaLeague board,
  MetaSnapshot meta,
  MoveBook moves,
  SpeciesRepository repository, {
  int top = 50,
}) =>
    const MatchupEstimate(
      beats: <MetaEntry>[],
      losesTo: <MetaEntry>[],
      moves: <Move>[],
    );
