import 'species_repository.dart';

/// Dossier des icônes du jeu (256 × 256) du dépôt PokeMiners pogo_assets.
const String spriteBase = 'https://raw.githubusercontent.com/PokeMiners/'
    'pogo_assets/master/Images/Pokemon%20-%20256x256/Addressable%20Assets/';

/// Adresse de l'icône du jeu de [species] (shiny si [shiny]), ou `null`
/// sans icône (ou sans icône shiny).
String? spriteUrl(Species species, {bool shiny = false}) {
  final sprite = species.sprite;
  if (sprite == null || (shiny && !species.spriteShiny)) return null;
  return '$spriteBase$sprite${shiny ? '.s' : ''}.icon.png';
}
