import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

/// Persistiert aufgelöste Senderlogos als Base64, damit sie ohne erneuten
/// Netzwerkzugriff verfügbar sind und in `.radiomat`-Backups exportiert
/// werden können.
class LogoCacheService extends ChangeNotifier {
  static const String _fileName = 'station_logos.json';

  final Map<String, String> _logos = {};
  bool _loaded = false;
  Future<void>? _loading;
  Timer? _persistTimer;

  @override
  void dispose() {
    _persistTimer?.cancel();
    super.dispose();
  }

  Map<String, String> get logos => Map.unmodifiable(_logos);

  String? logoFor(String stationUuid) {
    if (stationUuid.isEmpty) return null;
    return _logos[stationUuid];
  }

  /// Schreibt ein Logo einmalig in eine Datei und liefert eine kompakte
  /// `file://`-URI zurück. Systemweite Player (MPRIS, Android MediaSession)
  /// können so das Logo anzeigen, ohne megabytegroße `data:`-URIs über den
  /// Bus zu schicken.
  Future<Uri?> fileUriFor(String stationUuid, {String? base64Override}) async {
    final encoded = base64Override != null && base64Override.isNotEmpty
        ? base64Override
        : logoFor(stationUuid);
    if (encoded == null || encoded.isEmpty) return null;
    try {
      final file = await _squareArtFile(stationUuid);
      if (_written[stationUuid] == encoded && await file.exists()) {
        return _uriForFile(file);
      }
      final bytes = await _squareLogoBytes(encoded);
      await file.writeAsBytes(bytes, flush: true);
      _written[stationUuid] = encoded;
      return _uriForFile(file);
    } catch (e) {
      debugPrint('Logo-Datei-Fehler: $e');
      return null;
    }
  }

  /// Bereits geschriebene Logo-Dateien (Base64 → nur einmal pro Änderung).
  final Map<String, String> _written = {};

  /// Android Auto kann keine `file://`-URIs aus dem App-Speicher lesen.
  /// Dort liefern wir eine `content://`-URI über einen eigenen Provider.
  Uri _uriForFile(File file) {
    if (defaultTargetPlatform == TargetPlatform.android) {
      final name = file.path.split(Platform.pathSeparator).last;
      return Uri.parse('content://de.whosaidtim.radiomat.logoprovider/$name');
    }
    return Uri.file(file.path);
  }

  /// Zentriert zugeschnittenes, quadratisches Logo mit runden Ecken.
  Future<Uint8List> _squareLogoBytes(String encoded) async {
    final completer = Completer<ui.Image>();
    ui.decodeImageFromList(base64Decode(encoded), completer.complete);
    final image = await completer.future;
    final side = image.width < image.height ? image.width : image.height;
    final src = ui.Rect.fromCenter(
      center: ui.Offset(image.width / 2, image.height / 2),
      width: side.toDouble(),
      height: side.toDouble(),
    );
    final dst = ui.Rect.fromLTWH(0, 0, side.toDouble(), side.toDouble());
    final recorder = ui.PictureRecorder();
    final canvas = ui.Canvas(recorder);
    canvas.clipRRect(
      ui.RRect.fromRectAndRadius(dst, ui.Radius.circular(side * 0.09)),
    );
    canvas.drawImageRect(image, src, dst, ui.Paint());
    final picture = recorder.endRecording();
    final squared = await picture.toImage(side, side);
    final data = await squared.toByteData(format: ui.ImageByteFormat.png);
    if (data == null) {
      throw const FormatException('Logo konnte nicht kodiert werden');
    }
    return data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
  }

  Future<File> _squareArtFile(String stationUuid) async {
    final base = await getApplicationSupportDirectory();
    final dir = Directory('${base.path}${Platform.pathSeparator}logo_cache');
    if (!await dir.exists()) await dir.create(recursive: true);
    final safe = stationUuid.replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '_');
    return File('${dir.path}${Platform.pathSeparator}art_sq_$safe.png');
  }

  /// Kopiert eine mitgelieferte Flagge in den Cache und liefert eine
  /// `content://`-URI dafür. Kein Rendering zur Laufzeit – das hatte den
  /// App-Start blockiert.
  Future<Uri?> flagUri(String isoCode) async {
    if (isoCode.trim().length != 2) return null;
    try {
      final file = await _artFile('flag3_${isoCode.toLowerCase()}');
      if (!await file.exists()) {
        final data = await rootBundle.load(
          'assets/flags/${isoCode.toLowerCase()}.png',
        );
        await file.writeAsBytes(
          data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
          flush: true,
        );
      }
      return _uriForFile(file);
    } catch (e) {
      debugPrint('Länderflagge nicht verfügbar: $e');
      return null;
    }
  }

  /// Letztes Fallback, damit niemals ein Sender ohne Icon bleibt.
  Future<Uri?> fallbackArtUri() async {
    try {
      final file = await _artFile('fallback');
      if (!await file.exists()) {
        final data = await rootBundle.load('assets/app-icon.png');
        await file.writeAsBytes(
          data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
          flush: true,
        );
      }
      return _uriForFile(file);
    } catch (e) {
      debugPrint('Fallback-Icon-Fehler: $e');
      // Letzte Eskalationsstufe: ein 1x1-PNG als data:-URI. Klein genug,
      // um weder D-Bus noch den Cache zu belasten.
      return Uri.dataFromBytes(
        base64Decode(
          'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8AAAwAB/wFf4nUAAAAASUVORK5CYII=',
        ),
        mimeType: 'image/png',
      );
    }
  }

  Future<File> _artFile(String stationUuid) async {
    final base = await getApplicationSupportDirectory();
    final dir = Directory('${base.path}${Platform.pathSeparator}logo_cache');
    if (!await dir.exists()) await dir.create(recursive: true);
    final safe = stationUuid.replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '_');
    return File('${dir.path}${Platform.pathSeparator}art_$safe.png');
  }

  Future<void> ensureLoaded() {
    if (_loaded) return Future.value();
    return _loading ??= _load();
  }

  Future<void> saveLogo(String stationUuid, Uint8List bytes) async {
    if (stationUuid.isEmpty || bytes.isEmpty) return;
    await ensureLoaded();
    final encoded = base64Encode(bytes);
    if (_logos[stationUuid] == encoded) return;
    _logos[stationUuid] = encoded;
    notifyListeners();
    _schedulePersist();
  }

  Future<void> importLogos(Map<String, String> imported) async {
    if (imported.isEmpty) return;
    await ensureLoaded();
    _logos.addAll(imported);
    notifyListeners();
    await _persist();
  }

  void _schedulePersist() {
    _persistTimer?.cancel();
    _persistTimer = Timer(const Duration(milliseconds: 400), _persist);
  }

  Future<void> _load() async {
    try {
      final file = await _cacheFile();
      if (file != null && await file.exists()) {
        final raw = await file.readAsString();
        if (raw.isNotEmpty) {
          final decoded = json.decode(raw);
          if (decoded is Map<String, dynamic>) {
            for (final entry in decoded.entries) {
              final value = entry.value;
              if (value is String && value.isNotEmpty) {
                _logos[entry.key] = value;
              }
            }
          }
        }
      }
    } catch (e) {
      debugPrint('Logo-Base64-Ladefehler: $e');
    } finally {
      _loaded = true;
      notifyListeners();
    }
  }

  Future<void> _persist() async {
    try {
      final file = await _cacheFile();
      if (file == null) return;
      final temp = File('${file.path}.tmp');
      await temp.writeAsString(json.encode(_logos), flush: true);
      await temp.rename(file.path);
    } catch (e) {
      debugPrint('Logo-Base64-Speicherfehler: $e');
    }
  }

  Future<File?> _cacheFile() async {
    try {
      final base = await getApplicationSupportDirectory();
      final dir = Directory('${base.path}${Platform.pathSeparator}logo_cache');
      if (!await dir.exists()) await dir.create(recursive: true);
      return File('${dir.path}${Platform.pathSeparator}$_fileName');
    } catch (e) {
      debugPrint('Logo-Base64-Verzeichnisfehler: $e');
      return null;
    }
  }
}
