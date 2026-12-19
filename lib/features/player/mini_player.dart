import 'package:flutter/material.dart';
import 'package:media_kit_video/media_kit_video.dart';

import '../../core/audio/player_notifier.dart';

import '../../shared/widgets/image.dart';

import 'playing_view.dart';


class MiniPlayer extends StatelessWidget {
  const MiniPlayer({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<PlayerPlaybackState>(
      valueListenable: PlayerNotifier.instance,
      builder: (context, state, child) {

        final track = state.currentTrack;
        final radio = state.activeRadioStation;
        // print('MiniPlayer: ${track == null}');

        if (state.mode == PlayerMode.track && track == null) return const SizedBox.shrink();
        if (state.mode == PlayerMode.radio && radio == null) return const SizedBox.shrink();

        final hasVideo = state.mode == PlayerMode.track && track?.type == 'video';

        final (String? thumb, IconData icon, Color color) =
          state.mode == PlayerMode.radio
            ? (
                radio!.favicon,
                Icons.cast_connected,
                Colors.deepPurpleAccent,
              )
            : (
                track!.thumbPath,
                Icons.music_note,
                Colors.blueAccent,
              );

        return Container(
          width: double.infinity,
          decoration: const BoxDecoration(
            color: Color(0xFF141414),
            border: Border(top: BorderSide(color: Color(0xFF262626), width: 1)),
          ),
          // FIX 1: Wrap in a scroll view or scrollable box to adapt to varying screen boundaries
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // 1. INLINE VIDEO RENDERING SCREEN CANVAS AREA
                if (state.mode == PlayerMode.track)
                  AnimatedCrossFade(
                    firstChild: const SizedBox.shrink(),
                    secondChild: AspectRatio(
                      aspectRatio: 16 / 9,
                      child: Container(
                        color: Colors.black,
                        child: PlayerNotifier.instance.videoController != null
                            ? Video(controller: PlayerNotifier.instance.videoController!)
                            : const Center(child: CircularProgressIndicator(strokeWidth: 2)),
                      ),
                    ),
                    crossFadeState: (hasVideo && state.showVideoPanel)
                        ? CrossFadeState.showSecond
                        : CrossFadeState.showFirst,
                    duration: const Duration(milliseconds: 250),
                  ),

                // 2. PRIMARY TRACK CONTROLS BAR AREA
                InkWell(
                  onTap: () {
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
                        ClipRRect(
                          borderRadius: BorderRadius.circular(4),
                          child: loadThumb(thumb, icon: icon, iconColor: color, size: 40, iconSize: 20)
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                state.mode == PlayerMode.radio ? radio!.name.trim() : track!.title,
                                style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w600),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              Text(
                                state.mode == PlayerMode.radio ? 'Live Radio • ${radio!.country}' : track!.artist,
                                style: const TextStyle(color: Colors.grey, fontSize: 12),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                        ),
                        if (state.mode == PlayerMode.track && hasVideo)
                          IconButton(
                            icon: Icon(
                              state.showVideoPanel ? Icons.featured_video_rounded : Icons.ondemand_video_rounded,
                              color: state.showVideoPanel ? Colors.blueAccent : Colors.grey,
                              size: 20,
                            ),
                            onPressed: () => PlayerNotifier.instance.toggleVideoPanel(),
                          ),
                        if (state.mode == PlayerMode.track) ...[
                          IconButton(
                            icon: Icon(
                              state.isQueueModeEnabled ? Icons.queue_music_rounded : Icons.queue_music_outlined,
                              color: state.isQueueModeEnabled ? Colors.blueAccent : Colors.grey,
                              size: 20,
                            ),
                            onPressed: () => PlayerNotifier.instance.toggleQueueMode(),
                          ),
                          IconButton(
                            icon: const Icon(Icons.skip_previous_rounded, color: Colors.white, size: 24),
                            onPressed: () => PlayerNotifier.instance.playPrevious(),
                          ),
                        ],
                        if (state.isBuffering)
                          const Padding(
                            padding: EdgeInsets.symmetric(horizontal: 14.0),
                            child: SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(strokeWidth: 2, color: Colors.blueAccent),
                            ),
                          )
                        else
                          IconButton(
                            icon: Icon(
                              state.isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
                              color: Colors.white,
                              size: 28,
                            ),
                            onPressed: () => PlayerNotifier.instance.togglePlayPause(),
                          ),
                        
                        if (state.mode == PlayerMode.track)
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
          ),
        );
      },
    );
  }
}
