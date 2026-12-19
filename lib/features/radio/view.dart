import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/audio/player_notifier.dart';

import '../../shared/models/radio_station.dart';

import 'services/radio_favorites_service.dart';
import 'widgtes/station_item.dart';

class RadioView extends StatefulWidget {
  const RadioView({super.key});

  @override
  State<RadioView> createState() => _RadioViewState();
}

class _RadioViewState extends State<RadioView> with SingleTickerProviderStateMixin {

  late final TabController _tabController;
  final ScrollController _scrollController = ScrollController();

  final PlayerNotifier _playerNotifier = PlayerNotifier.instance;

  List<RadioStation> _searchedStations = [];
  List<RadioStation> _favoriteStations = [];

  final int _pageSizeLimit = 20;
  bool _isFetchingMore = false;
  bool _hasMore = true;

  bool _isFetchingMoreFavorite = false;
  bool _hasMoreFavorite = true;
  
  bool _isLoadingSearch = false;
  bool _isLoadingFavorite = false;

  String _activeQuery = '';
  String _filter = '';
  String _sort = 'rating';
  Timer? _debounceTimer;

  bool get isLoading => _isLoadingSearch || _isFetchingMore;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _scrollController.addListener(_scrollListener);

    _queryFavoriteStations('');
    
    // Wire up global state hooks to trigger UI updates during buffering
    _playerNotifier.addListener(_onPlayerStateTick);

    _tabController.addListener(() {
      if (!_tabController.indexIsChanging) {
        _loadTabContentOnDemand();
      }
    });
  }

  @override
  void dispose() {
    _playerNotifier.removeListener(_onPlayerStateTick);
    _debounceTimer?.cancel();
    _tabController.dispose();
    _scrollController.dispose();

    super.dispose();
  }

  void _onPlayerStateTick() => setState(() {});


  Future<void> _toggleFavorite(RadioStation station) async {
    final isFav = station.favorite;
    final stationChanged = await RadioFavoritesService.setFavorite(station, !isFav);

    setState(() {
      if (isFav) {
        _favoriteStations.removeWhere((s) => s.id == station.id);
      } else {
        // _favoriteStations.add(station);
        //_favoriteStations.insert(0, station.copyWith(favorite: true));
        //if (!_hasMoreFavorite) _favoriteStations.add(station);
        
        if (_matchFilter(station)) {
          _favoriteStations.insert(0, stationChanged);
        }
      }

      final index = _searchedStations.indexWhere((s) => s.id == station.id);

      if (index != -1) {
        _searchedStations[index] = _searchedStations[index].copyWith(favorite: !isFav);
      }
    });
    
  }

  void _onSearchChanged(String query) {
    _debounceTimer?.cancel();
    _debounceTimer = Timer(const Duration(milliseconds: 800), () {
      if (mounted) {

        if (_tabController.index == 0) {
          _queryFavoriteStations(query);
        }
        else {
          if (query.length < 3) query = '';

          _queryStations(query);
        }
      }
    });
  }

  Future<void> _queryStations(String query) async {
    setState(() {
      _isLoadingSearch = true;
      _hasMore = true;
      _activeQuery = query;
    });

    try {
      final results = await RadioFavoritesService.queryStations(query: query, limit: _pageSizeLimit);

      if (!mounted) return;
      // if (_activeQuery != query) return;

      setState(() {
        _activeQuery = query;
        _searchedStations = results;
      });
    }
    finally {
       setState(() {
        _isLoadingSearch = false;
      });
    }
  }

  void _queryStationsMore() async {

    if (_isFetchingMore || !_hasMore || _isLoadingSearch) {
      return;
    }

    setState(() {
      _isFetchingMore = true;
    });

    try {
      final stations = await RadioFavoritesService.queryStations(
        query: _activeQuery,
        sort: _sort,
        offset: _searchedStations.length,
        limit: _pageSizeLimit
      );

      if (!mounted) return;

      setState(() {
        _hasMore = stations.length >= _pageSizeLimit;
        //_favoriteStations.addAll(stations);
        _searchedStations = {
          ..._searchedStations,
          ...stations,
        }.toList();
      });
    }
    finally {
      if (mounted) {
        setState(() {
          _isFetchingMore = false;
        });
      }
    }
  }

  void _queryFavoriteStations(String query) async {

    setState(() {
      _isLoadingFavorite = true;
      _hasMoreFavorite = true;
      _favoriteStations = [];
    });
    
    try {

      final stations = await RadioFavoritesService.queryFavoriteStations(
        query: query,
        sort: _sort,
        offset: _favoriteStations.length,
        limit: _pageSizeLimit
      );


      if (!mounted) return;
      // if (query != _filter) return;

      setState(() {
        _filter = query;
        _favoriteStations = stations;
        _hasMoreFavorite = stations.length == _pageSizeLimit;
      });

    }
    finally {
      setState(() {
        _isLoadingFavorite = false;
      });
    }
  }

  void _queryFavoriteStationsMore() async {

    if (_isFetchingMoreFavorite || !_hasMoreFavorite || _isLoadingFavorite) {
      return;
    }

    setState(() {
      _isFetchingMoreFavorite = true;
    });

    try {
      final stations = await RadioFavoritesService.queryFavoriteStations(
        query: _filter,
        sort: _sort,
        offset: _favoriteStations.length,
        limit: _pageSizeLimit
      );

      if (!mounted) return;

      setState(() {
        _hasMoreFavorite = stations.length >= _pageSizeLimit;
        //_favoriteStations.addAll(stations);
        _favoriteStations = {
          ..._favoriteStations,
          ...stations,
        }.toList();
      });
    }
    catch (_) {
      
    }
    finally {
      if (mounted) {
        setState(() {
          _isFetchingMoreFavorite = false;
        });
      }
    }
  }

  void _loadTabContentOnDemand() {

    if (_tabController.index == 1 && _activeQuery.isEmpty && _searchedStations.isEmpty) {
       _queryStations('');
       return;
    }

    if (_filter != _activeQuery) {

      if (_tabController.index == 0) {

        _queryFavoriteStations(_activeQuery);
      }
      else {
        _queryStations(_filter);
      }

    }
  }

  void _scrollListener() {
    if (!_scrollController.hasClients) return;

    final position = _scrollController.position;

    if (position.pixels >= position.maxScrollExtent - 200) {

      switch (_tabController.index) {

        case 0:
        _queryFavoriteStationsMore();
        break;

        case 1:
        _queryStationsMore();
        break;
      }

      //_loadMorePaginatedData();
    }
  }

  bool _matchFilter(RadioStation station) {
    if (_filter.isEmpty) return true;

    final search = _filter.toLowerCase();
    return station.name.toLowerCase().contains(search) ||
      station.tags.toLowerCase().contains(search) ||
      station.country.toLowerCase().contains(search);
  } 

  @override
  Widget build(BuildContext context) {

    return Scaffold(
      backgroundColor: const Color(0xFF121212),
      appBar: AppBar(
        backgroundColor: const Color(0xFF161616),
        title: const Text('Radio', style: TextStyle(color: Colors.white, fontSize: 16)),
        bottom: TabBar(
          controller: _tabController,
          labelColor: Colors.blueAccent,
          unselectedLabelColor: Colors.grey,
          indicatorColor: Colors.blueAccent,
          tabs: const [
            Tab(text: 'My Favorites'),
            Tab(text: 'Search Stations')
          ],
        ),
      ),
      body: Column(
        children: [
          _buildSearchHeaderInputField(),
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                _buildStationListView(_favoriteStations, _isLoadingFavorite, _isFetchingMoreFavorite),
                _buildStationListView(_searchedStations, _isLoadingSearch, _isFetchingMore),
              ],
            ),
          ),
          // if (isRadioActive) _buildGlobalAudioControlDock(),
          
        ],
      ),
    );
  }

  Widget _buildSearchHeaderInputField() {
    return Container(
      color: const Color(0xFF161616),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: TextField(
        onChanged: _onSearchChanged,
        style: const TextStyle(color: Colors.white, fontSize: 13),
        readOnly: isLoading,
        decoration: InputDecoration(
          hintText: 'Search fields (e.g. Jazz, Rock, BBC)...',
          hintStyle: const TextStyle(color: Colors.white30, fontSize: 13),
          prefixIcon: const Icon(Icons.search, color: Colors.grey, size: 20),
          filled: true,
          fillColor: const Color(0xFF222222),
          contentPadding: EdgeInsets.zero,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(6), borderSide: BorderSide.none),
        ),
      ),
    );
  }

  Widget _buildStationListView(List<RadioStation> list, bool loading, bool fetching) {
    if (loading) return const Center(child: CircularProgressIndicator(color: Colors.blueAccent));
    if (list.isEmpty) return const Center(child: Text('No stations listed.', style: TextStyle(color: Colors.grey)));

    return ListView.builder(
      controller: _scrollController,
      itemCount: list.length + (fetching ? 1 : 0),
      padding: const EdgeInsets.symmetric(vertical: 4),
      itemBuilder: (context, index) {
        if (index == list.length) {
          return const Padding(
            padding: EdgeInsets.symmetric(vertical: 16.0),
            child: Center(
              child: SizedBox(
                width: 24,
                height: 24,
                child: CircularProgressIndicator(strokeWidth: 2))),
          );
        }

        final station = list[index];

        return StationItem(station: station, toggleFavorite: () => _toggleFavorite(station));
      },
    );
  }

  Widget _buildGlobalAudioControlDock() {
    final currentStation = _playerNotifier.activeRadioStation!;
    
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: const BoxDecoration(color: Color(0xFF1A1A1A), border: Border(top: BorderSide(color: Colors.white10, width: 0.5))),
      child: SafeArea(
        top: false,
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('Streaming Live: ${currentStation.name}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold)),
                  Text(currentStation.country!, style: const TextStyle(color: Colors.grey, fontSize: 10)),
                ],
              ),
            ),
            if (_playerNotifier.isBuffering)
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 12.0),
                child: SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.blueAccent)),
              )
            else
              IconButton(
                icon: Icon(_playerNotifier.isPlaying ? Icons.pause_circle_filled : Icons.play_circle_filled, size: 36, color: Colors.white),
                onPressed: _playerNotifier.togglePlayPause,
              ),
          ],
        ),
      ),
    );
  }

  // @override
  // Widget build(BuildContext context) {

  //   return Scaffold(
  //     backgroundColor: const Color(0xFF0A0A0A),
  //     appBar: AppBar(
  //       backgroundColor: const Color(0xFF121212),
  //       elevation: 0,
  //       title: const Text('Radio', style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold)),
  //     ),
        
  //     body: Column(
  //       children: [
  //         Center(child: Text('Not implemented'))
  //       ]
  //     )
  //   );
  // }
}
