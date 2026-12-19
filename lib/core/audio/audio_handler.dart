import 'package:flutter/foundation.dart';
import 'package:media_kit/media_kit.dart' hide Track;

import 'package:audio_service/audio_service.dart';
import 'package:radio_player/radio_player.dart' as radio;

import '../log.dart';

import '../../shared/models/track.dart';
import '../../shared/models/radio_station.dart';

import 'audio_service_interface.dart';

typedef RadioPlayer = radio.RadioPlayer;
typedef RadioPlaybackState = radio.PlaybackState;

class PlayerAudioHandler extends BaseAudioHandler with QueueHandler, SeekHandler {
  final PlayerAudioServiceInterface _service;

  PlayerAudioHandler(PlayerAudioServiceInterface service): _service = service {

    final player = service.player;
    
    player.stream.position.listen((Duration pos) => playbackState.add(playbackState.value.copyWith(updatePosition: pos)));
    player.stream.buffer.listen((Duration pos) => playbackState.add(playbackState.value.copyWith(bufferedPosition: pos)));
  }

  /// Sets the operational target mode context 
 

  /// New public method to bridge your PlayerNotifier updates safely
  void setNewMediaItem(MediaItem item) {
    mediaItem.add(item);
  }

  void setRadioMode() {
    playbackState.add(PlaybackState(
      controls: [
        //isPlaying ? MediaControl.pause : MediaControl.play,
        MediaControl.pause,
        MediaControl.stop,
      ],
      androidCompactActionIndices: const [0, 1],
      // CRITICAL: Force ready state so Android doesn't throttle the background socket
      processingState: AudioProcessingState.ready, 
      playing: true,
      updatePosition: Duration.zero,
    ));
  }

  void setTrack(Track track) {

    debugPrint('[AUDIO HANDLER] set track: ${track.title}');

    setNewMediaItem(MediaItem(
      id: track.path,
      album: track.album ?? "Local Collection",
      title: track.title,
      artist: track.artist,
      duration: Duration(milliseconds: track.duration),
    ));
  }

  void setStation(RadioStation station) {
    setNewMediaItem(MediaItem(
      id: station.url,
      album: "Live Radio",
      title: station.name,
      artist: "Online Stream",
      duration: null, 
    ));
  }

  void setPlayerMode() {
    playbackState.add(
      PlaybackState(
        controls: [
          MediaControl.skipToPrevious,
          //isPlaying ? MediaControl.pause : MediaControl.play,
          MediaControl.pause,
          MediaControl.stop,
          MediaControl.skipToNext,
        ],
        androidCompactActionIndices: const [1],
        // processingState: isBuffering
        //     ? AudioProcessingState.buffering
        //     : AudioProcessingState.ready,
        //playing: true,
        // updatePosition: player.state.position,
        // bufferedPosition: player.state.buffer,
      ),
    );
  }

  void setPlaying(bool playing) {
    playbackState.add(playbackState.value.copyWith(
      playing: playing
    ));
  }

  void setState(AudioProcessingState state) {
     playbackState.add(playbackState.value.copyWith(
      processingState: state
    ));
  }
  
  @override
  Future<void> play() => _service.play();

  @override
  Future<void> pause() => _service.pause();

  @override
  Future<void> stop() => _service.stop();

  @override
  Future<void> skipToNext() => _service.playNext();

  @override
  Future<void> skipToPrevious() => _service.playPrevious();

  
}
