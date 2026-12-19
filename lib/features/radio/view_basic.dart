// lib/features/radio/views/radio_view.dart

import 'dart:async';
import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';

import '../models/radio_station.dart';
import '../services/radio_api_service.dart';

class RadioView extends StatefulWidget {
  const RadioView({super.key});

  @override
  State<RadioView> createState() => _RadioViewState();
}

class _RadioViewState extends State<RadioView> {
  // Audio playback core controller engine
  late final AudioPlayer _audioPlayer;
  
  List<RadioStation> _stations = [];
  RadioStation? _currentStation;
  
  bool _isLoadingStations = false;
  String _activeQuery = '';
  Timer? _debounceTimer;

  @override
  void initState() {
    super.initState();
    _audioPlayer = AudioPlayer();
    _performSearch(''); // Trigger initial popular load items
  }

  @override
  void dispose() {
    _debounceTimer?.cancel();
    _audioPlayer.dispose(); // CRITICAL: Frees up OS audio hardware layers
    super.dispose();
  }

  // Perform search queries with 500ms keystroke debouncing
  void _onSearchChanged(String query) {
    _debounceTimer?.cancel();
    _debounceTimer = Timer(const Duration(milliseconds: 500), () {
      if (mounted) _performSearch(query);
    });
  }

  Future<void> _performSearch(String query) async {
    setState(() {
      _isLoadingStations = true;
      _activeQuery = query;
    });

    final results = await RadioApiService.searchStations(query);

    if (mounted && _activeQuery == query) {
      setState(() {
        _stations = results;
        _isLoadingStations = false;
      });
    }
  }

  // Stream connecting management block
  Future<void> _playStation(RadioStation station) async {
    try {
      setState(() => _currentStation = station);
      
      // Stop current playback, set URL resource, and prime player buffer channels
      await _audioPlayer.stop();
      await _audioPlayer.setUrl(station.url);
      _audioPlayer.play();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not stream station: ${station.name}')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF121212),
      appBar: AppBar(
        backgroundColor: const Color(0xFF161616),
        title: const Text('Online Radio Live', style: TextStyle(color: Colors.white, fontSize: 18)),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(60),
          child: Padding(
            padding: const EdgeInsets.only(left: 12, right: 12, bottom: 10),
            child: TextField(
              onChanged: _onSearchChanged,
              style: const TextStyle(color: Colors.white, fontSize: 14),
              decoration: InputDecoration(
                hintText: 'Search by name, tags, or genres...',
                hintStyle: const TextStyle(color: Colors.grey, fontSize: 14),
                prefixIcon: const Icon(Icons.search_rounded, color: Colors.grey),
                filled: true,
                fillColor: const Color(0xFF222222),
                contentPadding: EdgeInsets.zero,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide.none),
              ),
            ),
          ),
        ),
      ),
      body: Column(
        children: [
          Expanded(child: _buildStationContentTree()),
          if (_currentStation != null) _buildMiniPlaybackControlDock(),
        ],
      ),
    );
  }

  Widget _buildStationContentTree() {
    if (_isLoadingStations) {
      return const Center(child: CircularProgressIndicator(color: Colors.blueAccent));
    }
    if (_stations.isEmpty) {
      return const Center(child: Text('No stations found.', style: TextStyle(color: Colors.grey)));
    }

    return ListView.builder(
      itemCount: _stations.length,
      padding: const EdgeInsets.symmetric(vertical: 8),
      itemBuilder: (context, index) {
        final station = _stations[index];
        final isSelected = _currentStation?.changeId == station.changeId;

        return ListTile(
          onTap: () => _playStation(station),
          leading: ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: Container(
              width: 44,
              height: 44,
              color: const Color(0xFF1E1E1E),
              child: Image.network(
                station.favicon,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => const Icon(Icons.radio_rounded, color: Colors.blueAccent, size: 24),
              ),
            ),
          ),
          title: Text(
            station.name.trim(),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: isSelected ? Colors.blueAccent : Colors.white, fontSize: 14, fontWeight: FontWeight.w640),
          ),
          subtitle: Text(
            station.tags.isEmpty ? station.country : station.tags.replaceAll(',', ', '),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: Colors.grey, fontSize: 11),
          ),
          trailing: isSelected 
              ? const Icon(Icons.volume_up_rounded, color: Colors.blueAccent)
              : Text('${station.votes} votes', style: const TextStyle(color: Colors.white24, fontSize: 10)),
        );
      },
    );
  }

  // Floating bottom media playback sheet overlay
  Widget _buildMiniPlaybackControlDock() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: const BoxDecoration(
        color: Color(0xFF1A1A1A),
        border: Border(top: BorderSide(color: Colors.white10, width: 0.5)),
      ),
      child: SafeArea(
        top: false,
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Live: ${_currentStation!.name}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold),
                  ),
                  Text(
                    _currentStation!.country,
                    style: const TextStyle(color: Colors.grey, fontSize: 11),
                  ),
                ],
              ),
            ),
            // Stream state management buttons mapped cleanly to system channels
            StreamBuilder<PlayerState>(
              stream: _audioPlayer.playerStateStream,
              builder: (context, snapshot) {
                final playerState = snapshot.data;
                final processingState = playerState?.processingState;
                final playing = playerState?.playing;

                if (processingState == ProcessingState.loading || processingState == ProcessingState.buffering) {
                  return const Padding(
                    padding: EdgeInsets.all(12.0),
                    child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)),
                  );
                }

                if (playing == true) {
                  return IconButton(
                    icon: const Icon(Icons.pause_circle_filled_rounded, size: 40, color: Colors.white),
                    onPressed: _audioPlayer.pause,
                  );
                }
                return IconButton(
                  icon: const Icon(Icons.play_circle_filled_rounded, size: 40, color: Colors.white),
                  onPressed: _audioPlayer.play,
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
