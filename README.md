<div align="center">

<img src="assets/logo.png" alt="Logo ivHelper : un i dont le point est une pokéball, suivi d'un v" width="120">

# ivHelper

**Le rang PvP de tes Pokémon GO, en ligue Mini, Super, Hyper et Master, en trois appuis, ou directement par-dessus le jeu.**

Flutter · Android · données PvPoke

</div>

---

## À quoi ça sert

Tu as un Pokémon avec ses IV (Attaque / Défense / PV). Tu veux savoir **où il se place** parmi toutes les combinaisons possibles pour la ligue Mini (500 PC), Super (1500 PC), Hyper (2500 PC) et Master (sans limite). ivHelper classe les 4096 combinaisons d'IV de l'espèce et te montre la tienne. Autour de ce calcul : une pastille qui lit l'écran du jeu, une collection, la méta PvPoke, un team builder, la table des types et un générateur de chaînes de recherche.

## Fonctionnalités

**Couleurs de type** (1.3.12) : les cartes et puces des Pokémon prennent la couleur de leur type ; pour un double type, un dégradé va du premier type au second (fond et bordure), partout : collection, méta, équipe, simulation, pastille.

**Navigation (1.2.9)** : barre d'onglets en bas, **Rang · Collection · Méta · Équipe · Outils** (les onglets gardent leur état ; le retour Android revient à Rang avant de quitter). L'onglet Outils réunit la superposition, les chaînes de recherche, la table des types et les réglages ; le menu (☰ sur Rang) garde les outils, l'affichage, le compte et les mises à jour. Les **icônes des Pokémon** (celles du jeu, téléchargées : il faut Internet) s'affichent partout : accueil, dernières recherches, collection (shiny si coché), méta, équipe, fiches.

### Écran de rang (accueil)

- **Saisie par nom ou numéro** du Pokédex, avec suggestions (accents et casse ignorés) et croix pour effacer.
- **Saisie des IV** façon barre d'évaluation du jeu : toucher ou glisser sur les 15 segments, boutons − et +, ou saisie rapide « 15/14/13 » ou « 151413 ».
- **Dernières recherches** : sans Pokémon saisi, les 8 dernières (une par espèce, avec leurs IV).
- **Quatre volets : Mini · 500, Super · 1500, Hyper · 2500, Master · sans limite**, avec ton rang, ton pourcentage et le haut du classement : top 10, puis « Afficher 10 de plus ».
- **Niveau maximal** 50 par défaut, ou 51 (bonus meilleur ami). **Plancher d'IV** « Min 10/10/10 » (216 combinaisons).
- **Enregistrer** dans la collection, avec la ligue et le rang (recalculé à chaque ouverture avec les données actuelles), et en option : attaques (celles de la méta en gras), obscur ou purifié, taille (XXS à XXL), chanceux, shiny, costume. Doublons permis, après confirmation (voir Ma collection).

### Superposition (Android)

Une pastille flotte par-dessus Pokémon GO. Sur la fiche d'un Pokémon, touche « Évaluer » pour afficher les barres, puis la pastille :

- ivHelper **capture l'écran et lit** le nom, les PC, les PV et les trois barres d'IV, et reconnaît le stade d'évolution.
- **Tableau stades × ligues** avec rang et pourcentage ; une case choisit le stade et la ligue.
- Pour la case choisie : **rang dans la méta** de la ligue (et de ses méga dans la ligue méga), et, s'il faut l'améliorer, les **PC visés** et le **coût pour monter** au niveau visé (poussières, bonbons, bonbons L), recalculé selon chanceux, obscur ou purifié.
- **État et taille lus sur la fiche** (1.3.11) : chanceux, obscur (bouton « Purifier » ou attaque Frustration), purifié (attaque Retour) et taille XXS, XS, XL ou XXL sont pré-cochés ; ce qui est lu ou coché dans la pastille est repris dans le menu d'enregistrement.
- **Enregistrer** dans la collection, et **Copier PVP#<rang>** pour renommer le Pokémon dans le jeu.
- Tout se corrige à la main (espèce, barres, meilleur ami, décoché par défaut).

Il faut autoriser l'affichage par-dessus les autres applis et la capture d'écran (demandée à chaque lancement). Le bouton ⏻ ou la notification « Arrêter » ferme tout.

**Lancement rapide**, sans passer par le menu : appui long sur l'icône d'ivHelper puis « Lancer la pastille », ou la tuile **« Pastille ivHelper »** des réglages rapides (à ajouter une fois en modifiant les tuiles du volet de notifications). L'appli lance la pastille puis revient au jeu ; en cas de refus d'une autorisation, le message reste affiché dans l'appli.

### Menu

- **Ma collection** : champ de recherche par nom (accents et majuscules ignorés), liste ou mosaïque (au moins 3 par ligne), case à la couleur du premier type, bordure dorée pour un rang 1, cœur pour les favoris, rang méta de la ligue.
  - Doublons : en enregistrant depuis l'accueil ou la pastille un Pokémon que ta collection a déjà (mêmes champs : espèce, IV, ligue, niveau max, obscur, attaques, taille, chanceux, shiny, costume, méga), une fenêtre propose Annuler ou Enregistrer quand même ; s'il ne fait que remplir des champs vides de celui de la collection, elle propose aussi Mettre à jour (le Pokémon enregistré est complété) ; s'il a moins d'infos, elle le signale aussi.
  - Panneau **Filtres** (replié par défaut), combinables : favoris, ligue, rang d'IV et rang de ligue (Top 1, 10, 50), types du Pokémon, **rôles** (Ouvreur, Finisseur, Relais…, parmi ses deux meilleurs dans la méta de la ligue du tag ; les nombres suivent les autres filtres, zéros compris), attaques **Immédiate** ET/OU **Chargée** (par nom ou par type).
  - Tris : Pokédex (par défaut), rang, nom, type, favoris, rang méta.
  - Fiche : attaques avec barres d'énergie et effets, favori, modifier, voir le rang, voir la fiche méta de sa ligue, supprimer (avec confirmation).
- **Méta** : le top 300 PvPoke en Super, Hyper et Master (formes obscures comprises), et en **Super, Hyper et Master méga** (bouton « Méga » sous les ligues : méga-évolutions admises), mis à jour chaque jour. Le choix de la ligue (ou de la coupe) reste en haut de l'écran pendant qu'on fait défiler la liste. Bouton **« Coupes »** : on choisit d'abord la ligue (Mini, Super, Hyper, Master, celles qui ont des coupes ; par défaut celle des ligues), puis dans un menu compact les seules coupes thématiques de la Ligue de combat GO de cette ligue classées par PvPoke (Rétro, Fantaisie, Volonté, Halloween, Premier, Classique…), celle du moment en tête (flamme, « En cours »), avec leurs règles en français, repliées sous le titre (limite de PC, types admis ou exclus, interdits) et leur top 100 ; les tournois communautaires (Battle Frontier, Devon…) sont écartés. PvPoke retire les anciennes coupes et les remet quand Niantic les reprogramme : la liste suit chaque jour. La fiche Pokémon donne aussi son rang dans chaque coupe où il est classé.
- **Attaques** (fiches de la collection et de la méta) : puissance puis **dégâts de base pour ce Pokémon** (« 65 → 78 » : ×1,2 si l'attaque est de son type, ×1,3 pour une attaque « + » d'un super-méga comme Rafale Psy +), comme les « damage » de PvPoke.
- **Compteurs d'énergie** (« 5 · 4 · 5 ») : nombre d'attaques immédiates avant la 1re, la 2e puis la 3e attaque chargée, l'énergie en trop étant gardée. Dans le détail de chaque attaque chargée (fiche Pokémon, fiche méta, fiche de collection).
- **Méga-évolutions** (version 1.2.0) : « Méga-Dracaufeu X », « Primo-Kyogre »… se cherchent sur l'accueil (rang, stats, types) et dans le team builder. À l'enregistrement d'un Pokémon qui a des méga (depuis l'accueil, la fiche ou la pastille), ses formes méga se cochent dans **« Forme »**, plusieurs à la fois (Méga-Dracaufeu X et Y) ; la fiche les affiche (« Méga : Méga-Dracaufeu X, Méga-Dracaufeu Y »). Filtre **« Méga uniquement »** dans la collection, avec le rang méta de la meilleure forme dans la ligue méga. En ligue méga, ce Pokémon compte sous ses formes méga (badge « Dans ta collection », meilleure équipe avec les stats de chaque méga, jamais deux fois le même Pokémon). Les méga ne sont jamais proposées là où le jeu ne les connaît pas (lecture d'écran de la pastille, chaînes de recherche : un Pokémon méga y est cherché sous son espèce de base).
  - Filtres : la recherche par nom reste visible ; le bouton **« Filtres »** (replié par défaut, avec le nombre de filtres actifs) ouvre types du Pokémon, types des attaques recommandées, **rôles** (un des rôles cochés parmi ses deux meilleurs, plusieurs cochés : un seul suffit ; nombres selon les autres filtres) et « Possédés en <ligue> ». La date de mise à jour est dans le « i » de la barre du haut.
  - Les Pokémon que tu as sont bordés de jaune avec ton meilleur rang.
  - Fiche : attaques recommandées, meilleurs matchs et pires adversaires (en jaune ceux que tu possèdes), « Voir le rang de mes IV », « Ajouter à mon équipe ».
- **Fiche Pokémon** (icône livre : à côté du nom sur l'accueil, dans la fiche méta, la fiche de collection, les emplacements du team builder ; un appui sur un pire adversaire ; bouton « Fiche … dans l'appli » de la pastille) : icône du jeu (bouton **shiny**, il faut Internet), numéro, types, stats de base en barres, **PC max au niveau 40 et 50** (IV 15/15/15), coût de la 2ᵉ attaque chargée et distance de copain ; **ligne évolutive** compacte de la forme (Miaouss d'Alola → Persian d'Alola seulement) avec le coût en bonbons, l'objet (Roche Royale, Pierre Sinnoh…), les conditions (leurre, jour/nuit, copain, sexe, quête, gratuit après échange, purifié) et l'énergie des méga ; meilleurs IV, niveau, PC et stats par ligue avec le **rang dans tout le classement PvPoke** de chaque ligue, Mini comprise (« Méta n° 412 sur 1 156 », et obscur) ; toutes les attaques, celles de la méta en gras selon la ligue choisie ; faiblesses et résistances ; matchs de la méta (en jaune ceux que tu possèdes ; dans une ligue où il n'est pas classé, matchs estimés contre le top 50 par le duel de l'appli) ; tes exemplaires de la collection. Chaque stade ou adversaire ouvre sa propre fiche.
- **Team builder** : une seule ligue pour toute la page, choisie dans la barre fixe du haut (Super, Hyper, Master, et Méga), avec à côté les boutons « Meilleure équipe » et « Simuler » ; elle vaut pour l'import, les rôles, la meilleure équipe, les pires adversaires et la simulation. 3 Pokémon (cartes teintées par type), saisis ou importés de la collection (seulement ceux tagués dans la ligue choisie, avec recherche par nom), une immédiate et deux chargées chacun ; faiblesses, résistances, couverture offensive, et bilan d'équipe repliable. L'équipe est conservée. Le bouton **« Meilleure équipe »** propose, pour la ligue choisie en haut, les trois espèces de ta collection (taguées dans cette ligue) qui contrent le plus d'adversaires du top 50 de la méta PvPoke (duel estimé tour par tour avec tes IV et tes attaques : dégâts réels, énergie des attaques immédiates, coût des chargées, hausses et baisses d'attaque et de défense des chargées comme Close Combat ou Vampibaiser, 0, 1 et 2 boucliers), avec le pourcentage couvert, le nombre d'adversaires battus par au moins deux membres et les menaces restantes. Chaque équipe est placée en ouvreur, relais et finisseur selon les notes PvPoke de ces rôles (« Utiliser cette équipe » les met dans cet ordre). Les équipes sont notées sur la couverture du top 50 ou du top 100 au choix (40 %), la marge des duels de 0 à 1000 comme PvPoke (15 %), la force de leurs membres dans la méta (20 %), leurs rôles (15 %) et la solidité (10 %), moins jusqu'à 10 % si deux membres partagent une faiblesse courante dans la méta (affichée sur la carte), pour qu'une équipe de Pokémon faibles qui couvre tout sur le papier ne passe pas devant une équipe forte ; un Pokémon hors méta sans attaque enregistrée est jugé avec ses attaques les plus probables, pas toutes celles qu'il peut apprendre ; deux **styles** au choix (1.3.14) : **Offensive** (par défaut, la notation ci-dessus : battre le plus d'adversaires) et **Défensive** (perdre le moins : 35 % pour les adversaires qui ne battent pas deux de tes membres, 20 % pour la tenue moyenne des trois membres, 15 % couverture, 15 % force, 15 % rôles, jusqu'à 20 % de moins pour une faiblesse partagée), chaque carte disant combien d'adversaires battent au moins deux membres ; dans les deux styles, 10 % de plus pour le **plan de jeu** (1.3.16) : ton ouvreur contre les 10 meilleurs ouvreurs de la méta (2 boucliers), ton relais contre ceux qui battent ton ouvreur, ton finisseur contre les 10 meilleurs finisseurs (sans bouclier), résumé sur chaque carte (« Ouverture : bat 7/10 ouvreurs · relais : rattrape 2/3 · fin : bat 6/10 finisseurs ») ; **« Imposer un Pokémon »** (épingle, deux au plus, avec recherche) force un ou deux Pokémon de ta collection dans chaque équipe proposée, le reste est choisi autour d'eux ; **« Exclure un Pokémon »** (1.3.15, sans limite, avec recherche) écarte une espèce de toutes les équipes proposées, tous ses exemplaires compris (la forme obscure à part) ; « Utiliser cette équipe » les place dans les trois emplacements. Dans le bilan, la rubrique **« Pires adversaires »** liste les Pokémon du top 50 de la méta de la ligue choisie qui battent le plus de membres de ton équipe, avec le nombre battu (« 3/3 ») et lesquels, d'après le même duel estimé (tes IV si le Pokémon vient de la collection).
- **Simulation de combat** (bouton « Simuler un combat » du team builder) : la **matrice** des duels de ton équipe (1 à 3 Pokémon) contre 1 à 3 adversaires choisis dans la méta PvPoke de la ligue (liste teintée par type comme la méta, avec recherche ; attaques conseillées et meilleurs IV). Chaque case donne la note de duel de 0 à 1000 comme PvPoke (vert gagné, rouge perdu), avec 0, 1 ou 2 boucliers de chaque côté. La ligue est celle choisie en haut du team builder, les adversaires restent choisis d'une visite à l'autre, et un bilan donne le nombre de duels gagnés. Même moteur de duel que « Ma meilleure équipe » : une estimation.
- **Table des types** : touche un type, ou deux pour un double type, pour voir les **5 meilleurs Pokémon de ce type en PvP** (classement PvPoke, ligue au choix, double type dans n'importe quel ordre), sa défense et son attaque.
- **Chaînes de recherche** : le texte à coller dans la recherche du jeu.
  - Onglet **Rang PvP** : la chaîne qui retrouve les meilleurs IV d'une espèce pour une ligue (top 10, 50 ou 100), et des chaînes prêtes à l'emploi.
  - Onglet **Avancée** : générateur à cases (1 appui ajoute, 2 excluent avec « ! », 3 retirent) pour Pokémon ou famille, types, légendaire, chanceux, shiny, obscur, purifié, costume, taille, types et noms d'attaque, attaque élite, étoiles et IV, PC, date de capture. ET/OU dans chaque rubrique, chaîne optimisée à copier.
- **Superposition** : lance la pastille.
- **Compte** : exporter ou importer tout (collection, équipe, recherches, réglages) dans un fichier JSON.
- **Paramètres** : mode Auto / Jour / Nuit et taille de police de 85 à 140 %.

Les explications sont rangées dans de petits **ⓘ** : un appui affiche la phrase. Partout, une attaque d'événement (Élite) porte un astérisque (ex. Hydroblast*).

## Installer sur Android

L'app n'est pas sur le Play Store.

**Première installation** : onglet **Releases** du dépôt, dernière version, télécharger `ivhelper.apk` et l'ouvrir sur le téléphone (autoriser les sources inconnues).

**Mises à jour** : chaque livraison dans `main` publie une Release signée avec la clé fixe d'ivHelper, numérotée par le fichier `VERSION` (1.2.0, puis 1.2.1, 1.2.2…) ; le titre porte aussi le numéro de build (« ivHelper 1.2.1 (build 175) »), que l'app compare au sien. Jusqu'à la 1.1, les Releases s'appelaient `v1.1.N`. Au démarrage, l'app interroge GitHub ; si une version plus récente existe, une bannière propose « Mettre à jour ». L'APK se télécharge dans l'app, l'installeur d'Android s'ouvre et l'appli se ferme (pour ne pas laisser une seconde fiche dans les applis récentes) ; la nouvelle version garde ta collection, ton équipe et tes réglages. Le menu affiche la version installée et un bouton « Vérifier les mises à jour ». En cas d'échec, « Via le navigateur » ouvre l'APK directement.

**Clé de signature** : la CI signe avec la clé fournie par les secrets du dépôt `ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS` et `ANDROID_KEY_PASSWORD` (`tool/configure_signing.py`). Sans ces secrets, l'APK est signé avec une clé de débogage et aucune Release n'est publiée. Les APK de chaque exécution restent disponibles en artefact `ivhelper-apk` dans l'onglet Actions.

**Méta et données du jeu à jour sans réinstaller** : une tâche planifiée (`.github/workflows/meta.yml`, chaque jour à 4 h 17 UTC, ou à la main depuis l'onglet Actions) régénère depuis PvPoke la méta (`assets/meta.json`) ainsi que les espèces et attaques (`assets/species.json`, `assets/moves.json`, datées dans `assets/game_data_version.json`), et ne publie que ce qui a changé. L'app télécharge la méta à l'ouverture de l'onglet Méta ; les espèces et attaques au démarrage et au retour dans l'app, puis les met en service au retour suivant (stats rééquilibrées, nouveaux Pokémon et nouvelles attaques sans attendre une version). Tout est gardé en cache ; sans réseau, l'app retombe sur la copie incluse. La date des données du jeu est affichée dans le menu, sous la version.

**iPhone** : pas de version pour l'instant (phase 4).

## Comment le rang est calculé

Pour chacune des 4096 combinaisons d'IV (0 à 15 pour l'Attaque, la Défense et les PV) :

1. On prend le **plus haut niveau** (par demi-pas, jusqu'au niveau maximal choisi) dont le PC reste sous le plafond de la ligue. En Master, le plafond est fixé à 10 000 PC (comme PvPoke) : tout le monde monte au niveau maximal, et 15/15/15 est rang 1.
2. On calcule le **produit de stats** : `atk × cpm · def × cpm · ⌊pv × cpm⌋`.
3. On trie par produit décroissant, puis PC décroissant, puis IV décroissants. Le rang 1 vaut 100 %, les autres sont en pourcentage du meilleur produit.

Formules : `PC = ⌊atk · √def · √pv · cpm² / 10⌋` (minimum 10), `PV = ⌊pv · cpm⌋` (minimum 10), où `atk`, `def`, `pv` sont les stats de base de l'espèce plus l'IV.

Vérifié sur Flambusard : 15/15/15 est rang 2 246 en Super (niveau 23,5, 1 480 PC) et rang 21 en Hyper au niveau 51 (rang 1 au niveau 50) ; les rangs 1 et 2 Hyper sont 13/15/15 et 13/15/14. En Mini, 15/15/15 est rang 550 (niveau 8, 497 PC) et le rang 1 est 0/14/2 ; en Master, 15/15/15 est rang 1 (niveau 51, 2 522 PC).

Le coût de montée en niveau suit la table du jeu (poussières de 200 à 15 000 par amélioration, bonbons, puis bonbons L à partir du niveau 40) : obscur ×1,2, purifié ×0,9, chanceux ×0,5 sur les poussières, arrondi au supérieur à chaque amélioration ; le niveau 51 est gratuit.

## Développement

### Prérequis

Flutter stable (Dart 3.5 ou plus). Dépendances principales : `material_ui` (Material n'est plus dans le SDK depuis Flutter 3.47), `shared_preferences`, `http`, `open_filex`, `url_launcher`, `file_picker`, `flutter_overlay_window`, et le plugin local `packages/ivhelper_capture`.

```bash
flutter pub get
flutter analyze
flutter test
```

Les dossiers `android/` et `ios/` ne sont pas committés. La CI les génère avec `flutter create --platforms=android --project-name ivhelper --org fr.ivhelper .`, applique le nom « ivHelper », l'activité en `singleTask`, les permissions et les icônes de `tool/android_icons/`, puis compile l'APK. Pour lancer l'app en local, fais la même génération une fois, puis `flutter run`.

### Organisation

| Dossier | Contenu |
|---|---|
| `lib/core/` | Logique pure, sans Flutter, testée : stats, multiplicateurs de PC, rangs, espèces et familles, types, attaques, analyse d'équipe, méta, collection, coût de montée, lecture d'écran, chaînes de recherche |
| `lib/state/` | Contrôleurs : rang, dernières recherches, collection, équipe, méta, mises à jour |
| `lib/settings/` | Réglages, stockage (SharedPreferences), export et import du compte |
| `lib/ui/` | Écrans (rang, collection, méta, team builder, table des types, chaînes de recherche), thème, logo, pastilles de type, bulles ⓘ |
| `lib/overlay/` | Superposition : pastille, panneau, capture et lecture d'écran |
| `packages/ivhelper_capture/` | Plugin Android en Java : capture d'écran (MediaProjection), lecture du texte (ML Kit), copie, fermeture de tâche |
| `assets/species.json` | 1 180 espèces et formes (nom français, stats de base, types, attaques, familles) |
| `assets/moves.json` | 325 attaques (nom français, type, puissance, énergie, effets) |
| `assets/meta.json` | Top 300 PvPoke en Super, Hyper et Master, mis à jour chaque jour |
| `tool/` | `build_species.py`, `build_meta.py`, `build_icon.py`, `configure_signing.py` (signature), `check_mlkit_registrars.py` (contrôle de l'APK), `ci_wait.sh` |
| `docs/` | Sources des données, design et plan d'implémentation |

### Régénérer les données et les icônes

```bash
python3 tool/build_species.py GAMEMASTER NOMS MOVES NOMS_ATTAQUES assets/species.json assets/moves.json   # voir docs/data-sources.md
python3 tool/build_meta.py DOSSIER_SOURCES assets/meta.json        # méta (voir docs/data-sources.md)
python3 tool/build_icon.py                                          # icônes Android + assets/logo.png
```

### Tests

Chaque couche a ses tests : `test/core`, `test/state`, `test/settings`, `test/ui` (widgets) et `test/overlay`, avec des faux services dans `test/support` (aucun réseau en test). La CI (`.github/workflows/ci.yml`) lance analyse et tests, compile et vérifie l'APK, puis publie la Release depuis `main`.

## Feuille de route

- [x] **Phase 1** : saisie manuelle, rang Mini, Super, Hyper et Master, thème, réglages
- [x] **Phase 1 bis** : team builder, table des types, méta à jour, collection, mises à jour dans l'app
- [x] **Phases 2 et 3 (1.1)** : pastille flottante Android, lecture de l'écran, tableau stades × ligues, rang méta et coût de montée
- [x] **Outils** : chaînes de recherche (simple et avancée), export et import du compte
- [ ] **Phase 4** : parcours iPhone (analyse de la dernière capture d'écran)

Le détail est dans [le plan](docs/superpowers/plans/2026-11-24-ivhelper.md) et [le design](docs/superpowers/specs/2026-11-24-pvp-rank-overlay-design.md).

## Données et crédits

Stats de base, multiplicateurs de PC, formes, attaques et classements de la méta : [PvPoke](https://github.com/pvpoke/pvpoke) (licence MIT). Noms français : [PokéAPI](https://pokeapi.co). Coûts d'évolution, objets, énergie méga et coût de la 2ᵉ attaque : game master du jeu publié par [PokeMiners](https://github.com/PokeMiners/game_masters). Icônes des Pokémon : [PokeMiners pogo_assets](https://github.com/PokeMiners/pogo_assets), téléchargées par l'appli, non incluses dans le dépôt. Syntaxe des recherches : aide Niantic et [Pokémon GO Hub](https://db.pokemongohub.net/fr/tools/search-strings). Détails dans [`docs/data-sources.md`](docs/data-sources.md).

ivHelper est un projet personnel, sans lien avec Niantic, Nintendo ou The Pokémon Company. Pokémon et Pokémon GO sont des marques de leurs propriétaires.

## Rôles et attaques (1.3.0)

- **Rôles des Pokémon** : les notes PvPoke de six rôles (Ouvreur, Relais, Finisseur, Chargeur, Attaquant, Régularité) dans chaque ligue et coupe. Les deux meilleurs apparaissent en pastilles sur la fiche méta, la fiche de collection et les emplacements d'équipe. Partout, toucher un rôle (pastille, ligne de la rubrique « Rôles » de la fiche Pokémon, place dans « Ma meilleure équipe ») ouvre une fenêtre qui l'explique, avec sa note ; depuis une pastille, « Voir les 6 rôles ».
- **Attaques** : sous chaque attaque, sa catégorie PvPoke en français (Nuke, Appât, Affaiblissement, Renfort, Contrecoup, Charge rapide…) et « Même type » ou « Couverture ». Un appui ouvre son détail comme sur PvPoke, en tuiles : dégâts, coût en énergie et barres et dégâts par énergie (chargée), ou énergie par attaque et par tour, durée et dégâts par tour (immédiate) ; pour une chargée, les compteurs d'énergie avec chaque immédiate du Pokémon (ils ne sont plus sous les lignes) ; effets. Sur la fiche Pokémon, l'immédiate de la méta (sinon la plus rentable) est en tête de ces compteurs.
- **Ma meilleure équipe** tient compte des rôles (voir plus haut).
