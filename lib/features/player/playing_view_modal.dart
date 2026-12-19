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
    final double topSafeArea = MediaQuery.of(context).padding.top;

    return ValueListenableBuilder<PlaybackState>(
      valueListenable: PlayerNotifier.instance,
      builder: (context, state, child) {
        final track = state.currentTrack;
        if (track == null) return const SizedBox.shrink();

        final imageUrl = '${state.currentBaseUrl}${track.thumbPath}';

        return Container(
          padding: EdgeInsets.only(top: topSafeArea),
          color: const Color(0xFF0A0A0A),
          child: Column(
            children: [
              // Header Close Anchor
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  IconButton(
                    icon: const Icon(Icons.keyboard_arrow_down_rounded, color: Colors.white, size: 30),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                  const Text('Now Playing', style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold)),
                  const SizedBox(width: 48), // Balancing spacers
                ],
              ),

              // 1. CURRENTLY PLAYING TRACK MAIN CARD
              Padding(
                padding: const EdgeInsets.all(24.0),
                child: Column(
                  children: [
                    Card(
                      elevation: 8,
                      shadowColor: Colors.black45,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: Image.network(
                          imageUrl,
                          width: 240,
                          height: 240,
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => Container(
                            width: 240,
                            height: 240,
                            color: const Color(0xFF1A1A1A),
                            child: const Icon(Icons.music_note_rounded, color: Colors.blueAccent, size: 80),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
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
                      style: const TextStyle(color: Colors.grey, fontSize: 15),
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),

              // 2. SUB-SELECTION TAB BAR
              Material(
                color: const Color(0xFF121212),
                child: TabBar(
                  controller: _tabController,
                  indicatorColor: Colors.blueAccent,
                  labelColor: Colors.blueAccent,
                  unselectedLabelColor: Colors.grey,
                  indicatorWeight: 3,
                  tabs: const [
                    Tab(text: 'Queue List'),
                    Tab(text: 'Recently Played'),
                  ],
                ),
              ),

              // 3. TAB VIEW DISPLAY CONFIGURATIONS (LISTS)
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

  Widget _buildTrackList(List<Track> list, {required bool isQueueList}) {
    if (list.isEmpty) {
      return Center(
        child: Text(
          isQueueList ? 'Your queue is empty' : 'No playback history found',
          style: const TextStyle(color: Colors.grey, fontSize: 14),
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.symmetric(vertical: 8),
      itemCount: list.length,
      itemBuilder: (context, index) {
        final item = list[index];
        return ListTile(
          leading: const Icon(Icons.music_note_rounded, color: Colors.grey, size: 20),
          title: Text(item.title, style: const TextStyle(color: Colors.white, fontSize: 14)),
          subtitle: Text(item.artist, style: const TextStyle(color: Colors.grey, fontSize: 12)),
          trailing: isQueueList 
              ? const Icon(Icons.drag_handle_rounded, color: Color(0xFF333333))
              : null,
          onTap: () {
            // Logic to play specific track inside selected sublist
            PlayerNotifier.instance.playTrackDirectly(item);
          },
        );
      },
    );
  }
}
