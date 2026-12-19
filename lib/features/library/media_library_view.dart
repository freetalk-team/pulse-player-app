import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/database/local_database.dart';
import '../../core/network/api_client.dart';
import '../../core/network/download_manager.dart';
import '../../core/network/download_state.dart';
import '../../core/audio/player_notifier.dart';

import '../../shared/models/track.dart';
import '../../shared/models/collection.dart';
import '../../shared/models/album.dart';
import '../../shared/models/playlist.dart';
import '../../shared/models/remote_player.dart';

import 'media_collection_view.dart';
import 'widgets/track_item.dart';
import 'widgets/album_card.dart';
import 'widgets/playlist_card.dart';
import 'widgets/search.dart';

enum LibrarySource { remote, local }

class MediaLibraryView extends StatefulWidget {
  final LibrarySource source;
  final RemotePlayer? player; // Optional: only needed if source is remote

  const MediaLibraryView({
    super.key,
    required this.source,
    this.player,
  }) : assert(source == LibrarySource.local || player != null, "Remote source requires a player object");

  @override
  State<MediaLibraryView> createState() => _MediaLibraryViewState();
}

class _MediaLibraryViewState extends State<MediaLibraryView> with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  final ScrollController _scrollController = ScrollController();
  final ApiClient _apiClient = ApiClient();

  final int _pageSizeLimit = 20;

  // Inventory Arrays
  List<Track> _tracks = [];
  List<Album>? _albums;       // Change dynamic to Album model if explicitly typed
  List<Playlist>? _playlists;    // Change dynamic to Playlist model if explicitly typed

  // Loading Utilities
  bool _isLoading = true;
  bool _isFetchingMore = false;
  bool _hasMore = true;
  String _networkErrorMessage = '';

  bool _showUtilities = false;

  String _currentSort = 'rating';
  String _query = '';

  // Library Summary Metrics State Flags
  int _tracksCount = 0;
  int _albumsCount = 0;
  int _playlistsCount = 0;

  // Cache to store the last known download snapshot
  Map<DownloadKey, DownloadTask> _previousTasks = {};

  @override
  void initState() {
    super.initState();

    _tabController = TabController(length: 3, vsync: this);
    _scrollController.addListener(_scrollListener);

    // Desktop crach with single scrollController
    // _tracksScrollController = ScrollController();
    // _albumsScrollController = ScrollController();
    // _playlistsScrollController = ScrollController();

    _tabController.addListener(() {
      if (!_tabController.indexIsChanging) {
        _loadTabContentOnDemand();
      }
    });

    if (widget.source == LibrarySource.remote && widget.player != null) {
      _apiClient.updateTargetInstance(widget.player!.host, widget.player!.port);
    }

    // DownloadNotifier.instance.addListener(_onDownloadNotifierChanged);
    DownloadManager.instance.addListener(_onDownloadNotifierChanged);

    _loadInitialData();
  }

  @override
  void dispose() {
    // DownloadNotifier.instance.removeListener(_onDownloadNotifierChanged);
    DownloadManager.instance.removeListener(_onDownloadNotifierChanged);

    _tabController.dispose();
    _scrollController.dispose();

    super.dispose();
  }

  void _scrollListener() {
    if (_scrollController.position.pixels >= _scrollController.position.maxScrollExtent - 200) {
      _loadMorePaginatedData();
    }
  }

  // Router for initial content retrieval
  Future<void> _loadInitialData() async {
    setState(() {
      _isLoading = true;
      _networkErrorMessage = '';
      _hasMore = true;
    });

    try {

      if (widget.source == LibrarySource.local) {
        // LOCAL MODE: Use FTS SQLite engine matching search input parameters
        final tracks = await Database.instance.query(Track.model(),
          query: _query,
          sort: _currentSort,
          offset: 0,
          limit: _pageSizeLimit
        );

        // final albums = await Database.instance.getLocalAlbums();
        // final playlists = await Database.instance.getLocalPlaylists();

        // Fetch structural counter inventory metrics for the dashboard summary
        final counts = await Database.instance.getLibraryCounts();

        if (mounted) {
          setState(() {
            _tracks = tracks;
            _tracksCount = counts['tracks'] ?? 0;
            _albumsCount = counts['albums'] ?? 0;
            _playlistsCount = counts['playlists'] ?? 0;
            _isLoading = false;

            if (_tabController.index == 0) _hasMore = !(tracks.length < _pageSizeLimit);
          });
        }
      } else {
        // REMOTE MODE: Hit active desktop API endpoint parameters
        final remoteData = await _apiClient.fetchTracks(offset: 0, limit: _pageSizeLimit, query: _query, sort: _currentSort);
        if (mounted) {
          setState(() {
            _tracks = remoteData;
            _isLoading = false;
            if (remoteData.length < _pageSizeLimit) _hasMore = false;
          });
        }
      }
    } catch (e) {
      print('Failed to load library: $e');

      if (mounted) setState(() { _isLoading = false; _networkErrorMessage = 'Library execution failed.'; });
    }
  }

  // Router for fetching subsequent rows on scroll
  Future<void> _loadMorePaginatedData() async {
    if (_isFetchingMore || !_hasMore || _isLoading) {
      return;
    }

    // print('Loading more tracks ...');

    setState(() {
      _isFetchingMore = true;
    });

    try {

      switch (_tabController.index) {

        case 0:
        await _loadMoreTracks();
        break;

        case 1:
        await _loadMoreAlbums();
        break;

        case 2:
        await _loadMorePlaylists();
        break;
      }

    } catch (e) {
      debugPrint('Failed to fetch: ${e.toString()}');

      setState(() { 
        _isFetchingMore = false; 
      }); 
    }
  }

  Future<void> _loadMoreTracks() async {
    final nextData = await _fetchTracks();

    // debugPrint('[LIBRARY VIEW] load tracks: tracks=${nextData.length}, more=${nextData.length < _pageSizeLimit}');

    if (mounted) {
      setState(() {
        _isFetchingMore = false;
        if (nextData.isEmpty) {
          _hasMore = false;
        } else {
          _tracks.addAll(nextData);
          if (nextData.length < _pageSizeLimit) _hasMore = false;
        }
      });
    }
  }

  Future<void> _loadMoreAlbums() async {
    final nextData = await _fetchAlbums();

    if (mounted) {
      setState(() {
        _isFetchingMore = false;
        if (nextData.isEmpty) {
          _hasMore = false;
        } else {
          if (_albums == null) {
            _albums = nextData;
          }
          else {
            _albums!.addAll(nextData);
          }
          if (nextData.length < _pageSizeLimit) _hasMore = false;
        }
      });
    }
  }

  Future<void> _loadMorePlaylists() async {
    final nextData = await _fetchPlaylists();

    if (mounted) {
      setState(() {
        _isFetchingMore = false;
        if (nextData.isEmpty) {
          _hasMore = false;
        } else {
          if (_playlists == null) {
            _playlists = nextData;
          }
          else {
            _playlists!.addAll(nextData);
          }
          if (nextData.length < _pageSizeLimit) _hasMore = false;
        }
      });
    }
  }

  Future<List<Track>> _fetchTracks() async {
    return widget.source == LibrarySource.local
      ? await Database.instance.query(Track.model(),
          query: _query,
          sort: _currentSort,
          //offset: _currentOffset,
          offset: _tracks.length,
          limit: _pageSizeLimit
      )
      : await _apiClient.fetchTracks(
        query: _query,
        sort: _currentSort,
        offset: _tracks.length,
        limit: _pageSizeLimit
      );
  }

  Future<List<Album>> _fetchAlbums() async {
    return widget.source == LibrarySource.local
      ? await Database.instance.query(Album.model(),
        query: _query,
        sort: _currentSort,
        offset: _albums?.length ?? 0,
        limit: _pageSizeLimit
      )
      : await _apiClient.fetchAlbums(
        query: _query,
        sort: _currentSort,
        offset: _albums?.length ?? 0,
        limit: _pageSizeLimit
      );
  }

  Future<List<Playlist>> _fetchPlaylists() async {
    return widget.source == LibrarySource.local
      ? await Database.instance.query(Playlist.model(),
        query: _query,
        sort: _currentSort,
        offset: _playlists?.length ?? 0,
        limit: _pageSizeLimit
      )
      : await _apiClient.fetchPlaylists(
        query: _query,
        sort: _currentSort,
        offset: _playlists?.length ?? 0,
        limit: _pageSizeLimit
      );
  }

  void _loadTabContentOnDemand() {
    if (_tabController.index == 0 && _tracks.isEmpty && !_isLoading) {
      _loadMoreTracks();
    } else if (_tabController.index == 1 && _albums == null && !_isLoading) {
      _loadMoreAlbums();
    } else if (_tabController.index == 2 && _playlists == null && !_isLoading) {
      _loadMorePlaylists();
    }

    // Implement local albums/playlists loading if you decide to index them locally too.
    // For now, this placeholder maintains remote functionality parity.
    if (widget.source == LibrarySource.remote) {
      // Execute your existing _loadRemoteAlbumsData() / _loadRemotePlaylistsData() logiconTap: () async {
      //   // TAP CARD FACE: Fetch silently and dump into playback queue array
      //   try {
      //     final tracks = await _apiClient.fetchAlbumTracks(album.id);
      //     PlayerNotifier.instance.appendTracksToQueue(tracks, baseUrl);
      //     ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Queued "${album.name}"')));
      //   } catch (_) {}
      // },
    }
  }

  // Automated notification handler callback
  // void _onDownloadNotifierChanged() {
  //   // Only execute auto refresh updates if this specific library window is set to LOCAL mode
  //   if (widget.source == LibrarySource.local && mounted) {
  //     // Re-query your local database index to append newly downloaded tracks instantly
  //     _loadInitialData();
  //   }
  // }

  void _onDownloadNotifierChanged() {
    if (!mounted) return;

    if (widget.source == LibrarySource.local) {

      final currentTasks = DownloadManager.instance.value;
      DownloadKey? newlyCompletedKey;
      int? id;

      // Detect if any task just flipped status to completed
      for (final entry in currentTasks.entries) {
        final key = entry.key;
        final currentTask = entry.value;
        final previousTask = _previousTasks[key];

        // Condition: Was missing or not completed before, but is completed now
        if (currentTask.status == DownloadStatus.completed && 
            (previousTask == null || previousTask.status != DownloadStatus.completed)) {
          newlyCompletedKey = key;
          id = currentTask.id;
          break; // Found the item that changed
        }
      }

      // Always update the cache snapshot immediately
      _previousTasks = Map.from(currentTasks);

      // If an item finished downloading, process your local list placement rules
      if (newlyCompletedKey != null) {
        _handleNewlyDownloadedItem(newlyCompletedKey, id!);
      } else {
        // If it was just a percentage increment progress update, simply redraw the rings
        setState(() {});
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        // if (widget.source == LibrarySource.local)
        //   Container(
        //     width: double.infinity,
        //     color: const Color(0xFF121212),
        //     // padding: const EdgeInsets.symmetric(vertical: 12.0, horizontal: 16.0),
        //     child: Row(
        //       // mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        //       mainAxisAlignment: MainAxisAlignment.start,
        //       children: [
        //         _buildSummaryItem(Icons.music_note_rounded, 'Tracks', _localTracksCount),
        //         _buildSummaryItem(Icons.album_rounded, 'Albums', _localAlbumsCount),
        //         _buildSummaryItem(Icons.playlist_play_rounded, 'Playlists', _localPlaylistsCount),
        //       ],
        //     ),
        //   ),

        // Reusable Tab Control Header Bar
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

        // Reusable Utility Search Expansion Panel
        AnimatedSize(
          duration: const Duration(milliseconds: 200),
          curve: Curves.fastOutSlowIn,
          child: Container(
            color: const Color(0xFF121212),
            child: _showUtilities
                ? Search(
                    sort: _currentSort,
                    query: _query,
                    hint: widget.source == LibrarySource.local ? 'Search offline database...' : 'Search remote library...',
                    onSearch: (query) {
                      setState(() {
                        _query = query;
                        _tracks = [];
                        _albums = [];
                        _playlists = [];
                        _isFetchingMore = false;
                        _hasMore = true;
                      });

                      _loadMorePaginatedData();
                    },
                    onSortChanged: (sort) {
                      setState(() {
                        _currentSort = sort;
                        _tracks = [];
                        _albums = [];
                        _playlists = [];
                        _isFetchingMore = false;
                        _hasMore = true;
                      });

                      _loadMorePaginatedData();
                    },
                )
                : const SizedBox.shrink(),
          ),
        ),

        // Core List/Grid Display Matrix Views
        Expanded(
          child: TabBarView(
            controller: _tabController,
            children: [
              _buildTracksList(),
              _buildAlbumsGrid(),
              _buildPlaylistsGrid()
              // const Center(child: Text('Offline Albums Coming Soon', style: TextStyle(color: Colors.grey))),

            ],
          ),
        ),
      ],
    );
  }

  Widget _buildSummaryItem(IconData icon, String label, int total) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, color: Colors.blueAccent, size: 12),
        //const SizedBox(height: 4),
        Text('$total $label', style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600)),
      ],
    );
  }

  // Widget _buildSummaryItem(IconData icon, String label, int total) {
  //   return Column(
  //     mainAxisSize: MainAxisSize.min,
  //     children: [
  //       Icon(icon, color: Colors.blueAccent, size: 20),
  //       const SizedBox(height: 4),
  //       Text('$total $label', style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600)),
  //     ],
  //   );
  // }


  Widget _buildTracksList() {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator(strokeWidth: 2, color: Colors.blueAccent));
    }
    if (_networkErrorMessage.isNotEmpty) {
      return Center(child: Text(_networkErrorMessage, style: const TextStyle(color: Colors.redAccent)));
    }
    if (_tracks.isEmpty) {
      return const Center(child: Text('No media tracks discovered here.', style: TextStyle(color: Colors.grey)));
    }


    return ListView.builder(
      controller: _scrollController,
      itemCount: _tracks.length + (_isFetchingMore ? 1 : 0),
      itemBuilder: (context, index) {
        if (index == _tracks.length) {
          return const Padding(
            padding: EdgeInsets.symmetric(vertical: 16.0),
            child: Center(
              child: SizedBox(
                width: 24,
                height: 24,
                child: CircularProgressIndicator(strokeWidth: 2))),
          );
        }

        final Track track = _tracks[index];

        return TrackItem(
          track: track,
          onTap: () => PlayerNotifier.instance.playTrack(track),
          onLongPress: () {
            // Check if the item is downloaded before showing deletion choices
            // final bool isDownloaded = DownloadNotifier.instance.value[track.id]?.status == DownloadStatus.downloaded;
            // if (!isDownloaded) return;
            if (widget.source == LibrarySource.local) {
              _deleteTrack(track);
            }
            else {
              DownloadManager.instance.downloadTrack(track);

              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text('Downloading "${track.title}".')),
              );
            }

          },
        );
      },
    );
  }

  Widget _buildAlbumsGrid() {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator(strokeWidth: 2, color: Colors.blueAccent));
    }
    if (_albums == null || _albums!.isEmpty) {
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
        mainAxisExtent: 200,           // FIXED height constraint enforces structural limits
      ),
      itemCount: _albums!.length + (_isFetchingMore ? 2 : 0),
      itemBuilder: (context, index) {
        if (index >= _albums!.length) {
          return const Center(child: CircularProgressIndicator(strokeWidth: 2));
        }

        final album = _albums![index];

        return AlbumCard(
          album: album,
          onTap: () async {
            // TAP CARD FACE: Fetch silently and dump into playback queue array
            try {
              final tracks = widget.source == LibrarySource.local
                ? await Database.instance.getTracksForAlbum(album.id)
                : await _apiClient.fetchAlbumTracks(album.id);

              await PlayerNotifier.instance.playTracks(tracks);
              ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Queued "${album.name}"')));
            } catch (_) {}
          },
          onLongPress: () {
            if (widget.source == LibrarySource.local) {
              _deleteCollection(album);
            }
            else {
              _downloadCollection(album);
            }
          },
          onListTracks: () {
            Navigator.of(context).push(MaterialPageRoute(
              builder: (context) => MediaCollectionView(
                collection: album,
                player: widget.source == LibrarySource.remote ? widget.player : null,
              ),
            ));
          },
        );
      },

    );
  }

   Widget _buildPlaylistsGrid() {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator(strokeWidth: 2, color: Colors.blueAccent));
    }
    if (_playlists == null || _playlists!.isEmpty) {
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
      itemCount: _playlists!.length + (_isFetchingMore ? 2 : 0),
      itemBuilder: (context, index) {
        if (index >= _playlists!.length) {
          return const Center(child: CircularProgressIndicator(strokeWidth: 2));
        }

        final playlist = _playlists![index];

        return PlaylistCard(
          playlist: playlist,
          onTap: () async {
            try {
              final tracks = widget.source == LibrarySource.local
                ? await Database.instance.getTracksForPlaylist(playlist.id)
                : await _apiClient.fetchPlaylistTracks(playlist.id);

              await PlayerNotifier.instance.playTracks(tracks);

              ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Queued "${playlist.name}"')));
            } catch (_) {}
          },
          onLongPress: () {
            if (widget.source == LibrarySource.local) {
              _deleteCollection(playlist);
            }
            else {
              _downloadCollection(playlist);
            }
          },
          onListTracks: () {
            Navigator.of(context).push(MaterialPageRoute(
              builder: (context) => MediaCollectionView(
                collection: playlist,
                player: widget.source == LibrarySource.remote ? widget.player : null,
              ),
            ));
          },
        );

      },
    );
  }

  void _deleteTrack(Track track) {
     showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF141414),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(12)),
      ),
      builder: (context) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 16.0),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(track.title, style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.bold), maxLines: 1),
                Text(track.artist, style: const TextStyle(color: Colors.grey, fontSize: 12)),
                const Divider(color: Color(0xFF262626), height: 24),
                ListTile(
                  leading: const Icon(Icons.delete_forever_rounded, color: Colors.redAccent),
                  title: const Text('Delete track', style: TextStyle(color: Colors.redAccent, fontSize: 14)),
                  onTap: () async {
                    Navigator.of(context).pop(); // Close bottom context sheet

                    // await DownloadNotifier.instance.deleteDownloadedTrack(track);
                    await Database.instance.delete(track);

                    setState(() {
                      _tracks.removeWhere((t) => t.id == track.id);
                      _tracksCount--;
                    });

                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('"${track.title}" deleted from device storage.')),
                    );
                  },
                ),
              ],
            ),
          ),
        );
      },
    );


  }

  void _deleteCollection(Collection collection) {

    final bool isAlbum = collection is Album;
    final String type = isAlbum ? 'album' : 'playlist';

    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF141414),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(12)),
      ),
      builder: (context) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 16.0),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(collection.name, style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.bold), maxLines: 1),
                if (isAlbum)
                  Text(collection.artist, style: const TextStyle(color: Colors.grey, fontSize: 12)),
                const Divider(color: Color(0xFF262626), height: 24),
                ListTile(
                  leading: const Icon(Icons.delete_forever_rounded, color: Colors.redAccent),
                  title: Text('Delete $type', style: TextStyle(color: Colors.redAccent, fontSize: 14)),
                  onTap: () async {
                    Navigator.of(context).pop(); // Close bottom context sheet

                    if (isAlbum) {
                      //await DownloadNotifier.instance.deleteAlbum(collection as Album);
                      await Database.instance.delete(collection);

                      setState(() {
                        _albums!.removeWhere((a) => a.id == collection.id);
                        _albumsCount--;
                      });
                    }
                    else {
                      //await DownloadNotifier.instance.deletePlaylist(collection as Playlist);
                      await Database.instance.delete(collection);

                      setState(() {
                        _playlists!.removeWhere((p) => p.id == collection.id);
                        _playlistsCount--;
                      });
                    }

                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('"${collection.name}" deleted from device storage.')),
                    );
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _downloadCollection(Collection collection) async {
    final bool isAlbum = collection is Album;
    final String type = isAlbum ? 'album' : 'playlist';

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Downloading "${collection.name}" $type in background...')),
    );

    if (isAlbum) {
      // Dispatch complete structural batch album downloader
      final tracks = await _apiClient.fetchAlbumTracks(collection.id);

      // await DownloadNotifier.instance.downloadFullAlbum(collection as Album, tracks);
      await DownloadManager.instance.downloadAlbum(collection as Album, tracks);
    } else {
      // Dispatch complete structural batch playlist downloader
      final tracks = await _apiClient.fetchPlaylistTracks(collection.id);

      // await DownloadNotifier.instance.downloadFullPlaylist(collection as Playlist, tracks);
      await DownloadManager.instance.downloadPlaylist(collection as Playlist, tracks);
    }
    
  }

  void _handleNewlyDownloadedItem(DownloadKey key, int id) async {

    // 1. Fetch the actual concrete object metadata from your data provider layer
    // (This step assumes you can look up the complete item by ID from a local DB/Cache)
    final dynamic rawItem = await _fetchDownloadedMetadataFromCache(key.type, id);
    if (rawItem == null) return;

    setState(() {
      if (key.type == DownloadType.track && rawItem is Track) {
        _processItemInsertion(_tracks, rawItem, () => _matchesTrackQuery(rawItem));
      } else if (key.type == DownloadType.album && rawItem is Album && _albums != null) {
        _processItemInsertion(_albums!, rawItem, () => _matchesAlbumQuery(rawItem));
      } else if (key.type == DownloadType.playlist && rawItem is Playlist && _playlists != null) {
        _processItemInsertion(_playlists!, rawItem, () => _matchesPlaylistQuery(rawItem));
      }
    });
  }

  // Generic helper to manage lists according to your sort and limit rules
  void _processItemInsertion<T>(List<T> currentList, T newItem, bool Function() queryMatchCheck) {

    // Rule: Filter out items that do not match the current search query string
    if (_query.isNotEmpty && !queryMatchCheck()) {
      return; 
    }

    // Rule: Prevent duplicates if it's already in the view collection
    if (currentList.contains(newItem)) return;

    // final album = albums.firstWhere(
    //   (a) => a.id == newItem.id,
    //   orElse: () => null,
    // );

    if (_currentSort == 'created_at') {
      // Condition A: Put it directly at the top of the collection
      currentList.insert(0, newItem);
    } else {
      // Condition B: Sort is NOT 'created_at'. Check page limits before appending.
      if (currentList.length < _pageSizeLimit) {
        currentList.add(newItem);
      }
    }
  }


    // String query parsing evaluation blocks
  bool _matchesTrackQuery(Track track) {
    final search = _query.toLowerCase();
    return track.title.toLowerCase().contains(search) ||
           track.artist.toLowerCase().contains(search) ||
           (track.genre?.toLowerCase().contains(search) ?? false);
  }

  bool _matchesAlbumQuery(Album album) {
    final search = _query.toLowerCase();
    return album.name.toLowerCase().contains(search) || 
           album.artist.toLowerCase().contains(search) || 
           (album.genre?.toLowerCase().contains(search) ?? false);
  }

  bool _matchesPlaylistQuery(Playlist playlist) {
    final search = _query.toLowerCase();
    return playlist.name.toLowerCase().contains(search) ||
          (playlist.genre?.toLowerCase().contains(search) ?? false);
  }

  // Placeholder cache simulator — tie this directly to your database/repository files
  Future<dynamic> _fetchDownloadedMetadataFromCache(DownloadType type, id) async {
    // Inside your app, query your SQLite database or local service layer by ID here
    // e.g., return _localDb.getTrackById(key.id);
    //return null; 

    switch (type) {

      case DownloadType.track:
      return await Database.instance.get(Track.model(), id);

      case DownloadType.album:
      return await Database.instance.get(Album.model(), id);

      case DownloadType.playlist:
      return await Database.instance.get(Playlist.model(), id);
    }
  }

}
