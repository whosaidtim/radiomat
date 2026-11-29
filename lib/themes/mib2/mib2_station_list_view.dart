import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../models/radio_station.dart';
import '../../services/ambient_provider.dart';
import '../../services/radio_browser_api.dart';
import '../../services/radio_player_service.dart';
import '../mib2/mib2_station_logo.dart';

/// Kategorie-Modus für die Senderliste.
enum StationListMode {
  genre,
  country,
}

enum _StationViewLevel {
  root,
  germanStates,
  stations,
  globalSearch,
}

/// Senderliste im MIB2-Stil mit globaler Suche, allen Ländern der API
/// (inkl. Bundesländer für Deutschland), Lazy-Loading und Sofort-Wiedergabe.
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
  static const int _pageSize = 60;

  StationListMode _mode = StationListMode.genre;
  _StationViewLevel _level = _StationViewLevel.root;

  final List<String> _breadcrumb = [];
  List<RadioStation> _stations = [];
  List<RadioCountry> _countries = [];
  bool _countriesLoaded = false;
  bool _sortCountriesByCount = true;

  bool _isLoading = false;
  bool _isLoadingMore = false;
  bool _hasMore = false;
  int _currentOffset = 0;

  // Aktiver API-Kontext für Lazy Loading
  String? _activeTag;
  String? _activeCountry;
  String? _activeState;

  // Globale Suche
  final TextEditingController _searchController = TextEditingController();
  Timer? _searchDebounce;
  String _globalQuery = '';

  final ScrollController _scrollController = ScrollController();

  // Genre-Kategorien
  static const Map<String, String> _genres = {
    'Pop': 'pop',
    'Schlager': 'schlager',
    'Electronic / Dance': 'electronic',
    '80er': '80s',
    '90er': '90s',
    'Rock': 'rock',
    'News / Talk': 'news',
    'Klassik': 'classical',
    'Jazz': 'jazz',
    'Hip-Hop': 'hip hop',
    'Chillout / Lounge': 'chillout',
    'Oldies': 'oldies',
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
    _scrollController.addListener(_onScroll);
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _searchController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (_scrollController.position.pixels >=
            _scrollController.position.maxScrollExtent - 250 &&
        !_isLoading &&
        !_isLoadingMore &&
        _hasMore) {
      _loadMoreStations();
    }
  }

  Future<void> _ensureCountriesLoaded() async {
    if (_countriesLoaded) return;
    setState(() => _isLoading = true);
    final countries = await RadioBrowserApi.getCountries(
      sortByCount: _sortCountriesByCount,
    );
    if (!mounted) return;
    setState(() {
      _countries = countries;
      _countriesLoaded = true;
      _isLoading = false;
    });
  }

  Future<void> _toggleCountrySort() async {
    _sortCountriesByCount = !_sortCountriesByCount;
    _countriesLoaded = false;
    await _ensureCountriesLoaded();
  }

  void _resetToRoot() {
    _searchController.clear();
    _globalQuery = '';
    setState(() {
      _level = _StationViewLevel.root;
      _breadcrumb.clear();
      _stations.clear();
      _activeTag = null;
      _activeCountry = null;
      _activeState = null;
      _hasMore = false;
      _currentOffset = 0;
    });
    if (_mode == StationListMode.country) {
      _ensureCountriesLoaded();
    }
  }

  void _onSearchChanged(String value) {
    _searchDebounce?.cancel();
    final trimmed = value.trim();
    if (trimmed.isEmpty) {
      if (_globalQuery.isNotEmpty) {
        _resetToRoot();
      }
      return;
    }
    _searchDebounce = Timer(const Duration(milliseconds: 420), () {
      _performGlobalSearch(trimmed);
    });
  }

  Future<void> _performGlobalSearch(String query) async {
    setState(() {
      _globalQuery = query;
      _level = _StationViewLevel.globalSearch;
      _breadcrumb
        ..clear()
        ..add('Suche: "$query"');
      _isLoading = true;
      _stations.clear();
      _currentOffset = 0;
      _hasMore = false;
    });

    final results = await RadioBrowserApi.searchStations(
      query,
      limit: _pageSize,
      offset: 0,
    );
    if (!mounted) return;
    setState(() {
      _stations = results;
      _currentOffset = results.length;
      _hasMore = results.length >= _pageSize;
      _isLoading = false;
    });
  }

  Future<void> _loadByGenre(String displayName, String tag) async {
    setState(() {
      _level = _StationViewLevel.stations;
      _isLoading = true;
      _breadcrumb
        ..clear()
        ..add(displayName);
      _activeTag = tag;
      _activeCountry = null;
      _activeState = null;
      _stations.clear();
      _currentOffset = 0;
      _hasMore = false;
    });

    final stations = await RadioBrowserApi.getByTag(
      tag,
      limit: _pageSize,
      offset: 0,
    );
    if (!mounted) return;
    setState(() {
      _stations = stations;
      _currentOffset = stations.length;
      _hasMore = stations.length >= _pageSize;
      _isLoading = false;
    });
  }

  Future<void> _onCountryTap(RadioCountry country) async {
    if (country.name.toLowerCase() == 'germany') {
      setState(() {
        _level = _StationViewLevel.germanStates;
        _breadcrumb
          ..clear()
          ..add('Deutschland');
        _stations.clear();
      });
      return;
    }

    await _loadByCountry(country.name, country.name);
  }

  Future<void> _loadByCountry(String displayName, String apiCountry) async {
    setState(() {
      _level = _StationViewLevel.stations;
      _isLoading = true;
      _breadcrumb
        ..clear()
        ..add(displayName);
      _activeCountry = apiCountry;
      _activeState = null;
      _activeTag = null;
      _stations.clear();
      _currentOffset = 0;
      _hasMore = false;
    });

    final stations = await RadioBrowserApi.getByCountry(
      apiCountry,
      limit: _pageSize,
      offset: 0,
    );
    if (!mounted) return;
    setState(() {
      _stations = stations;
      _currentOffset = stations.length;
      _hasMore = stations.length >= _pageSize;
      _isLoading = false;
    });
  }

  Future<void> _loadByGermanState(String state) async {
    setState(() {
      _level = _StationViewLevel.stations;
      _isLoading = true;
      _breadcrumb
        ..clear()
        ..add('Deutschland')
        ..add(state);
      _activeState = state;
      _activeCountry = null;
      _activeTag = null;
      _stations.clear();
      _currentOffset = 0;
      _hasMore = false;
    });

    final stations = await RadioBrowserApi.getByState(
      state,
      limit: _pageSize,
      offset: 0,
    );
    if (!mounted) return;
    setState(() {
      _stations = stations;
      _currentOffset = stations.length;
      _hasMore = stations.length >= _pageSize;
      _isLoading = false;
    });
  }

  Future<void> _loadMoreStations() async {
    setState(() => _isLoadingMore = true);
    List<RadioStation> more = [];
    if (_level == _StationViewLevel.globalSearch && _globalQuery.isNotEmpty) {
      more = await RadioBrowserApi.searchStations(
        _globalQuery,
        limit: _pageSize,
        offset: _currentOffset,
      );
    } else if (_activeTag != null) {
      more = await RadioBrowserApi.getByTag(
        _activeTag!,
        limit: _pageSize,
        offset: _currentOffset,
      );
    } else if (_activeState != null) {
      more = await RadioBrowserApi.getByState(
        _activeState!,
        limit: _pageSize,
        offset: _currentOffset,
      );
    } else if (_activeCountry != null) {
      more = await RadioBrowserApi.getByCountry(
        _activeCountry!,
        limit: _pageSize,
        offset: _currentOffset,
      );
    }

    if (!mounted) return;
    setState(() {
      _stations.addAll(more);
      _currentOffset += more.length;
      _hasMore = more.length >= _pageSize;
      _isLoadingMore = false;
    });
  }

  void _navigateBackInTree() {
    if (_level == _StationViewLevel.globalSearch) {
      _resetToRoot();
    } else if (_level == _StationViewLevel.stations &&
        _breadcrumb.length == 2 &&
        _breadcrumb.first == 'Deutschland') {
      setState(() {
        _level = _StationViewLevel.germanStates;
        _breadcrumb.removeLast();
        _stations.clear();
        _hasMore = false;
      });
    } else if (_level != _StationViewLevel.root) {
      _resetToRoot();
    } else {
      widget.onBack?.call();
    }
  }

  void _playAndReturn(RadioStation station) {
    context.read<RadioPlayerService>().playStation(station);
    widget.onBack?.call();
  }

  @override
  Widget build(BuildContext context) {
    final ambient = context.watch<AmbientProvider>();
    final player = context.watch<RadioPlayerService>();

    return Column(
      children: [
        // Kopfzeile
        Container(
          padding: const EdgeInsets.fromLTRB(16, 12, 8, 8),
          child: Row(
            children: [
              const Expanded(
                child: Text(
                  'Senderliste',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 19,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              if (_level == _StationViewLevel.root &&
                  _mode == StationListMode.country)
                IconButton(
                  icon: Icon(
                    _sortCountriesByCount
                        ? Icons.sort_rounded
                        : Icons.sort_by_alpha_rounded,
                    color: ambient.colors.accent,
                  ),
                  tooltip: _sortCountriesByCount
                      ? 'Alphabetisch sortieren'
                      : 'Nach Senderanzahl sortieren',
                  onPressed: _toggleCountrySort,
                ),
              IconButton(
                icon: Icon(
                  _mode == StationListMode.genre
                      ? Icons.public_rounded
                      : Icons.category_rounded,
                  color: ambient.colors.primary,
                ),
                tooltip: _mode == StationListMode.genre
                    ? 'Nach Land / Region gliedern'
                    : 'Nach Genre gliedern',
                onPressed: () {
                  setState(() {
                    _mode = _mode == StationListMode.genre
                        ? StationListMode.country
                        : StationListMode.genre;
                  });
                  _resetToRoot();
                },
              ),
              IconButton(
                icon: Icon(Icons.settings_rounded, color: ambient.colors.primary),
                tooltip: 'Einstellungen',
                onPressed: widget.onOpenSettings,
              ),
              IconButton(
                icon: Icon(Icons.arrow_back_rounded,
                    color: ambient.colors.primary),
                tooltip: 'Zurück',
                onPressed: _navigateBackInTree,
              ),
            ],
          ),
        ),

        // Trennlinie in Farbe 1
        Container(height: 2, color: ambient.colors.primary),

        // Breadcrumb-Statuszeile
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          color: const Color(0xFF232323),
          child: Row(
            children: [
              Icon(Icons.radio_rounded, color: ambient.colors.accent, size: 16),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  _breadcrumb.isEmpty
                      ? (_mode == StationListMode.genre
                          ? 'Alle Genres'
                          : 'Alle Länder (${_countries.length})')
                      : _breadcrumb.join(' ▸ '),
                  style: const TextStyle(color: Colors.white, fontSize: 13),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (_level != _StationViewLevel.root)
                GestureDetector(
                  onTap: _resetToRoot,
                  child: Text(
                    'Übersicht',
                    style: TextStyle(
                      color: ambient.colors.primary,
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
            ],
          ),
        ),

        // Dauerhaft erreichbare globale Suchleiste
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
          child: TextField(
            controller: _searchController,
            onChanged: _onSearchChanged,
            onSubmitted: (val) {
              _searchDebounce?.cancel();
              if (val.trim().isNotEmpty) {
                _performGlobalSearch(val.trim());
              }
            },
            style: const TextStyle(color: Colors.white, fontSize: 14),
            decoration: InputDecoration(
              hintText: 'Globale Suche über alle Länder & Genres…',
              hintStyle: TextStyle(color: Colors.grey.shade500, fontSize: 13),
              prefixIcon: Icon(Icons.search_rounded,
                  color: ambient.colors.primary, size: 20),
              suffixIcon: _searchController.text.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.clear_rounded,
                          color: Colors.grey, size: 18),
                      onPressed: _resetToRoot,
                    )
                  : null,
              filled: true,
              fillColor: const Color(0xFF2A2A2A),
              contentPadding: const EdgeInsets.symmetric(vertical: 10),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(6),
                borderSide:
                    BorderSide(color: ambient.colors.primary.withAlpha(100)),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(6),
                borderSide: BorderSide(color: ambient.colors.primary),
              ),
            ),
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
              : _buildBody(ambient, player),
        ),
      ],
    );
  }

  Widget _buildBody(AmbientProvider ambient, RadioPlayerService player) {
    switch (_level) {
      case _StationViewLevel.root:
        if (_mode == StationListMode.genre) {
          return _buildGenreList(ambient);
        }
        return _buildCountryList(ambient);
      case _StationViewLevel.germanStates:
        return _buildGermanStatesList(ambient);
      case _StationViewLevel.stations:
      case _StationViewLevel.globalSearch:
        return _buildStationList(ambient, player);
    }
  }

  Widget _buildGenreList(AmbientProvider ambient) {
    final entries = _genres.entries.toList();
    return ListView.separated(
      itemCount: entries.length,
      separatorBuilder: (_, _) => Divider(
        color: ambient.colors.primary.withAlpha(64),
        height: 1,
        indent: 16,
      ),
      itemBuilder: (context, index) {
        final entry = entries[index];
        return ListTile(
          leading: Icon(Icons.folder_rounded, color: ambient.colors.primary),
          title: Text(
            entry.key,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 15,
              fontWeight: FontWeight.w500,
            ),
          ),
          trailing: Icon(Icons.chevron_right, color: Colors.grey.shade600),
          onTap: () => _loadByGenre(entry.key, entry.value),
        );
      },
    );
  }

  Widget _buildCountryList(AmbientProvider ambient) {
    if (_countries.isEmpty) {
      return Center(
        child: Text(
          'Keine Länder geladen.',
          style: TextStyle(color: Colors.grey.shade500),
        ),
      );
    }
    return ListView.separated(
      itemCount: _countries.length,
      separatorBuilder: (_, _) => Divider(
        color: ambient.colors.primary.withAlpha(64),
        height: 1,
        indent: 16,
      ),
      itemBuilder: (context, index) {
        final country = _countries[index];
        final isGermany = country.name.toLowerCase() == 'germany';
        return ListTile(
          leading: Icon(
            isGermany ? Icons.flag_rounded : Icons.public_rounded,
            color: ambient.colors.primary,
          ),
          title: Text(
            isGermany ? 'Deutschland (Germany)' : country.name,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 15,
              fontWeight: FontWeight.w500,
            ),
          ),
          subtitle: Text(
            '${country.stationCount} Sender',
            style: TextStyle(color: Colors.grey.shade500, fontSize: 12),
          ),
          trailing: Icon(Icons.chevron_right, color: Colors.grey.shade600),
          onTap: () => _onCountryTap(country),
        );
      },
    );
  }

  Widget _buildGermanStatesList(AmbientProvider ambient) {
    return ListView.separated(
      itemCount: _germanStates.length + 1,
      separatorBuilder: (_, _) => Divider(
        color: ambient.colors.primary.withAlpha(64),
        height: 1,
        indent: 16,
      ),
      itemBuilder: (context, index) {
        if (index == 0) {
          return ListTile(
            leading: Icon(Icons.radio_rounded, color: ambient.colors.accent),
            title: const Text(
              'Alle Sender in Deutschland',
              style: TextStyle(
                color: Colors.white,
                fontSize: 15,
                fontWeight: FontWeight.w600,
              ),
            ),
            trailing: Icon(Icons.chevron_right, color: Colors.grey.shade600),
            onTap: () => _loadByCountry('Deutschland', 'Germany'),
          );
        }
        final state = _germanStates[index - 1];
        return ListTile(
          leading: Icon(Icons.folder_rounded, color: ambient.colors.primary),
          title: Text(
            state,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 15,
              fontWeight: FontWeight.w500,
            ),
          ),
          trailing: Icon(Icons.chevron_right, color: Colors.grey.shade600),
          onTap: () => _loadByGermanState(state),
        );
      },
    );
  }

  Widget _buildStationList(
      AmbientProvider ambient, RadioPlayerService player) {
    if (_stations.isEmpty) {
      return const Center(
        child: Text(
          'Keine Sender gefunden',
          style: TextStyle(color: Colors.grey, fontSize: 15),
        ),
      );
    }

    return ListView.separated(
      controller: _scrollController,
      itemCount: _stations.length + (_isLoadingMore ? 1 : 0),
      separatorBuilder: (_, _) => Divider(
        color: ambient.colors.primary.withAlpha(64),
        height: 1,
        indent: 60,
      ),
      itemBuilder: (context, index) {
        if (index >= _stations.length) {
          return Padding(
            padding: const EdgeInsets.all(16),
            child: Center(
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: ambient.colors.primary,
              ),
            ),
          );
        }

        final station = _stations[index];
        final isCurrent =
            player.currentStation?.stationUuid == station.stationUuid;
        final subtitleParts = <String>[
          if (station.country.isNotEmpty) station.country,
          if (station.state.isNotEmpty) station.state,
          if (station.codec.isNotEmpty && station.bitrate > 0)
            '${station.codec.toUpperCase()} ${station.bitrate} kbps',
        ];

        return ListTile(
          leading: ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: Mib2StationLogo(
              faviconUrl: station.favicon,
              size: 40,
            ),
          ),
          title: Text(
            station.name,
            style: TextStyle(
              color: isCurrent ? ambient.colors.primary : Colors.white,
              fontSize: 15,
              fontWeight: isCurrent ? FontWeight.w600 : FontWeight.normal,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          subtitle: subtitleParts.isNotEmpty
              ? Text(
                  subtitleParts.join(' · '),
                  style: TextStyle(color: Colors.grey.shade500, fontSize: 12),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                )
              : null,
          trailing: Icon(
            isCurrent ? Icons.graphic_eq_rounded : Icons.play_arrow_rounded,
            color: isCurrent ? ambient.colors.primary : Colors.grey.shade400,
            size: 24,
          ),
          onTap: () => _playAndReturn(station),
        );
      },
    );
  }
}
