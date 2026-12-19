import 'package:flutter/material.dart' hide RepeatMode;
import 'package:media_kit_video/media_kit_video.dart';

import '../../core/audio/player_notifier.dart';

import '../../shared/models/track.dart';
import '../../shared/models/radio_station.dart';
import '../../shared/widgets/image.dart';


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

  String _formatDuration(Duration duration) {
    String twoDigits(int n) => n.toString().padLeft(2, "0");
    final minutes = twoDigits(duration.inMinutes.remainder(60));
    final seconds = twoDigits(duration.inSeconds.remainder(60));
    return "$minutes:$seconds";
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<PlayerPlaybackState>(
      valueListenable: PlayerNotifier.instance,
      builder: (context, state, child) {

        return SafeArea(
          child: state.mode == PlayerMode.track
              ? (state.currentTrack == null
                  ? _buildRecentlyPlayedHistoryView(context, state)
                  : _buildTrackPlayingView(context, state))
              : _buildRadioPlayingView(context, state),
        );
      },
    );
  }

  Widget _buildRecentlyPlayedHistoryView(BuildContext context, PlayerPlaybackState state) {
    final List<Track> historyTracks = state.recentlyPlayedTracks.reversed.toList(); // Newest first

    return Scaffold(
      backgroundColor: const Color(0xFF0A0A0A),
      appBar: AppBar(
        backgroundColor: const Color(0xFF121212),
        elevation: 0,
        // Dynamic Contextual App Bar Rebranding
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
          onPressed: () => Navigator.of(context).pop(), // Restores view escaping navigation triggers safely
        ),
        title: const Text(
          'Recently Played', 
          style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
        ),
      ),
      body: historyTracks.isEmpty
          ? const Center(
              child: Text(
                'No recently played history available.',
                style: TextStyle(color: Colors.grey, fontSize: 13),
              ),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Padding(
                  padding: EdgeInsets.fromLTRB(16.0, 16.0, 16.0, 8.0),
                  child: Text(
                    'Tap on any item to restart listening playback loops:',
                    style: TextStyle(color: Colors.grey, fontSize: 12),
                  ),
                ),
                Expanded(
                  child: ListView.builder(
                    itemCount: historyTracks.length,
                    itemBuilder: (context, index) {
                      final track = historyTracks[index];
                      
                      return Material(
                        color: Colors.transparent,
                        child: ListTile(
                          dense: true,
                          leading: Container(
                            width: 40,
                            height: 40,
                            color: const Color(0xFF161616),
                            child: const Icon(Icons.history_rounded, color: Colors.blueAccent, size: 20),
                          ),
                          title: Text(track.title, style: const TextStyle(color: Colors.white, fontSize: 14)),
                          subtitle: Text(track.artist, style: const TextStyle(color: Colors.grey, fontSize: 12)),
                          trailing: const Icon(Icons.play_arrow_rounded, color: Colors.grey, size: 20),
                          onTap: () => PlayerNotifier.instance.playTrack(track)
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
    );
  }

  Widget _buildRadioPlayingView(BuildContext context, PlayerPlaybackState state) {

    final RadioStation station = state.activeRadioStation!;
    final List<RadioStation> recentlyPlayed = state.recentlyPlayedStations.reversed.toList(); 

    return Scaffold(
      backgroundColor: const Color(0xFF0A0A0A),
      appBar: _buildAppBar(context, null),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12.0, horizontal: 16.0),
            child: Center(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: loadThumb(
                  station.favicon, 
                  size: 100, 
                  containerColor: const Color(0xFF1A1A1A),
                  icon: Icons.cast_connected, 
                  iconColor: Colors.deepPurpleAccent, 
                  iconSize: 50
                )
              ),
            ),
          ),

          Text(station.name, style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold), maxLines: 1),
          Center(
            child: FractionallySizedBox(
              widthFactor: 0.85,
              child: Row(
                spacing: 8,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (station.country.isNotEmpty)
                    Text("${station.country}${station.state.isEmpty ? '' : ' (${station.state})'}", style: const TextStyle(color: Colors.blueGrey, fontSize: 12, fontWeight: FontWeight.bold)),
                  //Text(station.tags, style: const TextStyle(color: Colors.grey, fontSize: 11, fontStyle: FontStyle.italic)),
                  Flexible(
                    child: Text(
                      station.tags,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: Colors.grey,
                        fontSize: 11,
                        fontStyle: FontStyle.italic,
                      ),
                    ),
                  ),
                ]
              ),
            ),
          ),

          const SizedBox(height: 8),
          //_buildControlPanel(state),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            spacing: 12,
            children: [
              CircleAvatar(
                radius: 24,
                backgroundColor: Colors.white,
                child: IconButton(
                  icon: Icon(state.isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded, color: Colors.black, size: 26),
                  onPressed: () => PlayerNotifier.instance.togglePlayPause(),
                ),
              ),
            ],
          ),

          const Padding(
            padding: EdgeInsets.fromLTRB(16.0, 16.0, 16.0, 8.0),
            child: Text(
              'Tap on any item to restart listening playback loops:',
              style: TextStyle(color: Colors.grey, fontSize: 12),
            ),
          ),
                
          Expanded(
            child: ListView.builder(
              itemCount: recentlyPlayed.length,
              itemBuilder: (context, index) {
                final station = recentlyPlayed[index];
                
                return Material(
                  color: Colors.transparent,
                  child: ListTile(
                    dense: true,
                    leading: Container(
                      width: 40,
                      height: 40,
                      color: const Color(0xFF161616),
                      child: const Icon(Icons.history_rounded, color: Colors.blueAccent, size: 20),
                    ),
                    title: Text(station.name, style: const TextStyle(color: Colors.white, fontSize: 14)),
                    subtitle: Text(station.tags.isEmpty ? station.country : station.tags, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.grey, fontSize: 12)),
                    trailing: const Icon(Icons.play_arrow_rounded, color: Colors.grey, size: 20),
                    onTap: () {
                      // Instantly re-inject historical tracks back into active live queues
                      PlayerNotifier.instance.playRadio(station);
                    },
                  ),
                );
              },
            ),
          ),
        ],
      )
    );
  }

  Widget _buildTrackPlayingView(BuildContext context, PlayerPlaybackState state) {

    final Track track = state.currentTrack!;
    final hasVideo = track.type == 'video';

    final List<Widget> actions = [
      // Dynamic header button to toggle the video presentation layer on and off
      if (hasVideo)
        IconButton(
          icon: Icon(
            state.showVideoPanel ? Icons.featured_video_rounded : Icons.ondemand_video_rounded,
            color: state.showVideoPanel ? Colors.blueAccent : Colors.white,
          ),
          onPressed: () => PlayerNotifier.instance.toggleVideoPanel(),
        ),
    ];

    return Scaffold(
      backgroundColor: const Color(0xFF0A0A0A),
      appBar: _buildAppBar(context, actions),
      body: Column(
        children: [
          // 1. ADAPTIVE MEDIA PRESENTATION CONTAINER (Artwork vs. Live Video Screen)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12.0, horizontal: 16.0),
            child: Center(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: AnimatedCrossFade(
                  duration: const Duration(milliseconds: 300),
                  crossFadeState: (hasVideo && state.showVideoPanel)
                      ? CrossFadeState.showSecond
                      : CrossFadeState.showFirst,
                  // FIRST CHILD: Static Thumbnail Artwork Graphic Card
                  firstChild: loadThumb(
                    track.thumbPath, 
                    size: 200, 
                    containerColor: const Color(0xFF1A1A1A),
                    icon: Icons.music_note_rounded, 
                    iconColor: Colors.blueAccent, 
                    iconSize: 50
                  ),
                  // SECOND CHILD: Live Streamed Video Renderer Surface Canvas
                  secondChild: AspectRatio(
                    aspectRatio: 16 / 9,
                    child: Container(
                      width: double.infinity,
                      color: Colors.black,
                      child: PlayerNotifier.instance.videoController != null
                          ? Video(controller: PlayerNotifier.instance.videoController!)
                          : const Center(child: CircularProgressIndicator(strokeWidth: 2)),
                    ),
                  ),
                ),
              ),
            ),
          ),

          Text(track.title, style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold), maxLines: 1),
          Text(track.artist, style: const TextStyle(color: Colors.grey, fontSize: 12)),

          const SizedBox(height: 8),

                        // 2. UNIFIED SEEKABLE PROGRESS TIMELINE SLIDER (Single Builder Fix)
          StreamBuilder<PositionData>(
            stream: PlayerNotifier.instance.positionDataStream,
            builder: (context, snapshot) {
              final positionData = snapshot.data ?? PositionData(Duration.zero, Duration.zero);
              final position = positionData.position;
              final duration = positionData.duration;
              
              double maxVal = duration.inMilliseconds.toDouble();
              double currentVal = position.inMilliseconds.toDouble();
              
              if (currentVal > maxVal) currentVal = maxVal;
              if (maxVal <= 0) maxVal = 1.0;
              if (currentVal < 0) currentVal = 0.0;

              return Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20.0),
                child: Column(
                  children: [
                    SliderTheme(
                      data: SliderTheme.of(context).copyWith(
                        thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 5),
                        overlayShape: const RoundSliderOverlayShape(overlayRadius: 12),
                        trackHeight: 2,
                      ),
                      child: Slider(
                        activeColor: Colors.blueAccent,
                        inactiveColor: Colors.grey.withOpacity(0.2),
                        min: 0.0,
                        max: maxVal,
                        value: currentVal, // Redraws cleanly now on every update
                        onChanged: (value) {
                          PlayerNotifier.instance.seek(Duration(milliseconds: value.toInt()));
                        },
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12.0),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(_formatDuration(position), style: const TextStyle(color: Colors.grey, fontSize: 10)),
                          Text(_formatDuration(duration), style: const TextStyle(color: Colors.grey, fontSize: 10)),
                        ],
                      ),
                    )
                  ],
                ),
              );
            },
          ),

          // 3. AUXILIARY SETTINGS PANEL
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 2.0),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                IconButton(
                  icon: Icon(Icons.shuffle_rounded, color: state.isShuffleEnabled ? Colors.blueAccent : Colors.grey, size: 18),
                  onPressed: () => PlayerNotifier.instance.toggleShuffleMode(),
                ),
                IconButton(
                  icon: Icon(state.isQueueModeEnabled ? Icons.queue_music_rounded : Icons.queue_music_outlined, color: state.isQueueModeEnabled ? Colors.blueAccent : Colors.grey, size: 18),
                  onPressed: () => PlayerNotifier.instance.toggleQueueMode(),
                ),
                IconButton(
                  icon: Icon(
                    state.repeatMode == RepeatMode.one ? Icons.repeat_one_rounded : Icons.repeat_rounded,
                    color: state.repeatMode != RepeatMode.none ? Colors.blueAccent : Colors.grey,
                    size: 18,
                  ),
                  onPressed: () => PlayerNotifier.instance.toggleRepeatMode(),
                ),
              ],
            ),
          ),

          // 4. MAIN ENGINE CONTROL CLUSTER
          _buildControlPanel(state),
          const SizedBox(height: 12),

          // 5. SELECTION TAB CONTROLS HEADER BAR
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
                    tabs: const [
                      Tab(text: 'Queue'), 
                      Tab(text: 'Recent')
                    ],
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.delete_sweep_rounded, color: Colors.redAccent, size: 20),
                  tooltip: 'Clear Queue',
                  onPressed: state.queueTracks.isEmpty ? null : () => PlayerNotifier.instance.clearQueue(),
                ),
              ],
            ),
          ),

          // 6. EXPANDED LIST SHEET VIEWPORT (Ensures content fits the layout screen safely)
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                _buildTrackList(state.queueTracks, isQueueList: true),
                _buildTrackList(state.recentlyPlayedTracks, isQueueList: false),
              ],
            ),
          ),
        ],
      )
    );
  }

  Widget _buildControlPanel(PlayerPlaybackState state) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      spacing: 12,
      children: [
        IconButton(
          icon: const Icon(Icons.skip_previous_rounded, color: Colors.white, size: 32),
          onPressed: () => PlayerNotifier.instance.playPrevious(),
        ),
        CircleAvatar(
          radius: 24,
          backgroundColor: Colors.white,
          child: IconButton(
            icon: Icon(state.isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded, color: Colors.black, size: 26),
            onPressed: () => PlayerNotifier.instance.togglePlayPause(),
          ),
        ),
        IconButton(
          icon: const Icon(Icons.skip_next_rounded, color: Colors.white, size: 32),
          onPressed: () => PlayerNotifier.instance.playNext(),
        ),
      ],
    );
  }

  AppBar _buildAppBar(BuildContext context, List<Widget>? actions) {
    return AppBar(
      backgroundColor: const Color(0xFF0A0A0A),
      elevation: 0,
      leading: IconButton(
        icon: const Icon(Icons.expand_more_rounded, color: Colors.white, size: 28),
        onPressed: () => Navigator.of(context).pop(),
      ),
      title: const Text('Now Playing', style: TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.bold)),
      centerTitle: true,
      actions: actions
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
  //           if (isQueueList) {
  //             // Clicking an item directly inside the queue jumps straight to it
  //             PlayerNotifier.instance.playTrackDirectly(item);
  //           } else {
  //             // Clicking an item from history follows your queue settings
  //             PlayerNotifier.instance.handleTrackTap(item, PlayerNotifier.instance.value.currentBaseUrl);
  //           }
  //         },
  //       );
  //     },
  //   );
  // }

  Widget _buildTrackList(List list, {required bool isQueueList}) {
    if (list.isEmpty) {
      return Container(
        color: const Color(0xFF0F0F0F), // Fixed intermediate layout wrapper safely outside item rendering
        child: Center(
          child: Text(
            isQueueList ? 'Queue is empty' : 'No playback history found',
            style: const TextStyle(color: Colors.grey, fontSize: 13),
          ),
        ),
      );
    }

    return Container(
      color: const Color(0xFF0F0F0F),
      child: ListView.builder(
        padding: const EdgeInsets.only(top: 4, bottom: 16),
        itemCount: list.length,
        itemBuilder: (context, index) {
          final item = list[index];
          // Wrapped inside native Material component so ink splashes can paint cleanly
          final listTileWidget = Material(
            color: Colors.transparent,
            child: ListTile(
              dense: true,
              leading: const Icon(Icons.music_note_rounded, color: Colors.grey, size: 16),
              title: Text(item.title, style: const TextStyle(color: Colors.white, fontSize: 13)),
              subtitle: Text(item.artist, style: const TextStyle(color: Colors.grey, fontSize: 11)),
              trailing: isQueueList ? const Icon(Icons.swipe_left_rounded, color: Colors.grey, size: 14) : null,
              onTap: () => PlayerNotifier.instance.playTrack(item, force: isQueueList)
            ),
          );
          if (isQueueList) {
            return Dismissible(
              key: Key('queue_item_${item.id}_$index'),
              direction: DismissDirection.endToStart,
              background: Container(
                color: Colors.redAccent.withOpacity(0.8),
                alignment: Alignment.centerRight,
                padding: const EdgeInsets.only(right: 20.0),
                child: const Icon(Icons.delete_outline_rounded, color: Colors.white),
              ),
              onDismissed: (direction) => PlayerNotifier.instance.removeFromQueue(item),
              child: listTileWidget,
            );
          }
          return listTileWidget;
        },
      ),
    );
  }
}
