import 'meta.dart';
import 'moves.dart';
import 'species_repository.dart';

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
