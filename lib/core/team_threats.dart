import 'best_team.dart';
import 'duel.dart';
import 'meta.dart';
import 'moves.dart';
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

/// Vrai si l'adversaire [o] bat le membre [m].
bool threatens(MetaEntry o, TeamCandidate m, {Fighter? opponent}) => false;

/// Adversaires des [top] premiers de [opponents] qui battent le plus de
/// membres de [members].
List<TeamThreat> teamThreats(
  List<TeamCandidate> members,
  List<MetaEntry> opponents, {
  int top = 50,
  List<Fighter?>? opponentFighters,
}) =>
    const <TeamThreat>[];

/// Membre de l'équipe [species] préparé pour le bilan des menaces.
TeamCandidate threatMember(
  Species species,
  MetaLeague board,
  MetaSnapshot meta,
  MoveBook moves, {
  List<Move> chosen = const <Move>[],
  Iv? iv,
  double maxLevel = 50,
  bool shadow = false,
}) =>
    TeamCandidate(
      id: species.nameFr,
      species: species.nameFr,
      shadow: shadow,
      types: species.types,
      moveTypes: const [],
      ivRank: 0,
    );
