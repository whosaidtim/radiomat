import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../services/image_loader_io.dart';

/// Öffnet die Logo-Suche für einen Sender und gibt die gewählten Bild-Bytes
/// zurück. Die Auswahl wird anschließend als Base64 im Sender gespeichert.
Future<Uint8List?> showLogoSearchDialog(
  BuildContext context, {
  required String stationName,
  String faviconUrl = '',
  String homepageUrl = '',
  String streamUrl = '',
  required Color accentColor,
}) {
  return showDialog<Uint8List>(
    context: context,
    builder: (_) => _LogoSearchDialog(
      stationName: stationName,
      faviconUrl: faviconUrl,
      homepageUrl: homepageUrl,
      streamUrl: streamUrl,
      accentColor: accentColor,
    ),
  );
}

class _LogoSearchDialog extends StatefulWidget {
  final String stationName;
  final String faviconUrl;
  final String homepageUrl;
  final String streamUrl;
  final Color accentColor;

  const _LogoSearchDialog({
    required this.stationName,
    required this.faviconUrl,
    required this.homepageUrl,
    required this.streamUrl,
    required this.accentColor,
  });

  @override
  State<_LogoSearchDialog> createState() => _LogoSearchDialogState();
}

class _LogoSearchDialogState extends State<_LogoSearchDialog> {
  final List<LogoSearchResult> _results = [];
  late final TextEditingController _queryController;
  bool _loading = true;
  String? _error;
  int _searchGeneration = 0;

  @override
  void initState() {
    super.initState();
    _queryController = TextEditingController(text: widget.stationName);
    _search();
  }

  @override
  void dispose() {
    _queryController.dispose();
    super.dispose();
  }

  Future<void> _search() async {
    final generation = ++_searchGeneration;
    final query = _queryController.text.trim();

    setState(() {
      _loading = true;
      _error = null;
      _results.clear();
    });

    try {
      await searchStationLogos(
        stationName: widget.stationName,
        searchQuery: query,
        faviconUrl: widget.faviconUrl,
        homepageUrl: widget.homepageUrl,
        streamUrl: widget.streamUrl,
        onResult: (result) {
          if (!mounted || generation != _searchGeneration) return;
          setState(() {
            _results.add(result);
            _results.sort((a, b) => b.dimension.compareTo(a.dimension));
          });
        },
      );
    } catch (e) {
      if (mounted && generation == _searchGeneration) {
        setState(() => _error = 'Suche fehlgeschlagen: $e');
      }
    } finally {
      if (mounted && generation == _searchGeneration) {
        setState(() => _loading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: const Color(0xFF1E1E1E),
      title: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Logo suchen',
            style: TextStyle(color: Colors.white, fontSize: 18),
          ),
          const SizedBox(height: 4),
          Text(
            widget.stationName.trim().isEmpty
                ? 'Senderlogo auswählen'
                : widget.stationName,
            style: TextStyle(color: Colors.grey.shade400, fontSize: 13),
          ),
        ],
      ),
      content: SizedBox(
        width: 720,
        height: 480,
        child: Column(
          children: [
            TextField(
              controller: _queryController,
              onSubmitted: (_) => _search(),
              textInputAction: TextInputAction.search,
              style: const TextStyle(color: Colors.white, fontSize: 14),
              decoration: InputDecoration(
                hintText: 'Suchbegriff für Logos',
                hintStyle:
                    TextStyle(color: Colors.grey.shade500, fontSize: 13),
                prefixIcon: Icon(
                  Icons.search_rounded,
                  color: widget.accentColor,
                  size: 20,
                ),
                suffixIcon: IconButton(
                  tooltip: 'Suchen',
                  onPressed: _search,
                  icon: Icon(
                    Icons.arrow_forward_rounded,
                    color: widget.accentColor,
                    size: 20,
                  ),
                ),
                filled: true,
                fillColor: const Color(0xFF2A2A2A),
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(vertical: 10),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(6),
                  borderSide: BorderSide(
                    color: widget.accentColor.withAlpha(100),
                  ),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(6),
                  borderSide: BorderSide(color: widget.accentColor),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Quellen: Sender-Website, radio-browser.info und Wikimedia Commons',
              style: TextStyle(color: Colors.grey.shade500, fontSize: 11),
            ),
            if (_loading)
              LinearProgressIndicator(
                color: widget.accentColor,
                backgroundColor: Colors.white12,
              ),
            const SizedBox(height: 8),
            Expanded(child: _buildContent()),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Abbrechen'),
        ),
        if (!_loading && _results.isEmpty)
          TextButton(
            onPressed: _search,
            child: Text(
              'Erneut suchen',
              style: TextStyle(color: widget.accentColor),
            ),
          ),
      ],
    );
  }

  Widget _buildContent() {
    if (_results.isEmpty) {
      if (_loading) {
        return Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircularProgressIndicator(color: widget.accentColor),
              const SizedBox(height: 16),
              Text(
                'Durchsuche Online-Quellen…',
                style: TextStyle(color: Colors.grey.shade400, fontSize: 13),
              ),
            ],
          ),
        );
      }
      return Center(
        child: Text(
          _error ?? 'Keine Logos gefunden.',
          textAlign: TextAlign.center,
          style: TextStyle(color: Colors.grey.shade400, fontSize: 13),
        ),
      );
    }

    return GridView.builder(
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 170,
        mainAxisExtent: 180,
        crossAxisSpacing: 10,
        mainAxisSpacing: 10,
      ),
      itemCount: _results.length,
      itemBuilder: (context, index) {
        final result = _results[index];
        return _LogoResultTile(
          result: result,
          accentColor: widget.accentColor,
          onTap: () => Navigator.pop(context, result.bytes),
        );
      },
    );
  }
}

class _LogoResultTile extends StatelessWidget {
  final LogoSearchResult result;
  final Color accentColor;
  final VoidCallback onTap;

  const _LogoResultTile({
    required this.result,
    required this.accentColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.all(6),
        decoration: BoxDecoration(
          color: const Color(0xFF2A2A2A),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: Colors.white12),
        ),
        child: Column(
          children: [
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(5),
                child: Container(
                  width: double.infinity,
                  color: const Color(0xFF151515),
                  child: Image.memory(
                    result.bytes,
                    fit: BoxFit.contain,
                    gaplessPlayback: true,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              result.source,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: accentColor, fontSize: 10),
            ),
            Text(
              '${result.width} × ${result.height} px',
              style: TextStyle(color: Colors.grey.shade500, fontSize: 9),
            ),
          ],
        ),
      ),
    );
  }
}
