import 'package:audio_service/audio_service.dart';
import 'package:media_kit/media_kit.dart'; 


class PlayerAudioHandler extends BaseAudioHandler with QueueHandler, SeekHandler {
  final Player player;

  PlayerAudioHandler(this.player) {
    player.stream.playing.listen((bool isPlaying) {
      _updatePlaybackState();
    });

    player.stream.buffering.listen((bool isBuffering) {
      _updatePlaybackState();
    });

    player.stream.position.listen((Duration pos) {
      playbackState.add(playbackState.value.copyWith(
        updatePosition: pos,
      ));
    });
  }

  
  @override
  Future<void> play() async => player.play();

  @override
  Future<void> pause() async => player.pause();

  @override
  Future<void> stop() async {
    await player.stop();
    playbackState.add(playbackState.value.copyWith(
      playing: false,
      processingState: AudioProcessingState.idle,
    ));
  }

  @override
  Future<void> seek(Duration position) async => player.seek(position);

  void _updatePlaybackState() {
    final isPlaying = player.state.playing;
    final isBuffering = player.state.buffering;

    AudioProcessingState state = AudioProcessingState.ready;
    if (isBuffering) state = AudioProcessingState.buffering;
    if (!isPlaying && player.state.position == Duration.zero) state = AudioProcessingState.idle;

    playbackState.add(PlaybackState(
      controls: [
        MediaControl.skipToPrevious,
        isPlaying ? MediaControl.pause : MediaControl.play,
        MediaControl.stop,
        MediaControl.skipToNext,
      ],
      systemActions: const {
        MediaAction.seek,
        MediaAction.seekForward,
        MediaAction.seekBackward,
      },
      androidCompactActionIndices: const [],
      processingState: state,
      playing: isPlaying,
      updatePosition: player.state.position,
      bufferedPosition: player.state.buffer,
      speed: 1.0,
    ));
  }
}


// class RadioAudioHandler extends BaseAudioHandler with QueueHandler, SeekHandler {
//   // final Player _player = Player(); // Your media player engine
//   final Player _player; // Your media player engine


//   RadioAudioHandler({
//     required Player player
//   }) : _player = player {

//     // Forward internal player state changes back out to the OS system notification
//     _player.stream.playing.listen((bool isPlaying) {
//       playbackState.add(playbackState.value.copyWith(
//         playing: isPlaying,
//         controls: [
//           isPlaying ? MediaControl.stop : MediaControl.play,
//         ],
//       ));
//     });
//   }

//   @override
//   Future<void> play() async {
//     _player.play();
//   }

//   @override
//   Future<void> stop() async {
//     await _player.stop();
//     // This removes the persistent media notification when fully stopped
//     playbackState.add(playbackState.value.copyWith(
//       playing: false,
//       processingState: AudioProcessingState.idle,
//     ));
//   }

//   /// Custom function to change radio stations and update lockscreen UI text
//   Future<void> playRadioStation(String streamUrl, String stationName) async {
//     // 1. Tell the OS lockscreen notification what is currently playing
//     mediaItem.add(MediaItem(
//       id: streamUrl,
//       album: "Online Radio",
//       title: stationName,
//       artist: "Live Stream",
//       // Radio has no fixed end runtime
//       duration: null, 
//     ));

//     // 2. Set the data source on your media engine
//     playbackState.add(playbackState.value.copyWith(
//       processingState: AudioProcessingState.buffering,
//     ));
    
//     await _player.open(Media(streamUrl));
//   }
// }
