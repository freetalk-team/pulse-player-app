import '../../shared/models/track.dart';
import '../../shared/models/radio_station.dart';

import 'player_mode.dart';
export 'player_mode.dart';

enum RepeatMode { none, all, one }

class PlaybackState {
  final Track? currentTrack;
  final RadioStation? activeRadioStation;
  final PlayerMode mode;
  final bool isPlaying;
  final bool isBuffering;
  final bool showVideoPanel;
  final bool isQueueModeEnabled;
  final RepeatMode repeatMode;
  final bool isShuffleEnabled;
  final List<Track> queueTracks;
  final List<Track> recentlyPlayedTracks;
  final List<RadioStation> recentlyPlayedStations;

  PlaybackState({
    this.currentTrack,
    this.activeRadioStation,
    this.mode = PlayerMode.track,
    this.isPlaying = false,
    this.isBuffering = false,
    this.showVideoPanel = false,
    this.isQueueModeEnabled = false,
    this.repeatMode = RepeatMode.none,
    this.isShuffleEnabled = false,
    this.queueTracks = const [],
    this.recentlyPlayedTracks = const [],
    this.recentlyPlayedStations = const [],
  });

  PlaybackState copyWith({
    //Track? currentTrack,
    dynamic currentTrack = const Object(),
    dynamic activeRadioStation = const Object(), 
    PlayerMode? mode,
    bool? isPlaying,
    bool? isBuffering,
    bool? showVideoPanel,
    bool? isQueueModeEnabled,
    RepeatMode? repeatMode,
    bool? isShuffleEnabled,
    List<Track>? queueTracks,
    List<Track>? recentlyPlayedTracks,
    List<RadioStation>? recentlyPlayedStations,
  }) {
    return PlaybackState(
      //currentTrack: currentTrack ?? this.currentTrack,
      // If no argument is passed, it uses the sentinel Object() and falls back to this.currentTrack.
      // If null is explicitly passed, it evaluates accurately to null!
      currentTrack: currentTrack is Object && currentTrack.runtimeType == Object 
          ? this.currentTrack 
          : currentTrack as Track?,
      activeRadioStation: activeRadioStation is Object && activeRadioStation.runtimeType == Object 
          ? this.activeRadioStation 
          : activeRadioStation as RadioStation?,
      mode: mode ?? this.mode,
      isPlaying: isPlaying ?? this.isPlaying,
      isBuffering: isBuffering ?? this.isBuffering,
      showVideoPanel: showVideoPanel ?? this.showVideoPanel,
      isQueueModeEnabled: isQueueModeEnabled ?? this.isQueueModeEnabled,
      repeatMode: repeatMode ?? this.repeatMode,
      isShuffleEnabled: isShuffleEnabled ?? this.isShuffleEnabled,
      queueTracks: queueTracks ?? this.queueTracks,
      recentlyPlayedTracks: recentlyPlayedTracks ?? this.recentlyPlayedTracks,
      recentlyPlayedStations: recentlyPlayedStations ?? this.recentlyPlayedStations,
    );
  }
}
