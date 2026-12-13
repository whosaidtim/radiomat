import 'dart:io';

/// Native Implementierung für Linux, Windows und Android zum Schreiben von Dateien.
Future<void> writeFileBytes(String path, List<int> bytes) async {
  final file = File(path);
  await file.writeAsBytes(bytes);
}

/// Startargumente des Prozesses (z. B. eine per Desktop-Handler
/// geöffnete .radiomat-Datei unter Linux).
List<String> executableArguments() => Platform.executableArguments;

/// Liest eine Textdatei (z. B. eine per Intent geöffnete .radiomat-Datei).
Future<String?> readTextFile(String path) async {
  try {
    return await File(path).readAsString();
  } catch (_) {
    return null;
  }
}
