import 'package:flutter/material.dart';

import 'player_notifier.dart';
import 'player_state.dart';
import '../../shared/models/track.dart';

class NowPlayingView extends StatefulWidget {
  const NowPlayingView({super.key});

  @override
  State<NowPlayingView> createState() => _NowPlayingViewState();
}

class _NowPlayingViewState extends State<NowPlayingView> with SingleTickerProviderStateMixin {
  late final TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<PlaybackState>(
      valueListenable: PlayerNotifier.instance,
      builder: (context, state, child) {
        final track = state.currentTrack;
        
        // If there's no track active, display a placeholder and allow user to go back
        // if (track == null) {
        //   return Scaffold(
        //     backgroundColor: const Color(0xFF0A0A0A),
        //     appBar: AppBar(backgroundColor: Colors.transparent, elevation: 0),
        //     body: const Center(child: Text('No Track Selected', style: TextStyle(color: Colors.grey))),
        //   );
        // }


        return Scaffold(
          backgroundColor: const Color(0xFF0A0A0A),
          appBar: AppBar(
            backgroundColor: const Color(0xFF0A0A0A),
            elevation: 0,
            leading: IconButton(
              icon: const Icon(Icons.expand_more_rounded, color: Colors.white, size: 28),
              onPressed: () => Navigator.of(context).pop(),
            ),
            title: const Text('Now Playing', style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold)),
            centerTitle: true,
          ),
          body: Column(
            children: [
              // 1. CURRENT TRACK HERO METADATA CARD
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 24.0, horizontal: 16.0),
                child: track == null
                ? Text(
                      'No Track Selected',
                      style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold),
                      textAlign: TextAlign.center)
                : Column(
                  children: [

                    Container(
                      width: 220,
                      height: 220,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(16),
                        boxShadow: const [
                          BoxShadow(color: Colors.black54, blurRadius: 15, offset: Offset(0, 8))
                        ],
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(16),
                        child: Image.network(
                          '${state.currentBaseUrl}${track.thumbPath}',
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => Container(
                            color: const Color(0xFF1A1A1A),
                            child: const Icon(Icons.music_note_rounded, color: Colors.blueAccent, size: 64),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),
                    Text(
                      track.title,
                      style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold),
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      track.artist,
                      style: const TextStyle(color: Colors.grey, fontSize: 14),
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),

              // 2. SUB-LIST CONTROLS TABBAR
              Material(
                color: const Color(0xFF121212),
                child: TabBar(
                  controller: _tabController,
                  indicatorColor: Colors.blueAccent,
                  labelColor: Colors.blueAccent,
                  unselectedLabelColor: Colors.grey,
                  indicatorWeight: 3,
                  tabs: const [
                    Tab(text: 'Up Next Queue'),
                    Tab(text: 'History Log'),
                  ],
                ),
              ),

              // 3. EXPANDED CONTEXT TABVIEW LISTS
              Expanded(
                child: Container(
                  color: const Color(0xFF0F0F0F),
                  child: TabBarView(
                    controller: _tabController,
                    children: [
                      _buildTrackList(state.queueTracks, isQueueList: true),
                      _buildTrackList(state.recentlyPlayedTracks, isQueueList: false),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  // Widget _buildTrackList(List<Track> list, {required bool isQueueList}) {
  //   if (list.isEmpty) {
  //     return Center(
  //       child: Text(
  //         isQueueList ? 'Queue is empty' : 'No playback history found',
  //         style: const TextStyle(color: Colors.grey, fontSize: 13),
  //       ),
  //     );
  //   }

  //   return ListView.builder(
  //     padding: const EdgeInsets.only(top: 8, bottom: 24),
  //     itemCount: list.length,
  //     itemBuilder: (context, index) {
  //       final item = list[index];
  //       return ListTile(
  //         dense: true,
  //         leading: const Icon(Icons.music_note_rounded, color: Colors.grey, size: 18),
  //         title: Text(item.title, style: const TextStyle(color: Colors.white, fontSize: 14)),
  //         subtitle: Text(item.artist, style: const TextStyle(color: Colors.grey, fontSize: 12)),
  //         onTap: () {
  //           PlayerNotifier.instance.playTrackDirectly(item);
  //         },
  //       );
  //     },
  //   );
  // }

  Widget _buildTrackList(List<Track> list, {required bool isQueueList}) {
    if (list.isEmpty) {
      return Center(
        child: Text(
          isQueueList ? 'Queue is empty' : 'No playback history found',
          style: const TextStyle(color: Colors.grey, fontSize: 13),
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.only(top: 8, bottom: 24),
      itemCount: list.length,
      itemBuilder: (context, index) {
        final item = list[index];
        return ListTile(
          dense: true,
          leading: const Icon(Icons.music_note_rounded, color: Colors.grey, size: 18),
          title: Text(item.title, style: const TextStyle(color: Colors.white, fontSize: 14)),
          subtitle: Text(item.artist, style: const TextStyle(color: Colors.grey, fontSize: 12)),
          onTap: () {
            if (isQueueList) {
              // Clicking an item directly inside the queue jumps straight to it
              PlayerNotifier.instance.playTrackDirectly(item);
            } else {
              // Clicking an item from history follows your queue settings
              PlayerNotifier.instance.handleTrackTap(item, PlayerNotifier.instance.value.currentBaseUrl);
            }
          },
        );
      },
    );
  }
}
