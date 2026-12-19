// lib/features/radio/views/radio_view.dart

import 'dart:async';
import 'package:flutter/material.dart';
import '../../player/player_notifier.dart';
import '../models/radio_station.dart';
import '../services/radio_api_service.dart';
import '../services/radio_favorites_service.dart';

class RadioView extends StatefulWidget {
  const RadioView({super.key});

  @override
  State<RadioView> createState() => _RadioViewState();
}

class _RadioViewState extends State<RadioView> with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  final PlayerNotifier _playerNotifier = PlayerNotifier.instance;

  List<RadioStation> _searchedStations = [];
  List<RadioStation> _favoriteStations = [];
  
  bool _isLoadingSearch = false;
  String _activeQuery = '';
  Timer? _debounceTimer;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _loadFavoritesCache();
    _performSearch('');
    
    // Wire up global state hooks to trigger UI updates during buffering
    _playerNotifier.addListener(_onPlayerStateTick);
  }

  @override
  void dispose() {
    _playerNotifier.removeListener(_onPlayerStateTick);
    _debounceTimer?.cancel();
    _tabController.dispose();
    super.dispose();
  }

  void _onPlayerStateTick() => setState(() {});

  Future<void> _loadFavoritesCache() async {
    final list = await RadioFavoritesService.loadFavorites();
    setState(() => _favoriteStations = list);
  }

  Future<void> _toggleFavorite(RadioStation station) async {
    final isFav = _favoriteStations.any((s) => s.changeId == station.changeId);
    setState(() {
      if (isFav) {
        _favoriteStations.removeWhere((s) => s.changeId == station.changeId);
      } else {
        _favoriteStations.add(station);
      }
    });
    await RadioFavoritesService.saveFavorites(_favoriteStations);
  }

  void _onSearchChanged(String query) {
    _debounceTimer?.cancel();
    _debounceTimer = Timer(const Duration(milliseconds: 400), () {
      if (mounted) _performSearch(query);
    });
  }

  Future<void> _performSearch(String query) async {
    setState(() {
      _isLoadingSearch = true;
      _activeQuery = query;
    });
    final results = await RadioApiService.searchStations(query);
    if (mounted && _activeQuery == query) {
      setState(() {
        _searchedStations = results;
        _isLoadingSearch = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final isRadioActive = _playerNotifier.currentType == CurrentMediaType.radio && _playerNotifier.activeRadioStation != null;

    return Scaffold(
      backgroundColor: const Color(0xFF121212),
      appBar: AppBar(
        backgroundColor: const Color(0xFF161616),
        title: const Text('Global Internet Radio', style: TextStyle(color: Colors.white, fontSize: 16)),
        bottom: TabBar(
          controller: _tabController,
          labelColor: Colors.blueAccent,
          unselectedLabelColor: Colors.grey,
          indicatorColor: Colors.blueAccent,
          tabs: const [Tab(text: 'Search Stations'), Tab(text: 'My Favorites')],
        ),
      ),
      body: Column(
        children: [
          _buildSearchHeaderInputField(),
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                _buildStationListView(_searchedStations, _isLoadingSearch),
                _buildStationListView(_favoriteStations, false),
              ],
            ),
          ),
          if (isRadioActive) _buildGlobalAudioControlDock(),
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

  Widget _buildStationListView(List<RadioStation> list, bool loading) {
    if (loading) return const Center(child: CircularProgressIndicator(color: Colors.blueAccent));
    if (list.isEmpty) return const Center(child: Text('No stations listed.', style: TextStyle(color: Colors.grey)));

    return ListView.builder(
      itemCount: list.length,
      padding: const EdgeInsets.symmetric(vertical: 4),
      itemBuilder: (context, index) {
        final station = list[index];
        final isPlayingThis = _playerNotifier.currentType == CurrentMediaType.radio && 
                              _playerNotifier.activeRadioStation?.changeId == station.changeId;
        final isFav = _favoriteStations.any((s) => s.changeId == station.changeId);

        return ListTile(
          onTap: () => _playerNotifier.playRadio(station),
          leading: Container(
            width: 40, height: 40,
            decoration: BoxDecoration(color: const Color(0xFF1C1C1C), borderRadius: BorderRadius.circular(4)),
            child: Image.network(
              station.favicon,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => const Icon(Icons.radio, color: Colors.grey, size: 20),
            ),
          ),
          title: Text(
            station.name.trim(),
            maxLines: 1, overflow: TextOverflow.ellipsis,
            style: TextStyle(color: isPlayingThis ? Colors.blueAccent : Colors.white, fontSize: 13, fontWeight: FontWeight.w600),
          ),
          subtitle: Text(station.tags.isEmpty ? station.country : station.tags, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11)),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                icon: Icon(isFav ? Icons.favorite : Icons.favorite_border, color: isFav ? Colors.red : Colors.grey, size: 18),
                onPressed: () => _toggleFavorite(station),
              ),
              if (isPlayingThis) const Icon(Icons.equalizer, color: Colors.blueAccent, size: 20),
            ],
          ),
        );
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
                  Text(currentStation.country, style: const TextStyle(color: Colors.grey, fontSize: 10)),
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
}
