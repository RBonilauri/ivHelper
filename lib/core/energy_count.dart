import 'moves.dart';

/// Nombre d'attaques immédiates [fast] à lancer avant chacune des [throws]
/// premières attaques chargées [charged] lancées dès que possible.
///
/// L'énergie en trop est gardée d'une fois sur l'autre : avec 9 d'énergie
/// par immédiate et une chargée à 40, on obtient 5, puis 4, puis 5. Liste
/// vide si l'une des deux énergies est inconnue.
List<int> energyCounts(Move fast, Move charged, {int throws = 3}) =>
    const <int>[];

/// Compteurs à l'écran : « 5 · 4 · 5 ».
String formatEnergyCounts(List<int> counts) => counts.join(' · ');

/// Compteurs de [fast] vers chaque attaque de [charged] sur une ligne :
/// « Calcination → Rapace 3 · 3 · 3, Lance-Flammes 3 · 3 · 3 » ; `null`
/// si aucun compteur n'est connu.
String? energyCountsLine(Move fast, Iterable<Move> charged) => null;
