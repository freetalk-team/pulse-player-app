import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

import 'player_notifier.dart';
import 'player_state.dart';
import 'playing_view.dart';

class MiniPlayer extends StatelessWidget {
  const MiniPlayer({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<PlaybackState>(
      valueListenable: PlayerNotifier.instance,
      builder: (context, state, child) {
        final track = state.currentTrack;
        if (track == null) return const SizedBox.shrink(); // Hide if inactive

        final hasVideo = track.type == 'video';
        final imageUrl = '${state.currentBaseUrl}${track.thumbPath}';

        return Container(
          width: double.infinity,
          decoration: const BoxDecoration(
            color: Color(0xFF141414),
            border: Border(top: BorderSide(color: Color(0xFF262626), width: 1)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // 1. INLINE VIDEO RENDERING SCREEN CANVAS AREA
              AnimatedCrossFade(
                firstChild: const SizedBox.shrink(),
                secondChild: AspectRatio(
                  aspectRatio: 16 / 9,
                  child: Container(
                    color: Colors.black,
                    child: PlayerNotifier.instance.videoController?.value.isInitialized == true
                        ? VideoPlayer(PlayerNotifier.instance.videoController!)
                        : const Center(child: CircularProgressIndicator(strokeWidth: 2)),
                  ),
                ),
                crossFadeState: (hasVideo && state.showVideoPanel)
                    ? CrossFadeState.showSecond
                    : CrossFadeState.showFirst,
                duration: const Duration(milliseconds: 250),
              ),

              // 2. PRIMARY TRACK CONTROLS BAR AREA
                            // 2. PRIMARY TRACK CONTROLS BAR AREA
              InkWell(
                // onTap: () {
                //   // Open full screen player view on tap
                //   showModalBottomSheet(
                //     context: context,
                //     isScrollControlled: true,
                //     backgroundColor: const Color(0xFF0A0A0A),
                //     builder: (context) => const NowPlayingView(),
                //   );
                // },
                onTap: () {
                  // Direct clean transition to a completely separate Full Screen View scaffold 
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (context) => const NowPlayingView(),
                    ),
                  );
                },
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12.0, vertical: 8.0),
                  child: Row(
                    children: [
                      // Dynamic Cover Box
                      ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: Image.network(
                          imageUrl,
                          width: 40,
                          height: 40,
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => Container(
                            width: 40,
                            height: 40,
                            color: const Color(0xFF222222),
                            child: const Icon(Icons.music_note, color: Colors.blueAccent, size: 20),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),

                      // Title + Artist Strings Metadata Block
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              track.title,
                              style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w600),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                        ),
                            Text(
                              track.artist,
                              style: const TextStyle(color: Colors.grey, fontSize: 12),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),

                      // Queue Mode Toggle
                      IconButton(
                        icon: Icon(
                          state.isQueueModeEnabled ? Icons.queue_music_rounded : Icons.queue_music_outlined,
                          color: state.isQueueModeEnabled ? Colors.blueAccent : Colors.grey,
                          size: 20,
                        ),
                        onPressed: () => PlayerNotifier.instance.toggleQueueMode(),
                      ),

                      // Previous Button
                      IconButton(
                        icon: const Icon(Icons.skip_previous_rounded, color: Colors.white, size: 24),
                        onPressed: () => PlayerNotifier.instance.playPrevious(),
                      ),

                      // Play / Pause Button Controller
                      IconButton(
                        icon: Icon(
                          state.isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
                          color: Colors.white,
                          size: 28,
                        ),
                        onPressed: () => PlayerNotifier.instance.togglePlayPause(),
                      ),

                      // Next Button
                      IconButton(
                        icon: const Icon(Icons.skip_next_rounded, color: Colors.white, size: 24),
                        onPressed: () => PlayerNotifier.instance.playNext(),
                      ),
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
}
