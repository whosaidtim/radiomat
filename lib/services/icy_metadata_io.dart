import 'dart:async';
import 'dart:convert';
import 'dart:io';

/// Liest ICY-Stream-Metadaten (`StreamTitle`) direkt aus dem laufenden
/// Webradio-Stream auf nativen Plattformen (Linux, Windows, Android).
Stream<String> watchIcyStreamTitle(String streamUrl) {
  late final StreamController<String> controller;
  HttpClient? client;
  StreamSubscription<List<int>>? subscription;
  bool cancelled = false;

  controller = StreamController<String>(
    onCancel: () {
      cancelled = true;
      subscription?.cancel();
      client?.close(force: true);
    },
  );

  Future<void> start() async {
    try {
      final uri = Uri.tryParse(streamUrl);
      if (uri == null || !uri.hasScheme) {
        await controller.close();
        return;
      }

      client = HttpClient()
        ..connectionTimeout = const Duration(seconds: 8)
        ..badCertificateCallback = (_, _, _) => true;

      final request = await client!.getUrl(uri);
      request.headers.set('Icy-MetaData', '1');
      request.headers.set('User-Agent', 'Radiomat/1.1.0 (Flutter)');
      request.followRedirects = true;

      final response = await request.close();
      if (cancelled) return;

      final metaintHeader = response.headers.value('icy-metaint');
      final metaint = int.tryParse(metaintHeader ?? '');
      if (metaint == null || metaint <= 0) {
        await controller.close();
        return;
      }

      int audioBytesRemaining = metaint;
      int? metadataLengthRemaining;
      final metaBuffer = <int>[];
      String lastTitle = '';

      subscription = response.listen(
        (chunk) {
          if (cancelled) return;
          int offset = 0;
          while (offset < chunk.length) {
            if (metadataLengthRemaining == null) {
              if (audioBytesRemaining > 0) {
                final take = audioBytesRemaining < (chunk.length - offset)
                    ? audioBytesRemaining
                    : (chunk.length - offset);
                audioBytesRemaining -= take;
                offset += take;
              } else {
                // Nächstes Byte gibt die Länge des Metadaten-Blocks * 16 an.
                final lengthByte = chunk[offset];
                offset++;
                final byteLen = lengthByte * 16;
                if (byteLen == 0) {
                  audioBytesRemaining = metaint;
                } else {
                  metadataLengthRemaining = byteLen;
                  metaBuffer.clear();
                }
              }
            } else {
              final remaining = metadataLengthRemaining!;
              final take = remaining < (chunk.length - offset)
                  ? remaining
                  : (chunk.length - offset);
              metaBuffer.addAll(chunk.sublist(offset, offset + take));
              offset += take;
              metadataLengthRemaining = remaining - take;

              if (metadataLengthRemaining == 0) {
                metadataLengthRemaining = null;
                audioBytesRemaining = metaint;
                final parsed = _extractStreamTitle(metaBuffer);
                if (parsed != null &&
                    parsed.isNotEmpty &&
                    parsed != lastTitle) {
                  lastTitle = parsed;
                  if (!controller.isClosed) {
                    controller.add(parsed);
                  }
                }
              }
            }
          }
        },
        onError: (_) {
          if (!controller.isClosed) controller.close();
        },
        onDone: () {
          if (!controller.isClosed) controller.close();
        },
        cancelOnError: true,
      );
    } catch (_) {
      if (!controller.isClosed) {
        await controller.close();
      }
    }
  }

  start();
  return controller.stream;
}

String? _extractStreamTitle(List<int> bytes) {
  if (bytes.isEmpty) return null;
  // Entferne trailing Null-Bytes
  int end = bytes.length;
  while (end > 0 && bytes[end - 1] == 0) {
    end--;
  }
  if (end == 0) return null;

  final slice = bytes.sublist(0, end);
  String raw;
  try {
    raw = utf8.decode(slice);
  } catch (_) {
    raw = latin1.decode(slice);
  }

  final match = RegExp(r"StreamTitle='(.*?)';").firstMatch(raw);
  final title = match?.group(1)?.trim();
  if (title == null || title.isEmpty) return null;
  return title;
}
