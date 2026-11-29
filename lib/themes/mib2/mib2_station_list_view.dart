import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../models/radio_station.dart';
import '../../services/ambient_provider.dart';
import '../../services/radio_browser_api.dart';
import '../../services/favorites_service.dart';
import '../mib2/mib2_station_logo.dart';

/// Kategorie-Modus für die Senderliste.
enum StationListMode {
  genre,
  country,
}

/// Senderliste im MIB2-Stil mit Baumstruktur-Navigation.
class Mib2StationListView extends StatefulWidget {
  final VoidCallback? onBack;
  final VoidCallback? onOpenSettings;

  const Mib2StationListView({
    super.key,
    this.onBack,
    this.onOpenSettings,
  });

  @override
  State<Mib2StationListView> createState() => _Mib2StationListViewState();
}

class _Mib2StationListViewState extends State<Mib2StationListView> {
  StationListMode _mode = StationListMode.genre;
  final List<String> _breadcrumb = [];
  List<RadioStation> _stations = [];
  List<_TreeNode> _treeNodes = [];
  bool _isLoading = false;
  String _searchQuery = '';

  // Genre-Kategorien
  static const Map<String, String> _genres = {
    'Pop': 'pop',
    'Schlager': 'schlager',
    'Electronic/Dance': 'electronic',
    '80er': '80s',
    'Rock': 'rock',
    'News': 'news',
    'Klassik': 'classical',
    'Jazz': 'jazz',
    'Hip-Hop': 'hip hop',
    'Chillout': 'chillout',
  };

  // Länder
  static const Map<String, String> _countries = {
    'Deutschland': 'Germany',
    'Österreich': 'Austria',
    'Schweiz': 'Switzerland',
    'USA': 'The United States of America',
    'Großbritannien': 'The United Kingdom of Great Britain and Northern Ireland',
  };

  // Deutsche Bundesländer
  static const List<String> _germanStates = [
    'Baden-Württemberg',
    'Bayern',
    'Berlin',
    'Brandenburg',
    'Bremen',
    'Hamburg',
    'Hessen',
    'Mecklenburg-Vorpommern',
    'Niedersachsen',
    'Nordrhein-Westfalen',
    'Rheinland-Pfalz',
    'Saarland',
    'Sachsen',
    'Sachsen-Anhalt',
    'Schleswig-Holstein',
    'Thüringen',
  ];

  @override
  void initState() {
    super.initState();
    _buildRootTree();
  }

  void _buildRootTree() {
    _breadcrumb.clear();
    _stations.clear();
    if (_mode == StationListMode.genre) {
      _treeNodes = _genres.keys
          .map((name) => _TreeNode(
                name: name,
                isFolder: true,
                onExpand: () => _loadByGenre(name, _genres[name]!),
              ))
          .toList();
    } else {
      _treeNodes = _countries.keys
          .map((name) => _TreeNode(
                name: name,
                isFolder: true,
                onExpand: () => _loadByCountry(name, _countries[name]!),
              ))
          .toList();
    }
    setState(() {});
  }

  Future<void> _loadByGenre(String displayName, String tag) async {
    setState(() {
      _isLoading = true;
      _breadcrumb.add(displayName);
    });
    final stations = await RadioBrowserApi.getByTag(tag);
    setState(() {
      _stations = stations;
      _treeNodes = [];
      _isLoading = false;
    });
  }

  Future<void> _loadByCountry(String displayName, String apiName) async {
    setState(() {
      _isLoading = true;
      _breadcrumb.add(displayName);
    });

    // Für Deutschland: Bundesländer als Unterordner anzeigen
    if (apiName == 'Germany' && _breadcrumb.length == 1) {
      setState(() {
        _treeNodes = _germanStates
            .map((state) => _TreeNode(
                  name: state,
                  isFolder: true,
                  onExpand: () => _loadByState(state),
                ))
            .toList();
        _isLoading = false;
      });
    } else {
      final stations = await RadioBrowserApi.getByCountry(apiName);
      setState(() {
        _stations = stations;
        _treeNodes = [];
        _isLoading = false;
      });
    }
  }

  Future<void> _loadByState(String state) async {
    setState(() {
      _isLoading = true;
      _breadcrumb.add(state);
    });
    final stations = await RadioBrowserApi.getByState(state);
    setState(() {
      _stations = stations;
      _treeNodes = [];
      _isLoading = false;
    });
  }

  void _goBack() {
    if (_breadcrumb.isNotEmpty) {
      _breadcrumb.removeLast();
      if (_breadcrumb.isEmpty) {
        _buildRootTree();
      } else {
        // Zur vorherigen Ebene zurück – einfach Root neu aufbauen
        // und dann den Pfad erneut navigieren
        _buildRootTree();
      }
    } else {
      widget.onBack?.call();
    }
  }

  List<RadioStation> get _filteredStations {
    if (_searchQuery.isEmpty) return _stations;
    final q = _searchQuery.toLowerCase();
    return _stations.where((s) => s.name.toLowerCase().contains(q)).toList();
  }

  @override
  Widget build(BuildContext context) {
    final ambient = context.watch<AmbientProvider>();

    return Column(
      children: [
        // Kopfzeile
        Container(
          padding: const EdgeInsets.fromLTRB(16, 12, 8, 8),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  'Senderliste ${_mode == StationListMode.genre ? "Genre" : "Land"}',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              // Modus-Umschalter
              IconButton(
                icon: Icon(
                  _mode == StationListMode.genre
                      ? Icons.public
                      : Icons.music_note,
                  color: ambient.colors.primary,
                ),
                tooltip: _mode == StationListMode.genre
                    ? 'Nach Land'
                    : 'Nach Genre',
                onPressed: () {
                  setState(() {
                    _mode = _mode == StationListMode.genre
                        ? StationListMode.country
                        : StationListMode.genre;
                    _buildRootTree();
                  });
                },
              ),
              // Einstellungen
              IconButton(
                icon: Icon(Icons.settings,
                    color: ambient.colors.primary),
                onPressed: widget.onOpenSettings,
              ),
              // Zurück
              IconButton(
                icon: Icon(Icons.arrow_back,
                    color: ambient.colors.primary),
                onPressed: _goBack,
              ),
            ],
          ),
        ),

        // Trennlinie in Farbe 1
        Container(
          height: 2,
          color: ambient.colors.primary,
        ),

        // Breadcrumb-Zeile
        if (_breadcrumb.isNotEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            color: const Color(0xFF333333),
            child: Row(
              children: [
                Icon(Icons.radio, size: 16, color: ambient.colors.accent),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    _breadcrumb.join(' ▸ '),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 13,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),

        // Suchfeld (nur wenn Sender angezeigt werden)
        if (_stations.isNotEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: TextField(
              style: const TextStyle(color: Colors.white, fontSize: 14),
              decoration: InputDecoration(
                hintText: 'Sender suchen…',
                hintStyle: const TextStyle(color: Colors.grey),
                prefixIcon: const Icon(Icons.search, color: Colors.grey),
                filled: true,
                fillColor: const Color(0xFF2A2A2A),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(4),
                  borderSide: BorderSide.none,
                ),
                contentPadding: const EdgeInsets.symmetric(vertical: 8),
              ),
              onChanged: (q) => setState(() => _searchQuery = q),
            ),
          ),

        // Inhalt
        Expanded(
          child: _isLoading
              ? Center(
                  child: CircularProgressIndicator(
                    color: ambient.colors.primary,
                  ),
                )
              : _treeNodes.isNotEmpty
                  ? _buildFolderList(ambient)
                  : _buildStationList(ambient),
        ),
      ],
    );
  }

  Widget _buildFolderList(AmbientProvider ambient) {
    return ListView.separated(
      itemCount: _treeNodes.length,
      separatorBuilder: (_, _) => Divider(
        color: ambient.colors.primary.withAlpha(64),
        height: 1,
        indent: 16,
      ),
      itemBuilder: (context, index) {
        final node = _treeNodes[index];
        return ListTile(
          leading: Icon(
            Icons.folder,
            color: ambient.colors.primary,
          ),
          title: Text(
            node.name,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 15,
              fontWeight: FontWeight.w500,
            ),
          ),
          trailing: Icon(
            Icons.chevron_right,
            color: Colors.grey.shade600,
          ),
          onTap: node.onExpand,
        );
      },
    );
  }

  Widget _buildStationList(AmbientProvider ambient) {
    final list = _filteredStations;
    if (list.isEmpty) {
      return const Center(
        child: Text(
          'Keine Sender gefunden',
          style: TextStyle(color: Colors.grey, fontSize: 15),
        ),
      );
    }

    return ListView.separated(
      itemCount: list.length,
      separatorBuilder: (_, _) => Divider(
        color: ambient.colors.primary.withAlpha(64),
        height: 1,
        indent: 60,
      ),
      itemBuilder: (context, index) {
        final station = list[index];
        return _StationListTile(
          station: station,
          ambientColor: ambient.colors.primary,
          onTap: () => _showStationActions(context, station),
        );
      },
    );
  }

  void _showStationActions(BuildContext context, RadioStation station) {
    final favorites = context.read<FavoritesService>();

    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF222222),
      builder: (ctx) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  station.name,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              const Divider(color: Colors.grey, height: 1),
              // Favoritenplätze zur Auswahl
              ...List.generate(favorites.pages.length, (pageIdx) {
                return ExpansionTile(
                  title: Text(
                    'Seite ${pageIdx + 1}',
                    style: const TextStyle(color: Colors.white),
                  ),
                  iconColor: Colors.grey,
                  collapsedIconColor: Colors.grey,
                  children: List.generate(6, (slotIdx) {
                    final slot = favorites.pages[pageIdx].slots[slotIdx];
                    final slotLabel = slot.isNotEmpty
                        ? slot.station!.name
                        : 'Leer';
                    return ListTile(
                      leading: Icon(
                        slot.isEmpty
                            ? Icons.radio_button_unchecked
                            : Icons.radio_button_checked,
                        color: slot.isEmpty ? Colors.grey : Colors.white,
                        size: 20,
                      ),
                      title: Text(
                        'Platz ${slotIdx + 1}: $slotLabel',
                        style: const TextStyle(
                            color: Colors.white, fontSize: 13),
                      ),
                      onTap: () {
                        favorites.setFavorite(pageIdx, slotIdx, station);
                        Navigator.pop(ctx);
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              '${station.name} auf Seite ${pageIdx + 1}, Platz ${slotIdx + 1} gespeichert',
                            ),
                            duration: const Duration(seconds: 2),
                          ),
                        );
                      },
                    );
                  }),
                );
              }),
            ],
          ),
        );
      },
    );
  }
}

class _StationListTile extends StatelessWidget {
  final RadioStation station;
  final Color ambientColor;
  final VoidCallback? onTap;

  const _StationListTile({
    required this.station,
    required this.ambientColor,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: SizedBox(
        width: 40,
        height: 40,
        child: Mib2StationLogo(
          faviconUrl: station.favicon,
          size: 40,
        ),
      ),
      title: Text(
        station.name,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 14,
          fontWeight: FontWeight.w500,
        ),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      subtitle: Text(
        [station.country, station.state]
            .where((s) => s.isNotEmpty)
            .join(', '),
        style: const TextStyle(color: Colors.grey, fontSize: 11),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      trailing: IconButton(
        icon: Icon(Icons.add_box_outlined, color: ambientColor),
        tooltip: 'Als Favorit speichern',
        onPressed: onTap,
      ),
      onTap: onTap,
    );
  }
}

class _TreeNode {
  final String name;
  final bool isFolder;
  final VoidCallback? onExpand;

  const _TreeNode({
    required this.name,
    this.isFolder = false,
    this.onExpand,
  });
}
