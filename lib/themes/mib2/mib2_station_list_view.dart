import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:country_flags/country_flags.dart';
import '../../models/radio_station.dart';
import '../../services/ambient_provider.dart';
import '../../services/custom_stations_service.dart';
import '../../services/radio_browser_api.dart';
import '../../services/radio_player_service.dart';
import '../mib2/mib2_custom_station_dialog.dart';
import '../mib2/mib2_station_logo.dart';

enum _StationViewLevel {
  root,
  countries,
  genres,
  germanStates,
  customStations,
  stations,
  globalSearch,
}

/// Senderliste im MIB2-Stil mit kontextbezogener Suche ("Suche"),
/// eigenen Sendern, allen Ländern der API (inkl. Bundesländer) und Lazy-Loading.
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

  // Aktiver API-Kontext für kontextbezogene Suche & Lazy Loading
  String? _activeTag;
  String? _activeCountry;
  String? _activeState;

  // Kontextbezogene Suche
  final TextEditingController _searchController = TextEditingController();
  Timer? _searchDebounce;
  String _searchQuery = '';

  final ScrollController _scrollController = ScrollController();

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
    _searchQuery = '';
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
  }

  void _onSearchChanged(String value) {
    _searchDebounce?.cancel();
    final trimmed = value.trim();
    if (trimmed.isEmpty) {
      _clearSearchInCurrentContext();
      return;
    }
    _searchDebounce = Timer(const Duration(milliseconds: 420), () {
      _performContextSearch(trimmed);
    });
  }

  Future<void> _clearSearchInCurrentContext() async {
    _searchController.clear();
    _searchQuery = '';

    if (_level == _StationViewLevel.globalSearch) {
      _resetToRoot();
      return;
    }

    if (_level == _StationViewLevel.customStations) {
      setState(() {});
      return;
    }

    if (_level == _StationViewLevel.countries ||
        _level == _StationViewLevel.genres) {
      setState(() {});
      return;
    }

    if (_level == _StationViewLevel.stations) {
      if (_activeTag != null) {
        await _loadByGenre(_breadcrumb.first, _activeTag!);
      } else if (_activeState != null) {
        await _loadByGermanState(_activeState!);
      } else if (_activeCountry != null) {
        await _loadByCountry(_breadcrumb.first, _activeCountry!);
      }
      return;
    }

    setState(() {});
  }

  Future<void> _performContextSearch(String query) async {
    _searchQuery = query;

    // Eigene Sender: lokal innerhalb der eigenen Sender filtern
    if (_level == _StationViewLevel.customStations) {
      setState(() {});
      return;
    }

    // Oberste Ebene oder Navigationsübersichten: global über alle Sender
    if (_level == _StationViewLevel.root ||
        _level == _StationViewLevel.countries ||
        _level == _StationViewLevel.genres ||
        _level == _StationViewLevel.germanStates ||
        _level == _StationViewLevel.globalSearch) {
      final isCountrySearch = _level == _StationViewLevel.germanStates;
      setState(() {
        if (!isCountrySearch) {
          _level = _StationViewLevel.globalSearch;
          _breadcrumb
            ..clear()
            ..add('Suche: "$query"');
        } else {
          _level = _StationViewLevel.stations;
          _activeCountry = 'Germany';
          _activeState = null;
          _activeTag = null;
        }
        _isLoading = true;
        _stations.clear();
        _currentOffset = 0;
        _hasMore = false;
      });

      final results = await RadioBrowserApi.searchStations(
        query,
        country: isCountrySearch ? 'Germany' : null,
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
      return;
    }

    // Innerhalb einer geöffneten Kategorie/Region: kontextbezogen nur dort suchen!
    setState(() {
      _isLoading = true;
      _stations.clear();
      _currentOffset = 0;
      _hasMore = false;
    });

    final results = await RadioBrowserApi.searchStations(
      query,
      tag: _activeTag,
      country: _activeCountry,
      state: _activeState,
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
    _searchController.clear();
    _searchQuery = '';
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
    _searchController.clear();
    _searchQuery = '';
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
    _searchController.clear();
    _searchQuery = '';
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
    _searchController.clear();
    _searchQuery = '';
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

  void _openCustomStations() {
    _searchController.clear();
    _searchQuery = '';
    setState(() {
      _level = _StationViewLevel.customStations;
      _breadcrumb
        ..clear()
        ..add('Eigene Sender');
      _activeTag = null;
      _activeCountry = null;
      _activeState = null;
    });
  }

  Future<void> _openCountries() async {
    _searchController.clear();
    _searchQuery = '';
    setState(() {
      _level = _StationViewLevel.countries;
      _breadcrumb
        ..clear()
        ..add('Sender nach Land sortiert');
      _activeTag = null;
      _activeCountry = null;
      _activeState = null;
      _stations.clear();
    });
    await _ensureCountriesLoaded();
  }

  void _openGenres() {
    _searchController.clear();
    _searchQuery = '';
    setState(() {
      _level = _StationViewLevel.genres;
      _breadcrumb
        ..clear()
        ..add('Sender nach Kategorie sortiert');
      _activeTag = null;
      _activeCountry = null;
      _activeState = null;
      _stations.clear();
    });
  }

  Future<void> _loadMoreStations() async {
    setState(() => _isLoadingMore = true);
    List<RadioStation> more = [];
    if (_searchQuery.isNotEmpty) {
      more = await RadioBrowserApi.searchStations(
        _searchQuery,
        tag: _activeTag,
        country: _activeCountry,
        state: _activeState,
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
    switch (_level) {
      case _StationViewLevel.root:
        widget.onBack?.call();
        return;
      case _StationViewLevel.globalSearch:
      case _StationViewLevel.customStations:
      case _StationViewLevel.countries:
      case _StationViewLevel.genres:
        _resetToRoot();
        return;
      case _StationViewLevel.germanStates:
        _searchController.clear();
        _searchQuery = '';
        setState(() {
          _level = _StationViewLevel.countries;
          _breadcrumb
            ..clear()
            ..add('Sender nach Land sortiert');
          _stations.clear();
          _hasMore = false;
        });
        _ensureCountriesLoaded();
        return;
      case _StationViewLevel.stations:
        if (_breadcrumb.length == 2 && _breadcrumb.first == 'Deutschland') {
          _searchController.clear();
          _searchQuery = '';
          setState(() {
            _level = _StationViewLevel.germanStates;
            _breadcrumb.removeLast();
            _stations.clear();
            _hasMore = false;
          });
        } else if (_activeTag != null) {
          _openGenres();
        } else if (_activeCountry != null) {
          _openCountries();
        } else {
          _resetToRoot();
        }
        return;
    }
  }

  void _playAndReturn(RadioStation station) {
    context.read<RadioPlayerService>().playStation(station);
    widget.onBack?.call();
  }

  Future<void> _addCustomStation() async {
    final ambient = context.read<AmbientProvider>();
    final customService = context.read<CustomStationsService>();
    final created = await showCustomStationDialog(
      context,
      accentColor: ambient.colors.primary,
    );
    if (created != null) {
      await customService.addStation(created);
    }
  }

  Future<void> _editCustomStation(RadioStation station) async {
    final ambient = context.read<AmbientProvider>();
    final customService = context.read<CustomStationsService>();
    final updated = await showCustomStationDialog(
      context,
      accentColor: ambient.colors.primary,
      existing: station,
    );
    if (updated != null) {
      await customService.updateStation(updated);
    }
  }

  /// Bearbeitet einen vorhandenen (API-)Sender: Name und Logo können
  /// überschrieben werden. Die Änderung wird als Override gespeichert und
  /// hat beim Anzeigen Vorrang vor den Original-API-Daten.
  Future<void> _editStation(RadioStation station) async {
    final ambient = context.read<AmbientProvider>();
    final customService = context.read<CustomStationsService>();

    // Bestehende Überride laden, falls vorhanden, sonst Original als Basis
    final existingOverride = customService.getOverride(station.stationUuid);
    final base = existingOverride ?? station;

    final updated = await showCustomStationDialog(
      context,
      accentColor: ambient.colors.primary,
      existing: base,
    );
    if (updated != null) {
      await customService.setOverride(updated);
    }
  }

  @override
  Widget build(BuildContext context) {
    final ambient = context.watch<AmbientProvider>();
    final player = context.watch<RadioPlayerService>();
    final customStations = context.watch<CustomStationsService>();

    final media = MediaQuery.of(context);
    final keyboardBottom = media.viewInsets.bottom;
    // Bei geöffneter Tastatur (z. B. Suche im Querformat) weniger vertikalen
    // Fix-Raum verbrauchen, damit Kopfzeile und Suchleiste nicht überlaufen.
    final bool tight = keyboardBottom > 0;
    final double headerTopPad = tight ? 6.0 : 12.0;
    final double headerBottomPad = tight ? 4.0 : 8.0;

    return Column(
      children: [
        // Kopfzeile
        Container(
          padding: EdgeInsets.fromLTRB(16, headerTopPad, 8, headerBottomPad),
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
              IconButton(
                icon: Icon(
                  Icons.add_circle_outline_rounded,
                  color: ambient.colors.accent,
                ),
                tooltip: 'Eigenen Sender hinzufügen',
                onPressed: _addCustomStation,
              ),
              if (_level == _StationViewLevel.countries)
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
          padding:
              EdgeInsets.symmetric(horizontal: 16, vertical: tight ? 4.0 : 8.0),
          color: const Color(0xFF232323),
          child: Row(
            children: [
              Icon(Icons.radio_rounded, color: ambient.colors.accent, size: 16),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  _breadcrumb.isEmpty
                      ? 'Übersicht'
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

        // Kontextbezogene Suchleiste mit schlichtem Label "Suche"
        Padding(
          padding: EdgeInsets.fromLTRB(
            12,
            tight ? 4.0 : 8.0,
            12,
            tight ? 4.0 : 8.0,
          ),
          child: TextField(
            controller: _searchController,
            onChanged: _onSearchChanged,
            onSubmitted: (val) {
              _searchDebounce?.cancel();
              if (val.trim().isNotEmpty) {
                _performContextSearch(val.trim());
              }
            },
            style: const TextStyle(color: Colors.white, fontSize: 14),
            decoration: InputDecoration(
              hintText: 'Suche',
              hintStyle: TextStyle(color: Colors.grey.shade500, fontSize: 14),
              prefixIcon: Icon(Icons.search_rounded,
                  color: ambient.colors.primary, size: 20),
              suffixIcon: _searchController.text.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.clear_rounded,
                          color: Colors.grey, size: 18),
                      onPressed: _clearSearchInCurrentContext,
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
              : _buildBody(ambient, player, customStations),
        ),
      ],
    );
  }

  Widget _buildBody(
    AmbientProvider ambient,
    RadioPlayerService player,
    CustomStationsService customStations,
  ) {
    switch (_level) {
      case _StationViewLevel.root:
        return _buildRootList(ambient);
      case _StationViewLevel.countries:
        return _buildCountryList(ambient);
      case _StationViewLevel.genres:
        return _buildGenreList(ambient);
      case _StationViewLevel.germanStates:
        return _buildGermanStatesList(ambient);
      case _StationViewLevel.customStations:
        return _buildCustomStationsList(ambient, player, customStations);
      case _StationViewLevel.stations:
      case _StationViewLevel.globalSearch:
        return _buildStationList(ambient, player, customStations);
    }
  }

  /// Gemeinsame, größere Zeile für Navigations-Einträge (ohne Ordner-Icons).
  Widget _buildNavTile({
    required String title,
    required VoidCallback onTap,
    Widget? leading,
  }) {
    final size = MediaQuery.sizeOf(context);
    final rowHeight = (size.height * 0.078).clamp(60.0, 84.0);
    final fontSize = (size.height * 0.024).clamp(17.0, 24.0);
    final horizontalPadding = (size.width * 0.025).clamp(16.0, 40.0);

    return InkWell(
      onTap: onTap,
      child: SizedBox(
        height: rowHeight,
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: horizontalPadding),
          child: Row(
            children: [
              if (leading != null) ...[
                leading,
                const SizedBox(width: 16),
              ],
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: fontSize,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _navDivider(AmbientProvider ambient) {
    return Divider(
      color: ambient.colors.primary.withAlpha(64),
      height: 1,
      indent: 20,
      endIndent: 16,
    );
  }

  Widget _buildRootList(AmbientProvider ambient) {
    return ListView.separated(
      itemCount: 3,
      separatorBuilder: (_, _) => _navDivider(ambient),
      itemBuilder: (context, index) {
        switch (index) {
          case 0:
            return _buildNavTile(
              title: 'Eigene Sender',
              onTap: _openCustomStations,
            );
          case 1:
            return _buildNavTile(
              title: 'Sender nach Land sortiert',
              onTap: _openCountries,
            );
          default:
            return _buildNavTile(
              title: 'Sender nach Kategorie sortiert',
              onTap: _openGenres,
            );
        }
      },
    );
  }

  Widget _buildGenreList(AmbientProvider ambient) {
    final entries = _genres.entries.toList();
    return ListView.separated(
      itemCount: entries.length,
      separatorBuilder: (_, _) => _navDivider(ambient),
      itemBuilder: (context, index) {
        final entry = entries[index];
        return _buildNavTile(
          title: entry.key,
          onTap: () => _loadByGenre(entry.key, entry.value),
        );
      },
    );
  }

  Widget _buildCountryList(AmbientProvider ambient) {
    if (_countries.isEmpty) {
      return const Center(
        child: Text(
          'Keine Länder gefunden',
          style: TextStyle(color: Colors.grey, fontSize: 16),
        ),
      );
    }

    final size = MediaQuery.sizeOf(context);
    final flagHeight = (size.height * 0.036).clamp(20.0, 30.0);
    final flagWidth = flagHeight * 1.45;

    return ListView.separated(
      itemCount: _countries.length,
      separatorBuilder: (_, _) => _navDivider(ambient),
      itemBuilder: (context, index) {
        final country = _countries[index];
        final isGermany = country.name.toLowerCase() == 'germany';
        final isoCode = country.isoCode.trim().toUpperCase();
        return _buildNavTile(
          leading: isoCode.isEmpty
              ? null
              : CountryFlag.fromCountryCode(
                  isoCode,
                  theme: ImageTheme(
                    width: flagWidth,
                    height: flagHeight,
                    shape: const RoundedRectangle(3),
                  ),
                ),
          title: isGermany ? 'Deutschland' : country.name,
          onTap: () => _onCountryTap(country),
        );
      },
    );
  }

  Widget _buildGermanStatesList(AmbientProvider ambient) {
    return ListView.separated(
      itemCount: _germanStates.length + 1,
      separatorBuilder: (_, _) => _navDivider(ambient),
      itemBuilder: (context, index) {
        if (index == 0) {
          return _buildNavTile(
            title: 'Alle Sender in Deutschland',
            onTap: () => _loadByCountry('Deutschland', 'Germany'),
          );
        }
        final state = _germanStates[index - 1];
        return _buildNavTile(
          title: state,
          onTap: () => _loadByGermanState(state),
        );
      },
    );
  }

  Widget _buildCustomStationsList(
    AmbientProvider ambient,
    RadioPlayerService player,
    CustomStationsService customStations,
  ) {
    // Eigene Sender und modifizierte Datenbank-Sender gemeinsam anzeigen.
    final entries = <(RadioStation, bool)>[
      for (final station in customStations.stations) (station, false),
      for (final station in customStations.overrides) (station, true),
    ];
    final q = _searchQuery.toLowerCase();
    final filtered = q.isEmpty
        ? entries
        : entries
            .where((entry) =>
                customStations.effectiveName(entry.$1).toLowerCase().contains(q))
            .toList();

    if (filtered.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Keine eigenen Sender vorhanden',
              style: TextStyle(color: Colors.grey, fontSize: 15),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: _addCustomStation,
              icon: const Icon(Icons.add_rounded),
              label: const Text('Eigenen Sender hinzufügen'),
              style: OutlinedButton.styleFrom(
                foregroundColor: ambient.colors.primary,
                side: BorderSide(color: ambient.colors.primary),
              ),
            ),
          ],
        ),
      );
    }

    return ListView.separated(
      itemCount: filtered.length,
      separatorBuilder: (_, _) => Divider(
        color: ambient.colors.primary.withAlpha(64),
        height: 1,
        indent: 72,
      ),
      itemBuilder: (context, index) {
        final (station, isOverride) = filtered[index];
        final isCurrent =
            player.currentStation?.stationUuid == station.stationUuid;
        final displayName = customStations.effectiveName(station);
        return ListTile(
          leading: ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: Mib2StationLogo(
              faviconUrl: customStations.effectiveFavicon(station),
              homepageUrl: station.homepage,
              streamUrl: station.urlResolved,
              customLogoBase64: customStations.effectiveLogo(station),
              size: 48,
            ),
          ),
          title: Text(
            displayName,
            style: TextStyle(
              color: isCurrent ? ambient.colors.primary : Colors.white,
              fontSize: 17,
              fontWeight: isCurrent ? FontWeight.w600 : FontWeight.normal,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          subtitle: Row(
            children: [
              if (isOverride) ...[
                Icon(Icons.tune_rounded,
                    size: 14, color: ambient.colors.accent),
                const SizedBox(width: 4),
                Text(
                  'Modifizierter Sender',
                  style: TextStyle(
                    color: ambient.colors.accent,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(width: 8),
              ],
              Expanded(
                child: Text(
                  station.urlResolved,
                  style: TextStyle(color: Colors.grey.shade500, fontSize: 12),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                icon: const Icon(Icons.edit_outlined,
                    color: Colors.white70, size: 20),
                tooltip: 'Bearbeiten',
                onPressed: () => isOverride
                    ? _editStation(station)
                    : _editCustomStation(station),
              ),
              IconButton(
                icon: const Icon(Icons.delete_outline,
                    color: Colors.redAccent, size: 20),
                tooltip: isOverride
                    ? 'Überschreibung entfernen'
                    : 'Löschen',
                onPressed: () => isOverride
                    ? customStations.removeOverride(station.stationUuid)
                    : customStations.removeStation(station.stationUuid),
              ),
            ],
          ),
          onTap: () => _playAndReturn(station),
        );
      },
    );
  }

  Widget _buildStationList(
      AmbientProvider ambient, RadioPlayerService player,
      CustomStationsService customStations) {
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
        indent: 72,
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
        // Effektive Werte: Überschreibungen (Name, Logo) haben Vorrang
        final displayName = customStations.effectiveName(station);
        final displayLogo = customStations.effectiveLogo(station);
        final displayFavicon = customStations.effectiveFavicon(station);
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
              faviconUrl: displayFavicon,
              homepageUrl: station.homepage,
              streamUrl: station.urlResolved,
              customLogoBase64: displayLogo,
              size: 48,
            ),
          ),
          title: Text(
            displayName,
            style: TextStyle(
              color: isCurrent ? ambient.colors.primary : Colors.white,
              fontSize: 17,
              fontWeight: isCurrent ? FontWeight.w600 : FontWeight.normal,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          subtitle: subtitleParts.isNotEmpty
              ? Text(
                  subtitleParts.join(' · '),
                  style: TextStyle(color: Colors.grey.shade500, fontSize: 13),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                )
              : null,
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                icon: const Icon(
                    Icons.edit_outlined, color: Colors.white70, size: 20),
                tooltip: 'Bearbeiten',
                onPressed: () => _editStation(station),
              ),
              Icon(
                isCurrent ? Icons.graphic_eq_rounded : Icons.play_arrow_rounded,
                color: isCurrent ? ambient.colors.primary : Colors.grey.shade400,
                size: 26,
              ),
            ],
          ),
          onTap: () => _playAndReturn(station),
        );
      },
    );
  }
}
