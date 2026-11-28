import 'dart:convert';

/// Numéro de build de cette app, fixé par la CI (`--dart-define=BUILD_NUMBER`).
/// Vaut 0 pour une compilation locale.
const int currentBuildNumber = int.fromEnvironment('BUILD_NUMBER');

/// Nom de version fixé par la CI (`--dart-define=VERSION_NAME`, fichier
/// `VERSION` : `1.2.0`, `1.2.1`…).
const String currentVersionName = String.fromEnvironment('VERSION_NAME');

/// Une version publiée sur GitHub (Release) avec son APK.
class AppRelease {
  /// Crée une version.
  const AppRelease({
    required this.buildNumber,
    required this.versionName,
    required this.apkUrl,
    required this.pageUrl,
  });

  /// Numéro de build (croissant d'une version à l'autre).
  final int buildNumber;

  /// Nom de version affiché (par exemple `1.0.42`).
  final String versionName;

  /// Adresse de téléchargement de l'APK.
  final Uri apkUrl;

  /// Page de la Release sur GitHub.
  final Uri pageUrl;

  /// Vrai si cette version est plus récente que le build [current].
  bool isNewerThan(int current) => buildNumber > current;
}

/// Lit la réponse de l'API GitHub `releases/latest`.
///
/// Depuis la 1.2.0, le titre porte la version et le numéro de build
/// (« ivHelper 1.2.1 (build 175) ») ; avant, l'étiquette `v1.1.N` portait le
/// build en dernier chiffre. Renvoie `null` sans l'un ni l'autre, ou sans APK.
AppRelease? parseLatestRelease(String source) {
  final Object? root;
  try {
    root = jsonDecode(source);
  } on FormatException {
    return null;
  }
  if (root is! Map<String, dynamic>) return null;
  final tag = root['tag_name'];
  final page = root['html_url'];
  final assets = root['assets'];
  if (tag is! String || assets is! List<dynamic>) return null;
  final name = root['name'];
  final titled = name is String
      ? RegExp(r'(\d+\.\d+\.\d+) \(build (\d+)\)').firstMatch(name)
      : null;
  final legacy = RegExp(r'^v?((\d+)\.(\d+)\.(\d+))$').firstMatch(tag);
  final String version;
  final int build;
  if (titled != null) {
    version = titled.group(1)!;
    build = int.parse(titled.group(2)!);
  } else if (legacy != null &&
      (int.parse(legacy.group(2)!) == 0 ||
          (int.parse(legacy.group(2)!) == 1 &&
              int.parse(legacy.group(3)!) <= 1))) {
    // Ancien format (1.0.N, 1.1.N) : le dernier chiffre est le build.
    version = legacy.group(1)!;
    build = int.parse(legacy.group(4)!);
  } else {
    return null;
  }
  String? apk;
  for (final a in assets) {
    if (a is! Map<String, dynamic>) continue;
    final name = a['name'];
    final url = a['browser_download_url'];
    if (name is String && name.endsWith('.apk') && url is String) {
      apk = url;
      break;
    }
  }
  if (apk == null) return null;
  return AppRelease(
    buildNumber: build,
    versionName: version,
    apkUrl: Uri.parse(apk),
    pageUrl: Uri.parse(page is String ? page : apk),
  );
}
