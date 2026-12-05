import 'duel.dart';
import 'moves.dart';
import 'poke_type.dart';

/// Étiquette d'une attaque : sa catégorie PvPoke ou sa place par rapport aux
/// types du Pokémon (même type, couverture).
class MoveTag {
  /// Crée une étiquette.
  const MoveTag(this.key, this.label, this.explanation);

  /// Clé stable (clés de widgets).
  final String key;

  /// Nom affiché.
  final String label;

  /// Phrase d'explication, dans le détail de l'attaque.
  final String explanation;
}

/// Étiquettes de [move] pour un Pokémon de [types] : catégorie PvPoke
/// traduite (si connue), puis « Même type » ou « Couverture ».
List<MoveTag> moveTags(Move move, List<PokeType> types) => const <MoveTag>[];

/// Dégâts de base par point d'énergie d'une attaque chargée (bonus de même
/// type compris), ou `null` sans coût connu.
double? damagePerEnergy(Move move, List<PokeType> types) => null;

/// Dégâts de base par tour (0,5 s) d'une attaque immédiate (bonus de même
/// type compris).
double? damagePerTurn(Move move, List<PokeType> types) => null;

/// Énergie rapportée par tour (0,5 s) d'une attaque immédiate, ou `null`
/// sans énergie connue.
double? energyPerTurn(Move move) => null;

/// Durée d'une attaque immédiate en secondes (0,5 s par tour).
double durationSeconds(Move move) => 0;

/// Garde l'import de [moveDamage] utilisé par les fonctions ci-dessus.
// ignore: unused_element
double _base(Move m, List<PokeType> t) => moveDamage(m, t);
