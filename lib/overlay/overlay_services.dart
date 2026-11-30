import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter_overlay_window/flutter_overlay_window.dart';
import 'package:ivhelper_capture/ivhelper_capture.dart';

import '../core/screen_reading.dart';
import '../core/species_repository.dart';

/// Lit l'écran du jeu et reconnaît le Pokémon affiché.
abstract interface class ScreenScanner {
  /// Capture l'écran, lit le texte et les barres, et reconnaît le Pokémon.
  Future<ScanResult> scan();
}

/// Taille et comportement de la fenêtre flottante.
abstract interface class OverlayWindow {
  /// Réduit la fenêtre à la pastille.
  Future<void> showBubble();

  /// Agrandit la fenêtre en panneau de résultats.
  Future<void> showPanel();

  /// Masque ou réaffiche la fenêtre (pendant la capture).
  Future<void> setVisible({required bool visible});

  /// Ferme la pastille et la capture.
  Future<void> stopAll();

  /// Copie [text] dans le presse-papiers ; vrai si c'est fait.
  Future<bool> copyText(String text);

  /// Repasse en pastille et ouvre l'appli sur la fiche de [speciesName].
  Future<void> openInApp(String speciesName);
}

/// Lecture réelle : MediaProjection, ML Kit et analyse des barres.
class DeviceScreenScanner implements ScreenScanner {
  /// Crée le lecteur pour les espèces de [repository].
  DeviceScreenScanner(this.repository, this.window);

  /// Espèces connues.
  final SpeciesRepository repository;

  /// Fenêtre à masquer pendant la capture.
  final OverlayWindow window;

  @override
  Future<ScanResult> scan() async {
    await window.setVisible(visible: false);
    await Future<void>.delayed(const Duration(milliseconds: 350));
    final CapturedScreen shot;
    try {
      shot = await IvhelperCapture.capture();
    } finally {
      await window.setVisible(visible: true);
    }
    final image = await _decode(shot.path);
    final text = parseScreenText(ocrLinesOf(shot));
    return identify(repository, text, readAppraisal(image, text));
  }

  /// Décode la capture PNG en pixels RGBA pour lire les barres.
  static Future<RgbaImage> _decode(String path) async {
    final bytes = await File(path).readAsBytes();
    if (bytes.isEmpty) {
      throw StateError("La capture de l'écran est vide.");
    }
    final codec = await ui.instantiateImageCodec(bytes);
    final frame = await codec.getNextFrame();
    final data =
        await frame.image.toByteData(format: ui.ImageByteFormat.rawRgba);
    if (data == null) {
      throw StateError("La capture de l'écran est illisible.");
    }
    return RgbaImage(
      frame.image.width,
      frame.image.height,
      data.buffer.asUint8List(),
    );
  }
}

/// Lignes lues par ML Kit (côté Android, sur le Bitmap de la capture).
List<OcrLine> ocrLinesOf(CapturedScreen shot) => <OcrLine>[
      for (final l in shot.lines)
        OcrLine(
          l.text,
          l.left.toDouble(),
          l.top.toDouble(),
          l.right.toDouble(),
          l.bottom.toDouble(),
        ),
    ];

/// Message court d'un échec de lecture, sans la pile Java des erreurs natives.
String describeScanError(Object error) {
  final detail = switch (error) {
    PlatformException(:final message?) => message,
    StateError(:final message) => message,
    _ => '$error',
  };
  return 'Lecture impossible : ${detail.split('\n').first.trim()}';
}

/// Fenêtre réelle du plugin flutter_overlay_window.
class PluginOverlayWindow implements OverlayWindow {
  /// Crée la fenêtre.
  const PluginOverlayWindow();

  /// Côté de la pastille, en dp.
  static const int bubbleSize = 64;

  @override
  Future<void> showBubble() async {
    await FlutterOverlayWindow.updateFlag(OverlayFlag.defaultFlag);
    await FlutterOverlayWindow.resizeOverlay(bubbleSize, bubbleSize, true);
  }

  @override
  Future<void> showPanel() async {
    final screen = await FlutterOverlayWindow.getScreenSize();
    final height = (screen.y * 0.82).round();
    await FlutterOverlayWindow.updateFlag(OverlayFlag.focusPointer);
    await FlutterOverlayWindow.resizeOverlay(
      WindowSize.matchParent,
      height,
      false,
    );
    await FlutterOverlayWindow.moveOverlay(
      OverlayPosition(0, screen.y - height - 24),
    );
  }

  @override
  Future<void> setVisible({required bool visible}) async {
    await FlutterOverlayWindow.setOverlayVisible(visible: visible);
  }

  @override
  Future<void> stopAll() async {
    await IvhelperCapture.stop();
    await FlutterOverlayWindow.closeOverlay();
  }

  @override
  Future<void> openInApp(String speciesName) async {
    await showBubble();
    await IvhelperCapture.openApp('$pokemonActionPrefix$speciesName');
  }

  /// Dans la pastille, `Clipboard.setData` est sans effet (pas d'activité,
  /// donc pas de gestionnaire du canal « flutter/platform ») : on passe par
  /// le plugin natif, et seulement à défaut par `Clipboard`.
  @override
  Future<bool> copyText(String text) async {
    try {
      if (await IvhelperCapture.copyText(text)) return true;
    } on PlatformException {
      // Repli ci-dessous.
    } on MissingPluginException {
      // Repli ci-dessous.
    }
    await Clipboard.setData(ClipboardData(text: text));
    return true;
  }
}

/// Préfixe de la demande « ouvrir la fiche Pokémon » envoyée par la pastille.
const String pokemonActionPrefix = 'pokemon:';

/// Nom de l'espèce d'une demande « pokemon:<nom> », ou `null`.
String? pokemonOfAction(String action) {
  if (!action.startsWith(pokemonActionPrefix)) return null;
  final name = action.substring(pokemonActionPrefix.length).trim();
  return name.isEmpty ? null : name;
}

/// Côté en pixels physiques d'une fenêtre de [dp] dp : `showOverlay` du
/// plugin prend des pixels bruts (64 donnait une pastille de 24 dp), alors
/// que `resizeOverlay` prend des dp.
int overlayPixels(int dp, double ratio) => (dp * ratio).round();

/// Lance la pastille depuis l'app.
abstract interface class OverlayLauncher {
  /// Demande les autorisations et affiche la pastille ; renvoie un message
  /// d'erreur, ou `null` si tout va bien.
  Future<String?> start();
}

/// Lancements rapides de la pastille : appui long sur l'icône de l'appli
/// (raccourci « Lancer la pastille ») et tuile des réglages rapides
/// d'Android.
abstract interface class LaunchActions {
  /// Appelle [onBubble] à chaque demande de pastille, et [onPokemon] à
  /// chaque demande de fiche Pokémon (bouton de la pastille), y compris
  /// celle qui a ouvert l'appli avant l'écoute.
  void listen(
    void Function() onBubble, {
    void Function(String speciesName)? onPokemon,
  });

  /// Renvoie l'appli en arrière-plan pour retrouver l'appli précédente (le
  /// jeu).
  Future<void> leaveApp();
}

/// Lancements rapides reçus par le plugin local `ivhelper_capture`.
class PluginLaunchActions implements LaunchActions {
  /// Crée la source.
  const PluginLaunchActions();

  @override
  void listen(
    void Function() onBubble, {
    void Function(String speciesName)? onPokemon,
  }) {
    if (!Platform.isAndroid) return;
    Future<void> take() async {
      final action = await IvhelperCapture.takeLaunchAction();
      if (action == null) return;
      if (action == 'bubble') {
        onBubble();
      } else if (pokemonOfAction(action) case final name?) {
        onPokemon?.call(name);
      }
    }

    IvhelperCapture.onLaunchAction(take);
    unawaited(take());
  }

  @override
  Future<void> leaveApp() => IvhelperCapture.moveToBack();
}

/// Lancement réel : autorisation de superposition, capture, pastille.
class PluginOverlayLauncher implements OverlayLauncher {
  /// Crée le lanceur.
  const PluginOverlayLauncher();

  @override
  Future<String?> start() async {
    if (!Platform.isAndroid) {
      return 'La superposition n\'existe que sur Android.';
    }
    if (!await FlutterOverlayWindow.isPermissionGranted()) {
      final granted = await FlutterOverlayWindow.requestPermission();
      if (granted != true) {
        return 'Autorise ivHelper à s\'afficher par-dessus les autres '
            'applications, puis relance la superposition.';
      }
    }
    if (!await IvhelperCapture.requestCapture()) {
      return 'La capture d\'écran a été refusée.';
    }
    if (await FlutterOverlayWindow.isActive()) {
      await FlutterOverlayWindow.closeOverlay();
    }
    final side = overlayPixels(
      PluginOverlayWindow.bubbleSize,
      ui.PlatformDispatcher.instance.views.first.devicePixelRatio,
    );
    await FlutterOverlayWindow.showOverlay(
      height: side,
      width: side,
      alignment: OverlayAlignment.centerRight,
      enableDrag: true,
      positionGravity: PositionGravity.auto,
      overlayTitle: 'ivHelper',
      overlayContent: 'Pastille active',
    );
    return null;
  }
}
