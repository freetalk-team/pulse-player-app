import 'package:flutter/material.dart';
import 'package:media_kit_video/media_kit_video.dart';
import 'package:permission_handler/permission_handler.dart';

import '../database/local_database.dart';
// import '../power/power_manager.dart';

import '../../shared/models/track.dart';
import '../../shared/models/radio_station.dart';

import 'audio_service.dart';
import 'player_state.dart' as state;

typedef PlayerPlaybackState = state.PlaybackState;
typedef PlayerMode = state.PlayerMode;
typedef RepeatMode = state.RepeatMode;

class PositionData {
  final Duration position;
  final Duration duration;
  PositionData(this.position, this.duration);
}

class PlayerNotifier extends ValueNotifier<PlayerPlaybackState> {
  static final PlayerNotifier instance = PlayerNotifier._internal();

  final PlayerAudioService _audioService = PlayerAudioService.instance;
  // final PowerManager _powerManager = PowerManager.create();
 
  VideoController? videoController;

  bool get isPlaying => _audioService.player.state.playing;
  bool get isBuffering => _audioService.player.state.buffering;

  PlayerMode get mode => value.mode;
  bool get isRadioMode => value.mode == PlayerMode.radio;

  RadioStation? get activeRadioStation => value.activeRadioStation;

  // Storage Keys constants
  

  Stream<PositionData> get positionDataStream {
    return _audioService.player.stream.position.asyncMap((pos) async {
      final dur = _audioService.player.state.duration; // Reads the single cached track length directly
      return PositionData(pos, dur);
    });
  }

  PlayerNotifier._internal() : super(PlayerPlaybackState()) {

    _audioService.track.listen((track) {

      debugPrint('[PLAYER] track change: ${track.current?.title}');

      value = value.copyWith(
        currentTrack: track.current,
        queueTracks: track.queue,
        showVideoPanel:  _enableVideo(track.current?.type == 'video')
      );
    });

    _audioService.state.listen((state) {

      debugPrint('[PLAYER] track state change: $state'); 

      if (state == PlaybackState.buffering) {

        value = value.copyWith(
          isBuffering: true
        );
      }
      else {
        value = value.copyWith(
          isBuffering: false,
          isPlaying: state == PlaybackState.playing
        );
      }

    });

    _audioService.mode.listen((mode) => value = value.copyWith(mode: mode));

  }

  @override
  void dispose() {
    _audioService.dispose();

    super.dispose();
  }

  Future<void> init() async {

    await _audioService.init();
    
    final recent = await Database.instance.query(Track.model(), sort: 'played_at', limit: 50);

    value = value.copyWith(
      isQueueModeEnabled: _audioService.queueMode,
      isShuffleEnabled: _audioService.shuffleMode,
      repeatMode: _audioService.repeatMode ? RepeatMode.all : RepeatMode.none,
      recentlyPlayedTracks: recent,
      mode: PlayerMode.track
    );
  }

  
  /// Call this during app startup to load user configurations
  

  Future<void> playRadio(RadioStation station) async {
    final active = value.activeRadioStation;
    List<RadioStation> recentlyPlayed = List.of(value.recentlyPlayedStations);

    if (active != null) {
      recentlyPlayed = recentlyPlayed.where((s) => s.id != active.id).toList();
      recentlyPlayed.add(active);
    }

    value = value.copyWith(
      currentTrack: null, 
      isPlaying: false,
      isBuffering: true,
      activeRadioStation: station,
      mode: PlayerMode.radio,
      recentlyPlayedStations: recentlyPlayed
    );

    try {

      // await WakelockPlus.enable(); 
      // await _powerManager.lockWifi();

      await _audioService.playRadio(station);
      
      // 2. Open up the core media link
      // await _player.stop();
      // await _player.open(Media(station.url), play: true);

      value = value.copyWith(isPlaying: true, isBuffering: false);
    } catch (e) {
      // await WakelockPlus.disable();
      debugPrint("Streaming error: $e");
    }
  }

  Future<void> playTrack(Track track, { bool force = false }) => _audioService.playTrack(track, force);
  Future<void> playNext() => _audioService.playNext();
  Future<void> playPrevious() => _audioService.playPrevious();
  Future<void> seek(Duration position) => _audioService.seek(position);

  Future<void> playTracks(TrackList tracks) => _audioService.playTracks(tracks);
  void removeFromQueue(Track track) => _audioService.removeTrack(track);

  void togglePlayPause() => _audioService.togglePlay();
  void toggleVideoPanel() => value = value.copyWith(showVideoPanel: !value.showVideoPanel);

  Future<void> toggleQueueMode() async {
    final queueMode = await _audioService.toggleQueueMode();
    value = value.copyWith(isQueueModeEnabled: queueMode);
  }

  Future<void> toggleRepeatMode() async {
    final repeatMode = await _audioService.toggleRepeatMode();
    value = value.copyWith(repeatMode: repeatMode ? RepeatMode.all : RepeatMode.none);
  }

  Future<void> toggleShuffleMode() async {
    final shuffleMode = await _audioService.toggleShuffleMode();
    value = value.copyWith(isShuffleEnabled: shuffleMode);
  }


  void clearQueue() {
    _audioService.clearQueue();

    value = value.copyWith(queueTracks: []);
  }

  Future<void> requestBatteryExemption() async {
    if (await Permission.ignoreBatteryOptimizations.isDenied) {
      // This opens the system settings panel for the user to white-list your player
      await Permission.ignoreBatteryOptimizations.request();
    }
  }

  // void _handleRemotePlayerLoss(RemotePlayer missingPlayer) {
  //   // If the phone is actively streaming an HTTP track, completely ignore 
  //   // what the broken Android NSD socket says.
  //   if (isPlaying) {
  //     print('# NSD Link: Phone is asleep/playing. Ignoring multicast socket drop.');
  //     return; 
  //   }

  //   // If we are completely idle and a player goes missing, it means 
  //   // the remote app was actually closed, so we can clean up safely.
  //   final remoteSignature = '${missingPlayer.host}:${missingPlayer.port}';
    
  //   if (value.queue.isNotEmpty) {
  //     value = value.copyWith(
  //       queue: value.queue.where((t) => !t.path.contains(remoteSignature)).toList(),
  //     );
  //   }
  // }

  bool _enableVideo(bool enable) {

    if (enable) {
      videoController ??= VideoController(
        _audioService.player,
        // configuration: VideoControllerConfiguration(
        //   enableHardwareAcceleration: !Platform.isLinux, 
        // )
      );
    }
    else {
      videoController = null;
    }

    return enable;
  }
}

