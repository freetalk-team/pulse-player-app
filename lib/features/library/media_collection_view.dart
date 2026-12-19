// lib/features/remote/media_collection_detail_view.dart
import 'package:flutter/material.dart';

import '../../core/network/api_client.dart';
import '../../core/network/download_manager.dart';
import '../../core/database/local_database.dart';
import '../../core/audio/player_notifier.dart';

import '../../shared/models/track.dart';
import '../../shared/models/collection.dart';
import '../../shared/models/album.dart';
import '../../shared/models/remote_player.dart';

import '../player/mini_player.dart';


class MediaCollectionView extends StatefulWidget {
  final Collection collection;
  final RemotePlayer ?player;

  const MediaCollectionView({
    super.key,
    required this.collection,
    this.player,
  });

  @override
  State<MediaCollectionView> createState() => _MediaCollectionViewState();
}

class _MediaCollectionViewState extends State<MediaCollectionView> {
  final ApiClient _apiClient = ApiClient();
  final ScrollController _scrollController = ScrollController(); // Added scroll controller
  List<Track> _tracks = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();

    final player = widget.player;

    if (player != null) {
      _apiClient.updateTargetInstance(player.host, player.port);
    }
    
    _fetchTracks();
  }

  @override
  void dispose() {
    _scrollController.dispose(); // Clean up controller resources
    super.dispose();
  }

  Future<void> _fetchTracks() async {
    final player = widget.player;

    try {
      final tracks = player != null
          ? await _fetchRemoteTracks()
          : await _fetchLocalTracks();

      if (mounted) {
        setState(() {
          _tracks = tracks;
          _isLoading = false;
        });

        // Trigger the scroll animation after the framework finishes drawing the list rows
        WidgetsBinding.instance.addPostFrameCallback((_) {
          _scrollToCurrentTrack();
        });
      }
    } catch (_) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<List<Track>> _fetchRemoteTracks() async {
    final bool isAlbum = widget.collection is Album;
    final int id = widget.collection.id;

    return isAlbum
          ? await _apiClient.fetchAlbumTracks(id)
          : await _apiClient.fetchPlaylistTracks(id);
  }

  Future<List<Track>> _fetchLocalTracks() async {
    final bool isAlbum = widget.collection is Album;
    final int id = widget.collection.id;
    final db = Database.instance;

    return isAlbum
          ? await db.getTracksForAlbum(id) 
          : await db.getTracksForPlaylist(id);
  }

  void _scrollToCurrentTrack() {
    if (_tracks.isEmpty || !_scrollController.hasClients) return;

    final currentTrackId = PlayerNotifier.instance.value.currentTrack?.id;
    if (currentTrackId == null) return;

    // Find if the currently playing track exists in this specific collection list
    final int targetIndex = _tracks.indexWhere((track) => track.id == currentTrackId);
    if (targetIndex == -1) return;

    // Approximate height for a dense ListTile (dense: true is usually around 48-52 logical pixels)
    const double itemHeight = 48.0;
    final double targetOffset = targetIndex * itemHeight;

    // Verify we aren't trying to scroll past the physical maximum list depth boundary
    final double maxScroll = _scrollController.position.maxScrollExtent;
    final double finalScrollOffset = targetOffset.clamp(0.0, maxScroll);

    _scrollController.animateTo(
      finalScrollOffset,
      duration: const Duration(milliseconds: 500),
      curve: Curves.easeInOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    final player = widget.player;
    final isAlbum = widget.collection is Album;
    
    return Scaffold(
      backgroundColor: const Color(0xFF0A0A0A),
      appBar: AppBar(
        backgroundColor: const Color(0xFF121212),
        elevation: 0,
        title: Text(widget.collection.name, style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold)),
        actions: [
          if (player != null)
            // 1. NEW: EXPLICIT DOWNLOAD ALL COLLECTION TRACKS TRIGGER BUTTON
            IconButton(
              icon: const Icon(Icons.download_rounded, color: Colors.white),
              tooltip: 'Download all',
              onPressed: _tracks.isEmpty
                  ? null
                  : () {
                      DownloadManager.instance.downloadCollection(_tracks);
                      
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Downloading collection in background...')),
                      );
                    },
            ),
          IconButton(
            icon: const Icon(Icons.playlist_add_rounded, color: Colors.blueAccent),
            tooltip: 'Queue All',
            onPressed: _tracks.isEmpty
                ? null
                : () {
                    PlayerNotifier.instance.playTracks(_tracks);
                  },
          )
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(strokeWidth: 2, color: Colors.blueAccent))
          : _tracks.isEmpty
              ? const Center(child: Text('No tracks inside this collection', style: TextStyle(color: Colors.grey)))
              : ValueListenableBuilder<PlayerPlaybackState>(
                  valueListenable: PlayerNotifier.instance,
                  builder: (context, playerState, child) {
                    return ListView.builder(
                      controller: _scrollController, // Bound the controller here
                      itemCount: _tracks.length,
                      itemBuilder: (context, index) {
                        final track = _tracks[index];
                        final bool isCurrentTrack = playerState.currentTrack?.id == track.id;

                        return Material(
                          color: Colors.transparent,
                          child: ListTile(
                            dense: true,
                            leading: SizedBox(
                              width: 24,
                              height: 24,
                              //alignment: Alignment.center,
                              child: isCurrentTrack
                                  ? const Icon(Icons.volume_up_rounded, color: Colors.blueAccent, size: 16)
                                  : Text('${index + 1}', style: const TextStyle(color: Colors.grey, fontSize: 12)),
                            ),
                            title: Text(
                              track.title, 
                              style: TextStyle(
                                color: isCurrentTrack ? Colors.blueAccent : Colors.white, 
                                fontSize: 13,
                                fontWeight: isCurrentTrack ? FontWeight.bold : FontWeight.normal,
                              ),
                            ),
                            subtitle: Text(
                              track.artist, 
                              style: TextStyle(
                                color: isCurrentTrack ? Colors.blueAccent.withOpacity(0.7) : Colors.grey, 
                                fontSize: 11,
                              ),
                            ),
                            onTap: () {
                              PlayerNotifier.instance.playTrack(track);
                            },
                          ),
                        );
                      },
                    );
                  },
                ),
      bottomNavigationBar: const SafeArea(top: false, child: MiniPlayer()),
    );
  }
}
