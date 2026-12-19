import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/network/api_client.dart';
import '../../core/network/download_notifier.dart';

import '../../shared/models/track.dart';
import '../../shared/models/album.dart';
import '../../shared/models/playlist.dart';

import '../player/player_notifier.dart';
import '../player/mini_player.dart';

import '../library/widgets/image.dart';
import '../library/widgets/playlist_cover_art.dart';

import 'models/remote_player.dart';
import 'media_collection_detail_view.dart';

class PlayerDetailView extends StatefulWidget {
  final RemotePlayer player;

  const PlayerDetailView({super.key, required this.player});

  @override
  State<PlayerDetailView> createState() => _PlayerDetailViewState();
}

class _PlayerDetailViewState extends State<PlayerDetailView> with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  final ScrollController _scrollController = ScrollController(); // Added scroll controller
  final ApiClient _apiClient = ApiClient();

  Timer? _debounceTimer; // Track typing delays
  
  // State variables for remote media inventory
  List<Track> _remoteTracks = [];
  bool _isLoadingTracks = true;
  String _networkErrorMessage = '';

  // Pagination states
  int _currentOffset = 0;
  final int _pageSizeLimit = 30;
  bool _hasMoreTracks = true;
  bool _isFetchingMore = false;

  // 2. Albums Tab State (Added)
  List<Album> _remoteAlbums = [];
  bool _isLoadingAlbums = false;
  bool _hasMoreAlbums = true;
  bool _isFetchingMoreAlbums = false;

   // 3. Playlists Tab State (Added)
  List<Playlist> _remotePlaylists = [];
  bool _isLoadingPlaylists = false;
  bool _hasMorePlaylists = true;
  bool _isFetchingMorePlaylists = false;

  bool _showUtilities = false;
  String _currentSort = 'Recent Created';
  final _searchController = TextEditingController();
  final List<String> _sortOptions = ['Recent Created', 'Rating', 'Last Played'];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _scrollController.addListener(_scrollListener); // Listen to scroll activity

    // Listen to tab switches to load data on demand
    _tabController.addListener(() {
      if (!_tabController.indexIsChanging) {
        _loadTabContentOnDemand();
      }
    });
    
    // Configure the network client target and fetch live data
    _apiClient.updateTargetInstance(widget.player.host, widget.player.port);
    _loadRemoteTracksData();
  }

  void _scrollListener() {
    // Trigger when user is within 200 pixels of the bottom
    if (_scrollController.position.pixels >= _scrollController.position.maxScrollExtent - 200) {
      // Divert scroll bottom trigger based on active layout panel view
      switch (_tabController.index) {
        case 0: _loadMoreTracksData(); break;
        case 1: _loadMoreAlbumsData(); break;
        case 2: _loadMorePlaylistsData(); break;
      }
    }
  }

  void _loadTabContentOnDemand() {
    if (_tabController.index == 1 && _remoteAlbums.isEmpty && !_isLoadingAlbums) {
      _loadRemoteAlbumsData();
    } else if (_tabController.index == 2 && _remotePlaylists.isEmpty && !_isLoadingPlaylists) {
      _loadRemotePlaylistsData();
    }
  }

  Future<void> _loadRemoteTracksData() async {
    setState(() {
      _isLoadingTracks = true;
      _networkErrorMessage = '';
      _currentOffset = 0;
      _hasMoreTracks = true;
    });

    try {
      final currentSearchQuery = _searchController.text.trim();

      // Pass page 1 to your API client
      final tracks = await _apiClient.fetchTracks(
        offset: _currentOffset,
        limit: _pageSizeLimit,
        query: currentSearchQuery,);

      if (mounted) {
        setState(() {
          _remoteTracks = tracks;
          _isLoadingTracks = false;
          if (tracks.length < _pageSizeLimit) {
            _hasMoreTracks = false;
          }
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _networkErrorMessage = 'Failed to connect to desktop player library.';
          _isLoadingTracks = false;
        });
      }
    }
  }

  Future<void> _loadMoreTracksData() async {
    // Block if already loading, or if no more data is available
    if (_isFetchingMore || !_hasMoreTracks || _isLoadingTracks) return;

    setState(() {
      _isFetchingMore = true;
    });

    try {
      final nextOffset = _remoteTracks.length;
      final currentSearchQuery = _searchController.text.trim();

      final nextTracks = await _apiClient.fetchTracks(
        offset: nextOffset,
        limit: _pageSizeLimit,
        query: currentSearchQuery,
      );

      if (mounted) {
        setState(() {
          _isFetchingMore = false;
          if (nextTracks.isEmpty) {
            _hasMoreTracks = false; // Stop future API requests
          } else {
            _currentOffset = nextOffset;
            _remoteTracks.addAll(nextTracks); // Append new data

            if (nextTracks.length < _pageSizeLimit) {
              _hasMoreTracks = false;
            }
          }
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isFetchingMore = false;
          // Soft fail: don't wipe existing tracks, just log or show a snackbar
        });
      }
    }
  }

    // ALBUMLOGIC: Initial fetch
  Future<void> _loadRemoteAlbumsData() async {
    setState(() { _isLoadingAlbums = true; _hasMoreAlbums = true; });
    try {
      final albums = await _apiClient.fetchAlbums(offset: 0, limit: _pageSizeLimit);
      if (mounted) {
        setState(() {
          _remoteAlbums = albums;
          _isLoadingAlbums = false;
          if (albums.length < _pageSizeLimit) _hasMoreAlbums = false;
        });
      }
    } catch (_) {
      setState(() { _isLoadingAlbums = false; });
    }
  }

  // ALBUMLOGIC: Pagination fetch
  Future<void> _loadMoreAlbumsData() async {
    if (_isFetchingMoreAlbums || !_hasMoreAlbums || _isLoadingAlbums) return;
    setState(() { _isFetchingMoreAlbums = true; });
    try {
      final nextAlbums = await _apiClient.fetchAlbums(offset: _remoteAlbums.length, limit: _pageSizeLimit);
      if (mounted) {
        setState(() {
          _isFetchingMoreAlbums = false;
          if (nextAlbums.isEmpty) {
            _hasMoreAlbums = false;
          } else {
            _remoteAlbums.addAll(nextAlbums);
            if (nextAlbums.length < _pageSizeLimit) _hasMoreAlbums = false;
          }
        });
      }
    } catch (_) { setState(() { _isFetchingMoreAlbums = false; }); }
  }

  // PLAYLISTLOGIC: Initial fetch
  Future<void> _loadRemotePlaylistsData() async {
    setState(() { _isLoadingPlaylists = true; _hasMorePlaylists = true; });
    try {
      final playlists = await _apiClient.fetchPlaylists(offset: 0, limit: _pageSizeLimit);
      if (mounted) {
        setState(() {
          _remotePlaylists = playlists;
          _isLoadingPlaylists = false;
          if (playlists.length < _pageSizeLimit) _hasMorePlaylists = false;
        });
      }
    } catch (_) { setState(() { _isLoadingPlaylists = false; }); }
  }

  // PLAYLISTLOGIC: Pagination fetch
  Future<void> _loadMorePlaylistsData() async {
    if (_isFetchingMorePlaylists || !_hasMorePlaylists || _isLoadingPlaylists) return;
    setState(() { _isFetchingMorePlaylists = true; });
    try {
      final nextPlaylists = await _apiClient.fetchPlaylists(offset: _remotePlaylists.length, limit: _pageSizeLimit);
      if (mounted) {
        setState(() {
          _isFetchingMorePlaylists = false;
          if (nextPlaylists.isEmpty) {
            _hasMorePlaylists = false;
          } else {
            _remotePlaylists.addAll(nextPlaylists);
            if (nextPlaylists.length < _pageSizeLimit) _hasMorePlaylists = false;
          }
        });
      }
    } catch (_) { setState(() { _isFetchingMorePlaylists = false; }); }
  }


  @override
  void dispose() {
    _debounceTimer?.cancel(); 
    _tabController.dispose();
    _scrollController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Apply filtering query filters on our array list
    final filteredTracks = _remoteTracks.where((track) {
      final query = _searchController.text.toLowerCase().trim();
      if (query.isEmpty) return true;
      return track.title.toLowerCase().contains(query) || 
             track.artist.toLowerCase().contains(query);
    }).toList();

    return Scaffold(
      backgroundColor: const Color(0xFF0A0A0A),
      appBar: AppBar(
        backgroundColor: const Color(0xFF121212),
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(widget.player.name, style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold)),
            Text('${widget.player.host}:${widget.player.port}', style: const TextStyle(color: Colors.grey, fontSize: 11, fontFamily: 'monospace')),
          ],
        ),
      ),
      body: SafeArea(
        child: Column(
          children: [
            // TOP TAB SELECTION BAR + CONTROLS EXTENSION LINK BUTTON
            Material(
              color: const Color(0xFF121212),
              child: Row(
                children: [
                  Expanded(
                    child: TabBar(
                      controller: _tabController,
                      indicatorColor: Colors.blueAccent,
                      labelColor: Colors.blueAccent,
                      unselectedLabelColor: Colors.grey,
                      tabs: const [Tab(text: 'Tracks'), Tab(text: 'Albums'), Tab(text: 'Playlists')],
                    ),
                  ),
                  IconButton(
                    icon: Icon(_showUtilities ? Icons.tune_rounded : Icons.search_rounded),
                    color: _showUtilities ? Colors.blueAccent : Colors.grey,
                    onPressed: () => setState(() => _showUtilities = !_showUtilities),
                  ),
                ],
              ),
            ),

            // EXPANDABLE UTILITY PANEL COUPLING INPUT AND FILTER CRITERIA
            AnimatedSize(
              duration: const Duration(milliseconds: 200),
              curve: Curves.fastOutSlowIn,
              child: Container(
                color: const Color(0xFF121212),
                child: _showUtilities
                    ? Padding(
                        padding: const EdgeInsets.fromLTRB(16.0, 4.0, 16.0, 16.0),
                        child: Column(
                          children: [
                            const Divider(color: Color(0xFF222222), height: 1),
                            const SizedBox(height: 12),
                            TextField(
                              controller: _searchController,
                              style: const TextStyle(color: Colors.white, fontSize: 14),
                              decoration: InputDecoration(
                                hintText: 'Search remote tracks library...',
                                hintStyle: const TextStyle(color: Colors.grey, fontSize: 13),
                                prefixIcon: const Icon(Icons.search_rounded, color: Colors.grey, size: 20),
                                filled: true,
                                fillColor: const Color(0xFF1A1A1A),
                                border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide.none),
                              ),
                              onChanged: (value) {
                                // Cancel previous timer if user keeps typing
                                if (_debounceTimer?.isActive ?? false) _debounceTimer!.cancel();
                                
                                // Wait 500 milliseconds after last keystroke to run query
                                _debounceTimer = Timer(const Duration(milliseconds: 500), () {
                                  _loadRemoteTracksData();
                                });
                              }, // Refresh local filtered listings view instantly
                            ),
                            const SizedBox(height: 12),
                            Row(
                              children: [
                                const Text('Sort by:', style: TextStyle(color: Colors.grey, fontSize: 12)),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: SizedBox(
                                    height: 32,
                                    child: ListView(
                                      scrollDirection: Axis.horizontal,
                                      children: _sortOptions.map((option) {
                                        final isSelected = _currentSort == option;
                                        return Padding(
                                          padding: const EdgeInsets.only(right: 6.0),
                                          child: ChoiceChip(
                                            label: Text(option),
                                            selected: isSelected,
                                            onSelected: (_) => setState(() => _currentSort = option),
                                          ),
                                        );
                                      }).toList(),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      )
                    : const SizedBox.shrink(),
              ),
            ),

            // TAB PAGE VIEW DISPLAY CONFIGURATIONS
            Expanded(
              child: TabBarView(
                controller: _tabController,
                children: [
                  _buildRemoteTracksList(filteredTracks),
                  _buildAlbumsGrid(),     // Updated
                  _buildPlaylistsGrid(),  // Updated
                  // const Center(child: Text('Remote Albums', style: TextStyle(color: Colors.grey))),
                  // const Center(child: Text('Remote Playlists', style: TextStyle(color: Colors.grey))),
                ],
              ),
            ),
          ],
        ),
      ),

      bottomNavigationBar: const SafeArea(
        top: false,
        child: MiniPlayer(),
      ),
    );
  }

  Widget _buildRemoteTracksList(List<Track> tracksList) {
    if (_isLoadingTracks) {
      return const Center(child: CircularProgressIndicator(strokeWidth: 2, color: Colors.blueAccent));
    }

    if (_networkErrorMessage.isNotEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.cloud_off_rounded, size: 48, color: Colors.grey),
            const SizedBox(height: 12),
            Text(_networkErrorMessage, style: const TextStyle(color: Colors.grey)),
            const SizedBox(height: 16),
            ElevatedButton(onPressed: _loadRemoteTracksData, child: const Text('Retry Connection')),
          ],
        ),
      );
    }

    if (tracksList.isEmpty) {
      return const Center(child: Text('No tracks found matching your criteria.', style: TextStyle(color: Colors.grey)));
    }

    return ListView.builder(
      //padding: const EdgeInsets.symmetric(vertical: 8),
      controller: _scrollController, // Binding scroll tracking here
      itemCount: tracksList.length + (_isFetchingMore ? 1 : 0),
      itemBuilder: (context, index) {
        // If we reached the structural placeholder index, show the fetching spinner
        if (index == tracksList.length) {
          return const Padding(
            padding: EdgeInsets.symmetric(vertical: 16.0),
            child: Center(
              child: SizedBox(
                width: 24,
                height: 24,
                child: CircularProgressIndicator(strokeWidth: 2, color: Colors.blueAccent),
              ),
            ),
          );
        }

        final track = tracksList[index];

        return ListTile(
          leading: ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: loadRemoteThumbImage(48, track.thumbPath, trackIconImage)
          ),
          title: Text(track.title, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w500)),
          // subtitle: Text(track.artist, style: const TextStyle(color: Colors.grey, fontSize: 13)),
          // trailing: Text('$minutes:$seconds', style: const TextStyle(color: Colors.grey, fontSize: 12, fontFamily: 'monospace')),

          subtitle: Text(track.artist, style: const TextStyle(color: Colors.grey, fontSize: 12)),
          trailing: ValueListenableBuilder<Map<int, DownloadState>>(
            valueListenable: DownloadNotifier.instance,
            builder: (context, downloadStates, _) {
              final state = downloadStates[track.id];

              if (state?.status == DownloadStatus.downloading) {
                return SizedBox(
                  width: 24,
                  height: 24,
                  child: CircularProgressIndicator(
                    value: state!.progress, // Shows an accurate filling progress ring
                    strokeWidth: 2,
                    color: Colors.blueAccent,
                  ),
                );
              } else if (state?.status == DownloadStatus.downloaded) {
                return const Icon(Icons.check_circle_rounded, color: Colors.green, size: 22);
              } else {
                return IconButton(
                  icon: const Icon(Icons.download_for_offline_outlined, color: Colors.grey, size: 22),
                  onPressed: () => DownloadNotifier.instance.downloadTrack(track),
                );
              }
            },
          ),

          // onTap: () {
          //   final baseUrl = 'http://${widget.player.host}:${widget.player.port}';
          //   PlayerNotifier.instance.playTrack(track, baseUrl);
          // }
          onTap: () {
            // Get your current host base URL
            
            // Route through the new conditional tap logic
            PlayerNotifier.instance.handleTrackTap(track);

            // Optional: Show a snackbar message if the track was added to the queue
            if (PlayerNotifier.instance.value.isQueueModeEnabled) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text('"${track.title}" added to queue'),
                  duration: const Duration(seconds: 2),
                ),
              );
            }
          },
        );
      }
    );
  }

  Widget _buildAlbumsGrid() {
    if (_isLoadingAlbums) {
      return const Center(child: CircularProgressIndicator(strokeWidth: 2, color: Colors.blueAccent));
    }
    if (_remoteAlbums.isEmpty) {
      return const Center(child: Text('No albums found', style: TextStyle(color: Colors.grey)));
    }

    return GridView.builder(
      controller: _scrollController, // Shares scroll monitoring
      // padding: const EdgeInsets.all(16),
      // gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
      //   crossAxisCount: 2,
      //   crossAxisSpacing: 16,
      //   mainAxisSpacing: 16,
      //   childAspectRatio: 0.75,
      // ),

      padding: const EdgeInsets.all(12),
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 200,       // Automatically scales column count on wide screens
        crossAxisSpacing: 12,
        mainAxisSpacing: 12,
        mainAxisExtent: 220,           // FIXED height constraint enforces structural limits
      ),
      itemCount: _remoteAlbums.length + (_isFetchingMoreAlbums ? 2 : 0),
      itemBuilder: (context, index) {
        if (index >= _remoteAlbums.length) {
          return const Center(child: CircularProgressIndicator(strokeWidth: 2));
        }

        final album = _remoteAlbums[index];
        final hasCover = album.coverPath != null && album.coverPath!.isNotEmpty;

        return InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: () async {
            // TAP CARD FACE: Fetch silently and dump into playback queue array
            try {
              final tracks = await _apiClient.fetchAlbumTracks(album.id);
              PlayerNotifier.instance.appendTracksToQueue(tracks);
              ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Queued "${album.name}"')));
            } catch (_) {}
          },
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Stack(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: Container(
                        width: double.infinity,
                        color: const Color(0xFF161616),
                        child: hasCover
                            ? Image.network(album.coverPath!, fit: BoxFit.cover)
                            : const Icon(Icons.album_rounded, size: 48, color: Colors.blueAccent),
                      ),
                    ),
                    // EXPLICT DETAIL BUTTON: Floating on card corner layout
                    Positioned(
                      top: 4,
                      right: 4,
                      child: CircleAvatar(
                        radius: 14,
                        backgroundColor: Colors.black54,
                        child: IconButton(
                          padding: EdgeInsets.zero,
                          icon: const Icon(Icons.more_horiz_rounded, size: 16, color: Colors.white),
                          onPressed: () {
                            Navigator.of(context).push(MaterialPageRoute(
                              builder: (context) => MediaCollectionDetailView(
                                collection: album,
                                player: widget.player,
                              ),
                            ));
                          },
                        ),
                      ),
                    )
                  ],
                ),
              ),
              const SizedBox(height: 6),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(album.name, style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold), maxLines: 1, overflow: TextOverflow.ellipsis),
                    Text('${album.trackCount} Tracks', style: const TextStyle(color: Colors.grey, fontSize: 11)),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    
    );
  }

  Widget _buildPlaylistsGrid() {
    if (_isLoadingPlaylists) {
      return const Center(child: CircularProgressIndicator(strokeWidth: 2, color: Colors.blueAccent));
    }
    if (_remotePlaylists.isEmpty) {
      return const Center(child: Text('No playlists found', style: TextStyle(color: Colors.grey)));
    }

    return GridView.builder(
      controller: _scrollController,
      // padding: const EdgeInsets.all(16),
      // gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
      //   crossAxisCount: 2,
      //   crossAxisSpacing: 16,
      //   mainAxisSpacing: 16,
      //   childAspectRatio: 0.8,
      // ),
      padding: const EdgeInsets.all(12),
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 200,
        crossAxisSpacing: 12,
        mainAxisSpacing: 12,
        mainAxisExtent: 200,           // Slightly shorter since playlists have one line of text
      ),
      itemCount: _remotePlaylists.length + (_isFetchingMorePlaylists ? 2 : 0),
      itemBuilder: (context, index) {
        if (index >= _remotePlaylists.length) {
          return const Center(child: CircularProgressIndicator(strokeWidth: 2));
        }

        final playlist = _remotePlaylists[index];

        return InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: () async {
            // TAP CARD FACE: Fetch and add playlist tracks to queue
            try {
              final tracks = await _apiClient.fetchPlaylistTracks(playlist.id);
              PlayerNotifier.instance.appendTracksToQueue(tracks);
              ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Queued "${playlist.name}"')));
            } catch (_) {}
          },
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Stack(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: Container(
                        width: double.infinity,
                        color: const Color(0xFF161616),
                        child: PlaylistCoverArt(paths: playlist.coverPath),
                      ),
                    ),
                    // EXPLICIT DETAIL BUTTON
                    Positioned(
                      top: 4,
                      right: 4,
                      child: CircleAvatar(
                        radius: 14,
                        backgroundColor: Colors.black54,
                        child: IconButton(
                          padding: EdgeInsets.zero,
                          icon: const Icon(Icons.more_horiz_rounded, size: 16, color: Colors.white),
                          onPressed: () {
                            Navigator.of(context).push(MaterialPageRoute(
                              builder: (context) => MediaCollectionDetailView(
                                collection: playlist,
                                player: widget.player,
                              ),
                            ));
                          },
                        ),
                      ),
                    )
                  ],
                ),
              ),
              const SizedBox(height: 6),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(playlist.name, style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold), maxLines: 1, overflow: TextOverflow.ellipsis),
                    Text('${playlist.trackCount} Tracks', style: const TextStyle(color: Colors.grey, fontSize: 11)),
                  ],
                ),
              ),
            ],
          ),
        );

      },
    );
  }


}
    
Widget trackIconImage() {
  return Container(
    width: 48,
    height: 48,
    color: const Color(0xFF1E1E1E),
    child: const Icon(Icons.music_note_rounded, color: Colors.blueAccent),
  );
}
