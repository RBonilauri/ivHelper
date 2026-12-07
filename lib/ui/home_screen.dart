import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../core/collection.dart';
import '../core/meta.dart';
import '../core/moves.dart';
import '../core/species_repository.dart';
import '../core/stats.dart';
import '../overlay/overlay_services.dart';
import '../settings/account_backup.dart';
import '../settings/account_files.dart';
import '../settings/settings_controller.dart';
import '../state/collection_controller.dart';
import '../state/history_controller.dart';
import '../state/lookup_controller.dart';
import '../state/meta_controller.dart';
import '../state/team_controller.dart';
import '../state/update_controller.dart';
import 'collection_detail_screen.dart';
import 'collection_screen.dart';
import 'duplicate_dialog.dart';
import 'iv_bar.dart';
import 'iv_logo.dart';
import 'meta_screen.dart';
import 'pokemon_screen.dart';
import 'pokemon_sprite.dart';
import 'result_panel.dart';
import 'save_pokemon_sheet.dart';
import 'search_field.dart';
import 'search_string_screen.dart';
import 'settings_drawer.dart';
import 'team_builder_screen.dart';
import 'tools_screen.dart';
import 'type_chart_screen.dart';
import 'update_banner.dart';

/// Écran unique : saisie de l'espèce et des IV, résultats Mini, Super, Hyper et Master.
class HomeScreen extends StatefulWidget {
  /// Crée l'écran à partir du [repository] d'espèces.
  const HomeScreen({
    super.key,
    required this.repository,
    required this.moves,
    required this.settings,
    required this.metaSource,
    required this.updateSource,
    required this.currentBuild,
    required this.overlayLauncher,
    this.launchActions,
    required this.accountFiles,
    this.gameDataUpdated,
  });

  /// Lancement de la pastille flottante.
  final OverlayLauncher overlayLauncher;

  /// Lancements rapides de la pastille, ou `null`.
  final LaunchActions? launchActions;

  /// Fichiers de sauvegarde du compte (export et import).
  final AccountFiles accountFiles;

  /// Source des mises à jour de l'app.
  final UpdateSource updateSource;

  /// Numéro de build de l'app installée.
  final int currentBuild;

  /// Date des données du jeu en service, affichée dans le menu.
  final String? gameDataUpdated;

  /// Source de la méta PvPoke.
  final MetaSource metaSource;

  /// Espèces connues.
  final SpeciesRepository repository;

  /// Attaques connues, pour le team builder.
  final MoveBook moves;

  /// Réglages d'affichage, modifiables depuis la barre latérale.
  final SettingsController settings;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  late final LookupController _controller =
      LookupController(widget.repository);
  final TextEditingController _text = TextEditingController();
  late final TeamController _team = TeamController(
    repository: widget.repository,
    moves: widget.moves,
    store: widget.settings.store,
  );

  late final HistoryController _history =
      HistoryController(widget.settings.store);
  late final CollectionController _collection = CollectionController(
    repository: widget.repository,
    moves: widget.moves,
    store: widget.settings.store,
  );
  League _league = League.great;
  late final UpdateController _update = UpdateController(
    source: widget.updateSource,
    currentBuild: widget.currentBuild,
  );
  late final MetaController _meta = MetaController(
    source: widget.metaSource,
    store: widget.settings.store,
  );

  @override
  void initState() {
    super.initState();
    unawaited(_team.load());
    unawaited(_collection.load());
    unawaited(_history.load());
    _controller.addListener(_recordHistory);
    WidgetsBinding.instance.addObserver(this);
    // La méta sert aussi à mettre en évidence les attaques recommandées.
    unawaited(_meta.ensureLoaded());
    // Les compilations locales (build 0) ne cherchent pas de mise à jour au
    // démarrage ; le bouton du menu reste disponible.
    if (widget.currentBuild > 0) unawaited(_update.check());
    // Raccourci de l'icône ou tuile des réglages rapides : pastille directe.
    widget.launchActions?.listen(
      () => unawaited(_quickBubble()),
      // Bouton « fiche » de la pastille : peut arriver pendant initState, la
      // fiche s'ouvre donc après la première image.
      onPokemon: (name) {
        WidgetsBinding.instance
          ..addPostFrameCallback((_) {
            if (mounted) _openPokemonNamed(context, name);
          })
          ..scheduleFrame();
      },
    );
  }

  /// Lance la pastille sans passer par le menu, puis revient à l'appli
  /// précédente (le jeu) ; en cas de refus, le message reste dans l'appli.
  Future<void> _quickBubble() async {
    // Peut être appelé depuis initState (appli ouverte par le raccourci) :
    // le contexte n'est lu qu'après l'attente.
    final error = await widget.overlayLauncher.start();
    if (!mounted) return;
    if (error == null) {
      await widget.launchActions?.leaveApp();
      return;
    }
    ScaffoldMessenger.maybeOf(context)
      ?..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(duration: const Duration(seconds: 6), content: Text(error)),
      );
  }

  /// Onglets de la barre du bas.
  static const int _rankTab = 0;
  static const int _collectionTab = 1;
  static const int _metaTab = 2;
  static const int _teamTab = 3;
  static const int _toolsTab = 4;

  /// Onglet affiché.
  int _tab = _rankTab;

  /// Onglets déjà ouverts : construits à la première visite, puis gardés.
  final Set<int> _visited = <int>{_rankTab};

  /// Coquille (barre d'onglets et menu des réglages).
  final GlobalKey<ScaffoldState> _shell = GlobalKey<ScaffoldState>();

  /// Affiche l'onglet [tab], par-dessus aucune page.
  void _goTab(int tab) {
    final navigator = Navigator.of(context);
    if (navigator.canPop()) navigator.popUntil((route) => route.isFirst);
    setState(() {
      _tab = tab;
      _visited.add(tab);
    });
  }

  CollectionMetaLink get _collectionMetaLink => CollectionMetaLink(
        entryFor: (entry, league) => _meta.data?.entryFor(
          entry.speciesName,
          league,
          shadow: entry.shadow == ShadowState.shadow,
        ),
        actions: _metaActions,
        rankOf: (name, league) => _meta.data?.entryFor(name, league)?.rank,
      );

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    // La pastille a pu enregistrer des Pokémon pendant que l'app était en
    // arrière-plan : on relit le stockage.
    unawaited(_reloadShared());
  }

  Future<void> _reloadShared() async {
    await widget.settings.store.refresh();
    await _collection.load();
  }

  Future<void> _startOverlay(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    final error = await widget.overlayLauncher.start();
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          duration: const Duration(seconds: 6),
          content: Text(
            error ??
                'Pastille lancée : ouvre un Pokémon dans Pokémon GO, touche '
                    'Évaluer pour voir les barres, puis touche la pastille.',
          ),
        ),
      );
  }

  void _recordHistory() {
    final species = _controller.species;
    if (species != null) _history.record(species.nameFr, _controller.iv);
  }

  /// Affiche [species] avec [iv] sur l'écran de rang.
  void _show(Species species, Iv iv, {double? maxLevel}) {
    final lowest = <int>[iv.atk, iv.def, iv.sta].reduce((a, b) => a < b ? a : b);
    if (lowest < _controller.minIv) _controller.setMinIv(0);
    _controller.selectSpecies(species);
    if (maxLevel != null) _controller.setMaxLevel(maxLevel);
    _controller.setIv(iv);
    _text.text = species.nameFr;
  }

  /// Applique une saisie rapide « 15/14/13 ».
  void _quickIv(String text) {
    final v = parseIvText(text);
    if (v == null) return;
    final iv = Iv(v[0], v[1], v[2]);
    if (v.any((x) => x < _controller.minIv)) _controller.setMinIv(0);
    _controller.setIv(iv);
  }

  void _openEntry(BuildContext context, CollectionEntry entry) {
    final species = widget.repository.findByName(entry.speciesName);
    if (species == null) return;
    _goTab(_rankTab);
    _show(species, entry.iv, maxLevel: entry.maxLevel);
  }

  void _save(BuildContext context) {
    final species = _controller.species;
    if (species == null) return;
    final iv = _controller.iv;
    final maxLevel = _controller.maxLevel;
    final messenger = ScaffoldMessenger.of(context);
    // Une méga est enregistrée sous son espèce de base, avec la forme méga
    // cochée : le rang des IV est celui de l'espèce de base.
    final base = widget.repository.baseOf(species);
    unawaited(
      showSaveSheet(
        context,
        SavePokemonSheet(
          species: species,
          iv: iv,
          moves: widget.moves,
          initialLeague: _league,
          metaMoves: _metaMoves,
          megaForms: widget.repository.megasOf(base),
          initialMega: species.isMega ? species.nameFr : null,
          rankFor: (league) => _collection.rankFor(base, iv, maxLevel, league),
          onSave: (options) => unawaited(
            _store(species, iv, maxLevel, options, messenger),
          ),
        ),
      ),
    );
  }

  /// Enregistre [species] dans la collection ; s'il ressemble à une entrée
  /// existante (mêmes champs, ou des infos en plus ou en moins), demande
  /// d'abord quoi faire.
  Future<void> _store(
    Species species,
    Iv iv,
    double maxLevel,
    SaveOptions options,
    ScaffoldMessengerState messenger,
  ) async {
    final match = _collection.duplicateOf(species, iv, maxLevel, options);
    if (match != null) {
      // Laisser le menu d'enregistrement se fermer avant la fenêtre.
      await Future<void>.value();
      if (!mounted) return;
      final name = widget.repository.baseOf(species).nameFr;
      final choice = await confirmDuplicate(context, match, name: name);
      if (!mounted) return;
      switch (choice) {
        case DuplicateChoice.cancel:
          return;
        case DuplicateChoice.update:
          _collection.mergeInto(match.entry.id, species, options);
          _savedBar(
            messenger,
            '$name ${iv.atk}/${iv.def}/${iv.sta} mis à jour '
            '(${match.entry.league.label}, rang ${match.entry.rank})',
          );
          return;
        case DuplicateChoice.saveAnyway:
          break;
      }
    }
    final entry = _collection.add(species, iv, maxLevel, options);
    _savedBar(
      messenger,
      '${species.nameFr} ${iv.atk}/${iv.def}/${iv.sta} '
      'enregistré (${entry.league.label}, rang ${entry.rank})',
    );
  }

  /// Bandeau après un enregistrement, avec « Voir » vers la collection.
  void _savedBar(ScaffoldMessengerState messenger, String text) {
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          duration: const Duration(seconds: 5),
          persist: false,
          content: Text(text),
          action: SnackBarAction(
            label: 'Voir',
            onPressed: () {
              if (mounted) _goTab(_collectionTab);
            },
          ),
        ),
      );
  }

  /// Exporte le compte dans un fichier choisi par l'utilisateur.
  Future<void> _exportAccount(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      final now = DateTime.now();
      final text = await exportAccount(widget.settings.store, now: now);
      final count = previewAccount(text).pokemonCount;
      final saved = await widget.accountFiles.save(accountFileName(now), text);
      if (!saved) return;
      messenger.showSnackBar(
        SnackBar(content: Text('Compte exporté ($count Pokémon).')),
      );
    } on Exception catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('Export impossible : $e')));
    }
  }

  /// Importe un compte : vérifie le fichier, demande confirmation, remplace
  /// les données puis recharge l'app.
  Future<void> _importAccount(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    final String? text;
    try {
      text = await widget.accountFiles.pick();
    } on Exception catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('Import impossible : $e')));
      return;
    }
    if (text == null) return;
    final AccountSummary summary;
    try {
      summary = previewAccount(text);
    } on AccountImportException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
      return;
    }
    if (!context.mounted) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Remplacer ton compte ?'),
        content: Text(
          'Ta collection, ton équipe, tes dernières recherches et tes réglages '
          "seront remplacés par ceux du fichier (${summary.pokemonCount} "
          'Pokémon).',
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Importer'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await importAccount(widget.settings.store, text);
    await widget.settings.load();
    await _collection.load();
    await _team.load();
    await _history.load();
    messenger.showSnackBar(
      SnackBar(
        content: Text('Compte importé (${summary.pokemonCount} Pokémon).'),
      ),
    );
  }

  /// Actions de la fiche méta (onglet Méta et fiche de collection).
  MetaActions get _metaActions => MetaActions(
        ownedRank: _ownedRank,
        isOwned: (name) {
          final n = name.replaceFirst(' (Obscur)', '');
          return _collection.ownedSpecies.contains(n) ||
              _collection.entries.any((e) => e.megaForms.contains(n));
        },
        checkIvs: _checkIvs,
        addToTeam: (context, entry) => unawaited(_addToTeam(context, entry)),
        moves: widget.moves,
        openPokemon: _openPokemonNamed,
        speciesOf: widget.repository.exact,
      );

  /// Ouvre la fiche Pokémon de [species].
  void _openPokemon(BuildContext context, Species species) {
    unawaited(
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => PokemonScreen(
            species: species,
            repository: widget.repository,
            moves: widget.moves,
            meta: _meta,
            collection: _collection,
          ),
        ),
      ),
    );
  }

  /// Ouvre la fiche Pokémon de l'espèce nommée (« (Obscur) » ignoré).
  void _openPokemonNamed(BuildContext context, String name) {
    final species =
        widget.repository.findByName(name.replaceFirst(' (Obscur)', ''));
    if (species != null) _openPokemon(context, species);
  }

  /// Attaques recommandées par la méta pour [species] dans [league].
  List<String> _metaMoves(Species species, League league, ShadowState shadow) =>
      _meta.data?.movesetForAnyLeague(
        species.nameFr,
        league.key,
        shadow: shadow == ShadowState.shadow,
      ) ??
      const <String>[];

  /// Meilleur rang en collection pour [entry] dans [league] : même espèce,
  /// même état obscur, tag de la ligue.
  int? _ownedRank(MetaEntry entry, MetaLeague league) {
    final target = league.league;
    final name = entry.species;
    // Une méga de la méta : les Pokémon dont c'est la forme méga cochée.
    final mega = name == null ? null : widget.repository.findByName(name);
    final isMega = mega != null && mega.isMega && mega.nameFr == name;
    if (isMega && !league.isMega) return null;
    int? best;
    for (final e in _collection.entries) {
      if (e.league != target) continue;
      if (isMega) {
        if (!e.megaForms.contains(name)) continue;
      } else {
        if (e.speciesName != name) continue;
        if ((e.shadow == ShadowState.shadow) != entry.shadow) continue;
      }
      if (best == null || e.rank < best) best = e.rank;
    }
    return best;
  }

  void _checkIvs(BuildContext context, MetaEntry entry) {
    final species = widget.repository.findByName(entry.species ?? '');
    if (species == null) return;
    _goTab(_rankTab);
    _controller.selectSpecies(species);
    _text.text = species.nameFr;
  }

  Future<void> _addToTeam(BuildContext context, MetaEntry entry) async {
    final species = widget.repository.findByName(entry.species ?? '');
    if (species == null) return;
    final messenger = ScaffoldMessenger.of(context);
    final slots = _team.slots;
    final index = await showDialog<int>(
      context: context,
      builder: (context) => SimpleDialog(
        title: const Text('Ajouter dans quel emplacement ?'),
        children: <Widget>[
          for (var i = 0; i < slots.length; i++)
            SimpleDialogOption(
              onPressed: () => Navigator.of(context).pop(i),
              child: Text(
                'Emplacement ${i + 1} · '
                '${slots[i].species?.nameFr ?? 'vide'}',
              ),
            ),
        ],
      ),
    );
    if (index == null || !mounted) return;
    _team.place(
      index,
      species,
      fastId: entry.fast.id,
      chargedIds: <String>[for (final c in entry.charged) c.id],
    );
    messenger.showSnackBar(
      SnackBar(
        duration: const Duration(seconds: 5),
        persist: false,
        content: Text('${species.nameFr} ajouté à l\'emplacement ${index + 1}'),
        action: SnackBarAction(
          label: 'Voir',
          onPressed: () {
            if (mounted) _goTab(_teamTab);
          },
        ),
      ),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    _team.dispose();
    _meta.dispose();
    _collection.dispose();
    WidgetsBinding.instance.removeObserver(this);
    _controller.removeListener(_recordHistory);
    _history.dispose();
    _update.dispose();
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Retour Android : d'un autre onglet, on revient à l'onglet Rang avant
    // de quitter l'appli.
    return PopScope(
      canPop: _tab == _rankTab,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _goTab(_rankTab);
      },
      child: Scaffold(
        key: _shell,
        endDrawer: SettingsDrawer(
          settings: widget.settings,
          onStartOverlay: () => unawaited(_startOverlay(context)),
          onOpenSearch: () => _openSearch(context),
          onExportAccount: () => unawaited(_exportAccount(context)),
          onImportAccount: () => unawaited(_importAccount(context)),
          update: _update,
          gameDataUpdated: widget.gameDataUpdated,
          onOpenTypes: () => _openTypes(context),
        ),
        body: IndexedStack(
          index: _tab,
          children: <Widget>[
            _rankPage(context),
            if (_visited.contains(_collectionTab))
              CollectionScreen(
                collection: _collection,
                onOpen: _openEntry,
                metaMoves: _metaMoves,
                metaLink: _collectionMetaLink,
              )
            else
              const SizedBox.shrink(),
            if (_visited.contains(_metaTab))
              MetaScreen(
                meta: _meta,
                collectionChanges: _collection,
                actions: _metaActions,
              )
            else
              const SizedBox.shrink(),
            if (_visited.contains(_teamTab))
              TeamBuilderScreen(
                team: _team,
                collection: _collection,
                meta: _meta,
                openPokemon: _openPokemon,
              )
            else
              const SizedBox.shrink(),
            if (_visited.contains(_toolsTab))
              ToolsScreen(
                onOpenTypes: () => _openTypes(context),
                onOpenSearch: () => _openSearch(context),
                onStartOverlay: () => unawaited(_startOverlay(context)),
                onOpenSettings: () => _shell.currentState?.openEndDrawer(),
              )
            else
              const SizedBox.shrink(),
          ],
        ),
        bottomNavigationBar: NavigationBar(
          selectedIndex: _tab,
          onDestinationSelected: _goTab,
          destinations: const <Widget>[
            NavigationDestination(
              key: ValueKey<String>('nav-rank'),
              icon: Icon(Icons.query_stats_outlined),
              selectedIcon: Icon(Icons.query_stats),
              label: 'Rang',
            ),
            NavigationDestination(
              key: ValueKey<String>('nav-collection'),
              icon: Icon(Icons.collections_bookmark_outlined),
              selectedIcon: Icon(Icons.collections_bookmark),
              label: 'Collection',
            ),
            NavigationDestination(
              key: ValueKey<String>('nav-meta'),
              icon: Icon(Icons.emoji_events_outlined),
              selectedIcon: Icon(Icons.emoji_events),
              label: 'Méta',
            ),
            NavigationDestination(
              key: ValueKey<String>('nav-team'),
              icon: Icon(Icons.groups_outlined),
              selectedIcon: Icon(Icons.groups),
              label: 'Équipe',
            ),
            NavigationDestination(
              key: ValueKey<String>('nav-tools'),
              icon: Icon(Icons.handyman_outlined),
              selectedIcon: Icon(Icons.handyman),
              label: 'Outils',
            ),
          ],
        ),
      ),
    );
  }

  void _openSearch(BuildContext context) => unawaited(
        Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => SearchStringScreen(
              repository: widget.repository,
              moves: widget.moves,
            ),
          ),
        ),
      );

  void _openTypes(BuildContext context) => unawaited(
        Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => TypeChartScreen(
              meta: _meta,
              repository: widget.repository,
              onOpen: _openPokemon,
            ),
          ),
        ),
      );

  /// Onglet Rang : recherche d'une espèce, IV et classement.
  Widget _rankPage(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Row(
          children: <Widget>[
            IvLogo(size: 34),
            SizedBox(width: 10),
            Text('ivHelper', style: TextStyle(fontWeight: FontWeight.w800)),
          ],
        ),
        actions: <Widget>[
          IconButton(
            tooltip: 'Paramètres',
            icon: const Icon(Icons.menu),
            onPressed: () => _shell.currentState?.openEndDrawer(),
          ),
        ],
      ),
      body: SafeArea(
        child: ListenableBuilder(
          listenable: Listenable.merge(<Listenable>[_controller, _update, _history]),
          builder: (context, _) => ListView(
            padding: const EdgeInsets.all(16),
            children: <Widget>[
              if (_update.showBanner) ...<Widget>[
                UpdateBanner(update: _update),
                const SizedBox(height: 12),
              ],
              SearchField(
                controller: _text,
                label: 'Pokémon (nom ou numéro)',
                hint: 'Flambusard ou 663',
                onChanged: _controller.setQuery,
              ),
              ..._suggestions(),
              const SizedBox(height: 12),
              _ivRow(),
              const SizedBox(height: 12),
              SegmentedButton<double>(
                segments: const <ButtonSegment<double>>[
                  ButtonSegment<double>(value: 50, label: Text('Max 50')),
                  ButtonSegment<double>(
                    value: 51,
                    label: Text('Max 51 (ami)'),
                  ),
                ],
                selected: <double>{_controller.maxLevel},
                onSelectionChanged: (selection) =>
                    _controller.setMaxLevel(selection.first),
              ),
              const SizedBox(height: 8),
              SegmentedButton<int>(
                segments: const <ButtonSegment<int>>[
                  ButtonSegment<int>(value: 0, label: Text('Tous les IV')),
                  ButtonSegment<int>(
                    value: 10,
                    label: Text('Min 10/10/10'),
                  ),
                ],
                selected: <int>{_controller.minIv},
                onSelectionChanged: (selection) =>
                    _controller.setMinIv(selection.first),
              ),
              const SizedBox(height: 16),
              ..._results(context),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _suggestions() {
    if (_controller.species != null || !_controller.hasUnknownQuery) {
      return const <Widget>[];
    }
    final suggestions = _controller.suggestions;
    if (suggestions.isEmpty) {
      return const <Widget>[
        Padding(
          padding: EdgeInsets.only(top: 8),
          child: Text('Espèce inconnue'),
        ),
      ];
    }
    return <Widget>[
      Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Wrap(
          spacing: 8,
          children: <Widget>[
            for (final s in suggestions)
              ActionChip(
                label: Text(s.nameFr),
                onPressed: () {
                  _controller.selectSpecies(s);
                  _text.text = s.nameFr;
                },
              ),
          ],
        ),
      ),
    ];
  }

  Widget _ivRow() {
    final iv = _controller.iv;
    final min = _controller.minIv;
    return Column(
      children: <Widget>[
        IvBar(
          label: 'Atk',
          value: iv.atk,
          min: min,
          onChanged: (v) => _controller.setIv(Iv(v, iv.def, iv.sta)),
        ),
        IvBar(
          label: 'Déf',
          value: iv.def,
          min: min,
          onChanged: (v) => _controller.setIv(Iv(iv.atk, v, iv.sta)),
        ),
        IvBar(
          label: 'PV',
          value: iv.sta,
          min: min,
          onChanged: (v) => _controller.setIv(Iv(iv.atk, iv.def, v)),
        ),
        const SizedBox(height: 4),
        TextField(
          key: const ValueKey<String>('quick-iv'),
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(
            labelText: 'Saisie rapide des IV',
            hintText: '15/14/13 ou 151413',
            prefixIcon: Icon(Icons.bolt),
            isDense: true,
          ),
          onChanged: _quickIv,
          onSubmitted: _quickIv,
        ),
      ],
    );
  }

  List<Widget> _recent() {
    final items = _history.items;
    if (items.isEmpty) return const <Widget>[];
    final theme = Theme.of(context);
    return <Widget>[
      Row(
        children: <Widget>[
          const Icon(Icons.history, size: 20),
          const SizedBox(width: 6),
          Expanded(
            child: Text('Dernières recherches', style: theme.textTheme.titleSmall),
          ),
          TextButton(onPressed: _history.clear, child: const Text('Effacer')),
        ],
      ),
      Wrap(
        spacing: 6,
        runSpacing: 6,
        children: <Widget>[
          for (final h in items)
            if (widget.repository.findByName(h.speciesName) case final s?)
              ActionChip(
                key: ValueKey<String>('recent-${h.speciesName}'),
                avatar: ExcludeSemantics(child: PokemonSprite(s, size: 24)),
                label: Text(
                  '${h.speciesName} · ${h.iv.atk}/${h.iv.def}/${h.iv.sta}',
                ),
                onPressed: () => _show(s, h.iv),
              ),
        ],
      ),
    ];
  }

  List<Widget> _results(BuildContext context) {
    final species = _controller.species;
    final result = _controller.result;
    if (species == null || result == null) return _recent();
    return <Widget>[
      Row(
        children: <Widget>[
          PokemonSprite(species, size: 48),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              '${species.nameFr} · n° ${species.dex}',
              style: Theme.of(context)
                  .textTheme
                  .titleMedium
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
          ),
          IconButton(
            key: const ValueKey<String>('open-pokemon'),
            tooltip: 'Fiche Pokémon',
            icon: const Icon(Icons.menu_book_outlined),
            onPressed: () => _openPokemon(context, species),
          ),
          // Écran étroit : bouton icône seul, pour ne pas écraser le nom.
          if (MediaQuery.sizeOf(context).width < 380)
            IconButton.filledTonal(
              key: const ValueKey<String>('save-compact'),
              tooltip: 'Enregistrer',
              icon: const Icon(Icons.bookmark_add_outlined),
              onPressed: () => _save(context),
            )
          else
            FilledButton.tonalIcon(
              onPressed: () => _save(context),
              icon: const Icon(Icons.bookmark_add_outlined),
              label: const Text('Enregistrer'),
            ),
        ],
      ),
      const SizedBox(height: 8),
      ResultPanel(
        species: species,
        result: result,
        onLeagueChanged: (league) => _league = league,
      ),
    ];
  }
}
