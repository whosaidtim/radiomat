/// Web-Stub für das Schreiben von Dateien (im Web übernimmt FilePicker.saveFile).
Future<void> writeFileBytes(String path, List<int> bytes) async {
  // Auf Web wird keine lokale Datei über dart:io geschrieben.
}
