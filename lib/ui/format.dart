/// Stat tronquée à une décimale, avec une virgule (comme le calculateur de
/// référence).
String formatStat(double value) {
  final truncated = (value * 10).floor() / 10;
  return truncated.toStringAsFixed(1).replaceAll('.', ',');
}

/// Pourcentage à deux décimales avec une virgule ; « 100 % » s'il arrondit à
/// 100.
String formatPercent(double value) {
  final text = value.toStringAsFixed(2);
  if (text == '100.00') return '100 %';
  return '${text.replaceAll('.', ',')} %';
}

/// Entier avec une espace insécable entre les milliers.
String formatGrouped(int value) {
  final digits = value.abs().toString();
  final buffer = StringBuffer(value < 0 ? '-' : '');
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) buffer.write(' ');
    buffer.write(digits[i]);
  }
  return buffer.toString();
}

/// Niveau sans décimale s'il est entier, sinon avec une virgule.
String formatLevel(double value) {
  if (value == value.roundToDouble()) return value.toInt().toString();
  return value.toStringAsFixed(1).replaceAll('.', ',');
}

/// Dégâts d'attaque : sans décimale s'ils sont entiers, sinon une décimale
/// arrondie avec une virgule (« 78 », « 93,6 »).
String formatDamage(double value) {
  final rounded = (value * 10).round() / 10;
  if (rounded == rounded.roundToDouble()) return rounded.toInt().toString();
  return rounded.toStringAsFixed(1).replaceAll('.', ',');
}

/// Note sur 100 : sans décimale si elle est entière, sinon une décimale
/// arrondie avec une virgule (« 91 », « 94,6 »).
String formatScore(double value) => formatDamage(value);

/// Rapport (dégâts par énergie, par tour…) : deux décimales au plus, sans
/// zéros inutiles, avec une virgule (« 1,63 », « 4,5 », « 2 »).
String formatRatio(double value) {
  var text = value.toStringAsFixed(2);
  if (text.contains('.')) {
    text = text.replaceFirst(RegExp(r'0+$'), '');
    if (text.endsWith('.')) text = text.substring(0, text.length - 1);
  }
  return text.replaceAll('.', ',');
}
