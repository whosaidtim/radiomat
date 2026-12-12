import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../../models/radio_station.dart';
import '../../models/radio_text_case.dart';
import 'mib2_logo_search_dialog.dart';
import 'mib2_station_logo.dart';

/// Dialog zum Anlegen oder Bearbeiten eines eigenen Radiosenders
/// inklusive Hybrid-Logo (Web-URL oder lokale Bilddatei als 500x500 PNG Base64).
Future<RadioStation?> showCustomStationDialog(
  BuildContext context, {
  required Color accentColor,
  RadioStation? existing,
}) {
  return showDialog<RadioStation>(
    context: context,
    builder: (ctx) =>
        _CustomStationDialog(accentColor: accentColor, existing: existing),
  );
}

class _CustomStationDialog extends StatefulWidget {
  final Color accentColor;
  final RadioStation? existing;

  const _CustomStationDialog({required this.accentColor, this.existing});

  @override
  State<_CustomStationDialog> createState() => _CustomStationDialogState();
}

class _CustomStationDialogState extends State<_CustomStationDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _urlController;
  late final TextEditingController _logoUrlController;
  late String _customLogoBase64;
  late RadioTextCase? _textCase;
  bool _processingImage = false;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.existing?.name ?? '');
    _urlController = TextEditingController(
      text: widget.existing?.urlResolved ?? '',
    );
    _logoUrlController = TextEditingController(
      text: widget.existing?.favicon ?? '',
    );
    _customLogoBase64 = widget.existing?.customLogoBase64 ?? '';
    _textCase = widget.existing?.radioTextCase;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _urlController.dispose();
    _logoUrlController.dispose();
    super.dispose();
  }

  Future<void> _pickLocalLogo() async {
    setState(() => _processingImage = true);
    try {
      final result = await FilePicker.platform.pickFiles(
        dialogTitle: 'Senderlogo auswählen',
        type: FileType.image,
        withData: true,
      );
      if (result != null && result.files.isNotEmpty) {
        final bytes = result.files.first.bytes;
        if (bytes != null) {
          final encoded = await _resizeImageToSquarePngBase64(bytes);
          if (encoded != null && mounted) {
            setState(() {
              _customLogoBase64 = encoded;
              _logoUrlController.clear();
            });
          }
        }
      }
    } catch (e) {
      debugPrint('Logo-Auswahl-Fehler: $e');
    } finally {
      if (mounted) {
        setState(() => _processingImage = false);
      }
    }
  }

  Future<String?> _resizeImageToSquarePngBase64(Uint8List rawBytes) async {
    try {
      final codec = await ui.instantiateImageCodec(rawBytes);
      final frame = await codec.getNextFrame();
      final srcImage = frame.image;

      const maxDim = 500;
      final srcW = srcImage.width.toDouble();
      final srcH = srcImage.height.toDouble();
      final scale = math.min(maxDim / srcW, maxDim / srcH).clamp(0.0, 1.0);
      final targetW = math.max(1, (srcW * scale).round());
      final targetH = math.max(1, (srcH * scale).round());

      final recorder = ui.PictureRecorder();
      final canvas = ui.Canvas(recorder);
      final paint = ui.Paint()..filterQuality = ui.FilterQuality.high;
      canvas.drawImageRect(
        srcImage,
        ui.Rect.fromLTWH(0, 0, srcW, srcH),
        ui.Rect.fromLTWH(0, 0, targetW.toDouble(), targetH.toDouble()),
        paint,
      );
      final picture = recorder.endRecording();
      final resized = await picture.toImage(targetW, targetH);
      final byteData = await resized.toByteData(format: ui.ImageByteFormat.png);
      srcImage.dispose();
      resized.dispose();

      if (byteData == null) return null;
      return base64Encode(byteData.buffer.asUint8List());
    } catch (e) {
      debugPrint('Bildskalierungs-Fehler: $e');
      return null;
    }
  }

  Future<void> _searchOnlineLogo() async {
    final typedName = _nameController.text.trim();
    final stationName = typedName.isNotEmpty
        ? typedName
        : (widget.existing?.name ?? 'Sender');
    final typedLogoUrl = _logoUrlController.text.trim();
    final faviconUrl = typedLogoUrl.isNotEmpty
        ? typedLogoUrl
        : (widget.existing?.favicon ?? '');
    final bytes = await showLogoSearchDialog(
      context,
      stationName: stationName,
      faviconUrl: faviconUrl,
      homepageUrl: widget.existing?.homepage ?? '',
      streamUrl: _urlController.text.trim(),
      accentColor: widget.accentColor,
    );
    if (bytes != null && mounted) {
      setState(() {
        _customLogoBase64 = base64Encode(bytes);
        _logoUrlController.clear();
      });
    }
  }

  void _submit() {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final base = widget.existing;
    final typedLogoUrl = _logoUrlController.text.trim();
    // Beim Bearbeiten dürfen vorhandene Metadaten (Homepage, Tags, Land,
    // Codec usw.) nicht verloren gehen, sonst fehlen sie beim nächsten
    // Öffnen des Dialogs und die Logo-Suche kann die Website nicht nutzen.
    final station = RadioStation(
      stationUuid:
          base?.stationUuid ??
          'custom_${DateTime.now().microsecondsSinceEpoch}',
      name: _nameController.text.trim(),
      urlResolved: _urlController.text.trim(),
      favicon: _customLogoBase64.isEmpty
          ? (typedLogoUrl.isNotEmpty ? typedLogoUrl : (base?.favicon ?? ''))
          : '',
      homepage: base?.homepage ?? '',
      country: base?.country ?? 'Eigener Sender',
      state: base?.state ?? '',
      tags: base?.tags ?? '',
      votes: base?.votes ?? 0,
      codec: base?.codec ?? '',
      bitrate: base?.bitrate ?? 0,
      borderRadius: base?.borderRadius ?? 0,
      customLogoBase64: _customLogoBase64,
      isCustom: true,
      radioTextCase: _textCase,
    );
    Navigator.pop(context, station);
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.existing != null;
    return AlertDialog(
      backgroundColor: const Color(0xFF222222),
      title: Text(
        isEdit ? 'Eigenen Sender bearbeiten' : 'Eigenen Sender hinzufügen',
        style: const TextStyle(color: Colors.white, fontSize: 17),
      ),
      content: SizedBox(
        width: 420,
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextFormField(
                  controller: _nameController,
                  style: const TextStyle(color: Colors.white),
                  decoration: InputDecoration(
                    labelText: 'Sendername *',
                    labelStyle: TextStyle(color: Colors.grey.shade400),
                    enabledBorder: UnderlineInputBorder(
                      borderSide: BorderSide(color: Colors.grey.shade700),
                    ),
                    focusedBorder: UnderlineInputBorder(
                      borderSide: BorderSide(color: widget.accentColor),
                    ),
                  ),
                  validator: (v) =>
                      (v == null || v.trim().isEmpty) ? 'Pflichtfeld' : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _urlController,
                  style: const TextStyle(color: Colors.white),
                  decoration: InputDecoration(
                    labelText: 'Stream-URL (MP3 / AAC / HLS) *',
                    hintText: 'https://...',
                    hintStyle: TextStyle(color: Colors.grey.shade600),
                    labelStyle: TextStyle(color: Colors.grey.shade400),
                    enabledBorder: UnderlineInputBorder(
                      borderSide: BorderSide(color: Colors.grey.shade700),
                    ),
                    focusedBorder: UnderlineInputBorder(
                      borderSide: BorderSide(color: widget.accentColor),
                    ),
                  ),
                  validator: (v) {
                    final trimmed = v?.trim() ?? '';
                    if (trimmed.isEmpty) return 'Pflichtfeld';
                    final uri = Uri.tryParse(trimmed);
                    if (uri == null || !uri.hasScheme) {
                      return 'Gültige URL mit http:// oder https:// eingeben';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 18),
                Text(
                  'Logo / Icon (optional)',
                  style: TextStyle(
                    color: Colors.grey.shade300,
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(6),
                      child: Mib2StationLogo(
                        cacheKey: widget.existing?.stationUuid ?? '',
                        faviconUrl: _logoUrlController.text.trim(),
                        customLogoBase64: _customLogoBase64,
                        size: 52,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          OutlinedButton.icon(
                            onPressed: _processingImage ? null : _pickLocalLogo,
                            icon: _processingImage
                                ? const SizedBox(
                                    width: 16,
                                    height: 16,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Icon(Icons.image_rounded, size: 18),
                            label: const Text('Lokales Bild wählen'),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: widget.accentColor,
                              side: BorderSide(color: widget.accentColor),
                            ),
                          ),
                          const SizedBox(height: 6),
                          OutlinedButton.icon(
                            onPressed: _searchOnlineLogo,
                            icon: const Icon(
                              Icons.travel_explore_rounded,
                              size: 18,
                            ),
                            label: const Text('Online suchen'),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: widget.accentColor,
                              side: BorderSide(
                                color: widget.accentColor.withAlpha(150),
                              ),
                            ),
                          ),
                          if (_customLogoBase64.isNotEmpty)
                            TextButton(
                              onPressed: () =>
                                  setState(() => _customLogoBase64 = ''),
                              child: const Text(
                                'Bild entfernen',
                                style: TextStyle(
                                  color: Colors.redAccent,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                TextFormField(
                  controller: _logoUrlController,
                  enabled: _customLogoBase64.isEmpty,
                  onChanged: (_) => setState(() {}),
                  style: const TextStyle(color: Colors.white, fontSize: 13),
                  decoration: InputDecoration(
                    labelText: 'oder Web-URL zum Logo',
                    hintText: 'https://.../logo.png',
                    hintStyle: TextStyle(color: Colors.grey.shade600),
                    labelStyle: TextStyle(color: Colors.grey.shade400),
                    enabledBorder: UnderlineInputBorder(
                      borderSide: BorderSide(color: Colors.grey.shade700),
                    ),
                    focusedBorder: UnderlineInputBorder(
                      borderSide: BorderSide(color: widget.accentColor),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                DropdownButtonFormField<RadioTextCase?>(
                  value: _textCase,
                  isExpanded: true,
                  icon: const Icon(Icons.arrow_drop_down_rounded),
                  decoration: InputDecoration(
                    labelText: 'Radiotext-Schreibweise',
                    hintText: radioTextCaseLabel(null),
                    hintStyle: TextStyle(color: Colors.grey.shade600),
                    labelStyle: TextStyle(color: Colors.grey.shade400),
                    enabledBorder: UnderlineInputBorder(
                      borderSide: BorderSide(color: Colors.grey.shade700),
                    ),
                    focusedBorder: UnderlineInputBorder(
                      borderSide: BorderSide(color: widget.accentColor),
                    ),
                  ),
                  items: [
                    DropdownMenuItem<RadioTextCase?>(
                      value: null,
                      child: Text(
                        radioTextCaseLabel(null),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    for (final mode in RadioTextCase.values)
                      DropdownMenuItem<RadioTextCase?>(
                        value: mode,
                        child: Text(
                          mode.label,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                  ],
                  onChanged: (value) => setState(() => _textCase = value),
                ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Abbrechen'),
        ),
        TextButton(
          onPressed: _submit,
          child: Text(
            'Speichern',
            style: TextStyle(
              color: widget.accentColor,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      ],
    );
  }
}
