import 'dart:io';

/// Native Implementierung für Linux, Windows und Android zum Schreiben von Dateien.
Future<void> writeFileBytes(String path, List<int> bytes) async {
  final file = File(path);
  await file.writeAsBytes(bytes);
}
