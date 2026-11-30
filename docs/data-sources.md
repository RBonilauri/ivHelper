# Sources des données

`assets/species.json` et `assets/moves.json` sont générés par `tool/build_species.py` (`python3 tool/build_species.py GAMEMASTER NOMS_ESPECES MOVES NOMS_ATTAQUES SORTIE_ESPECES SORTIE_ATTAQUES`) à partir de :

- **PvPoke** (`src/data/gamemaster.json`), licence MIT : stats de base, types, attaques immédiates et chargées des espèces et formes régionales, type de chaque attaque, coût d'énergie des attaques chargées (`energy`) et changements de stats (`effects` : cible `self`/`opponent`, crans d'attaque et de défense, probabilité ; `buffs`/`buffTarget`/`buffApplyChance` de PvPoke).
- **PokéAPI** (`data/v2/csv/pokemon_species_names.csv`, `moves.csv`, `move_names.csv`) : noms français des espèces et des attaques. Variantes de Pokémon GO : « Puissance Cachée (Feu) », « Ball’Météo (Eau) », etc. ; repli sur le nom anglais si aucune correspondance.

- **PokeMiners** (`game_masters`, `latest/latest.json`, données du jeu ; 7ᵉ argument facultatif) : pour chaque évolution, coût en bonbons (et pour un purifié), objet (Roche Royale, Pierre Sinnoh… nommés en français dans `ITEMS_FR`, avec la quantité pour les Pièces de Mordudor), module leurre, évolution gratuite après échange, copain et km, jour/nuit/crépuscule/pleine lune, sexe, téléphone à l'envers, attaque requise et quêtes (traduites par `quest_text` : « Attraper 30 Pokémon Poison »…). Champ `evolutions` de `species.json` : `[{to, candy, candyPurified, item, itemCount, lure, tradeFree, buddyKm, buddy, time, gender, upsideDown, move, quest}]`. Les méga ont `megaEnergy`, `megaEnergyNext` et `megaMove` (Méga-Rayquaza). Chaque espèce a aussi `thirdMoveDust`/`thirdMoveCandy` (deuxième attaque chargée) et `buddyDistance`. La ligne évolutive suit PvPoke forme par forme (Miaouss d'Alola → Persian d'Alola seulement) ; quand le jeu connaît l'espèce, seules les évolutions qu'il permet sont gardées (pas de Girafarig → Farigiraf), et une forme régionale évolue toujours vers la forme de sa région si elle existe. Les formes de couleur du jeu (Floette rouge…) se rabattent sur l'espèce, jamais une forme régionale.

- **PokeMiners pogo_assets** (8ᵉ argument facultatif : liste des fichiers de `Images/Pokemon - 256x256/Addressable Assets`, obtenue par un clone sans fichiers `git clone --depth 1 --filter=blob:none --no-checkout` puis `git ls-tree`) : champ `sprite` de `species.json` (`pm<n°>` ou `pm<n°>.f<FORME>`, forme du game master : `pm52.fALOLA`, `pm6.fMEGA_X`, `pm382.fPRIMAL`) et `spriteShiny: false` s'il n'y a pas de `.s.icon.png`. `sprite_of` : forme du jeu, forme tirée de l'identifiant PvPoke, puis icône de l'espèce, `fNORMAL` ou première forme (Floette bleue) ; une méga ou une forme régionale n'accepte que sa propre icône. Les images ne sont pas dans le dépôt : l'appli les télécharge (`lib/core/sprite.dart`). Sans la liste, le workflow quotidien ne régénère pas les espèces.

La table des multiplicateurs de PC (`lib/core/cp_multiplier.dart`) vient de `src/js/pokemon/Pokemon.js` de PvPoke (MIT).

Formes écartées : variantes obscures, costumes. Les méga-évolutions et primo-résurgences sorties (tag `mega` de PvPoke, `released` non faux) sont gardées sous le nom « Méga-<espèce>[ X|Y] » ou « Primo-<espèce> », avec `mega` = nom de l'espèce de base, la même famille et le même stade ; la méta y ajoute `megaGreat`, `megaUltra` et `megaMaster` (`src/data/rankings/mega/overall/rankings-<PC>.json`). Les formes alternatives (Cheniti, Giratina, etc.) portent un libellé anglais entre parenthèses.

La table des types (`lib/core/poke_type.dart`) suit Pokémon GO : super efficace ×1,6, peu efficace ×0,625, immunité des jeux principaux ×0,390625.

## Méta

`assets/meta.json` est généré par `tool/build_meta.py DOSSIER SORTIE [TOP]`. DOSSIER contient `gamemaster.json`, `rankings-1500.json`, `rankings-2500.json` et `rankings-10000.json` (PvPoke, `src/data/rankings/all/overall/`), plus les trois CSV PokéAPI. Le script garde les TOP premiers (300 par défaut), avec la note, le jeu d'attaques recommandé (`moveset`), les meilleurs matchs (`matchups`) et les pires adversaires (`counters`). Les commentaires éditoriaux de PvPoke ne sont pas repris.

La tâche planifiée `.github/workflows/meta.yml` le régénère chaque jour et ne committe que si le classement a changé (la date `updated` reste celle du dernier changement).

La même tâche régénère `assets/species.json` et `assets/moves.json` avec `tool/build_species.py` (le résultat est identique tant que PvPoke ne change rien). S'ils changent, elle écrit la date du jour dans `assets/game_data_version.json` (`{"updated": "AAAA-MM-JJ"}`) ; l'appli télécharge alors les deux fichiers depuis `main` et les met en service au retour suivant dans l'appli.

Les formes alternatives aux stats ou types différents (Kyurem Noir/Blanc, Motisma, Deoxys, Dialga et Palkia Originels…) sont incluses dans `species.json` avec un libellé anglais entre parenthèses ; les costumes, de mêmes stats que la forme de base, restent écartés.

Dans `moves.json`, les attaques immédiates ont aussi `energyGain` (énergie rapportée) et `turns` (durée en tours de 0,5 s), repris de PvPoke, pour les duels estimés de « Ma meilleure équipe ».
