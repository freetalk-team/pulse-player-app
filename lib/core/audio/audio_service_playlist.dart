import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:media_kit/media_kit.dart' as player;
import 'package:audio_service/audio_service.dart';
import 'package:radio_player/radio_player.dart' as radio;
import 'package:shared_preferences/shared_preferences.dart';

import '../../shared/models/track.dart';
import '../../shared/models/radio_station.dart';

import 'audio_handler.dart';
import 'player_mode.dart';

enum PlaybackState { stopped, paused, playing, buffering }


typedef RadioPlayer = radio.RadioPlayer;
typedef RadioPlaybackState = radio.PlaybackState;

typedef MusicPlayer = player.Player;
typedef MusicPlayerMedia = player.Media;
typedef MusicPlayerPlaylist = player.Playlist;
typedef MusicPlayerPlaylistMode = player.PlaylistMode;

class TrackChangeEvent {
  final Track? current;
  final List<Track> queue;

  TrackChangeEvent({
    this.current,
    required this.queue,
  });
}

abstract interface class Playlist {
  Future<void> playNext();
  Future<void> playPrevious();

  // Future<void> setRepeat(bool enable);

  // Future<void> addTrack(Track track, bool play);

  // void onPlaylistChange(MusicPlayerPlaylist playlistState);
  //void onTrackCompleted();

  // set repeat(bool enable);
  bool get hasMore;
  int get queueIndex;

}

final Random random = Random();

class ShufflePlaylist implements Playlist {
  final MusicPlayer player;
  final PlayerAudioHandler handler;
  final List<Track> queue;

  //final void Function(MusicPlayerPlaylist) onPlaylistChange;
  final StreamController<TrackChangeEvent> trackChange;
  // final void Function() onEnd;

  final Set<int> _played = {};

  // bool _repeat = false;
  int _queueIndex = 0;

  ShufflePlaylist({
    required this.player,
    required this.handler,
    required this.queue,
    // required this.onPlaylistChange,
    required this.trackChange,
    // required this.onEnd,
    queueIndex = 0,
    // repeat = false
  }) : _queueIndex = queueIndex;

  bool get hasMore => _played.length < queue.length;

  // @override
  // set repeat(bool enable) => _repeat = enable;

  @override
  int get queueIndex => _queueIndex;

  @override
  Future<void> playNext() => _playNext();

  @override
  Future<void> playPrevious() => player.previous();

  // @override
  // void onPlaylistChange(MusicPlayerPlaylist playlistState) {
  //   final current = _emitTrackChange();
  //   handler.setTrack(current);
  // }

  // @override
  // void onTrackCompleted() {

  //   if (!hasMore && !_repeat) {
  //       onEnd();
  //       return;
  //   }

  //   _playNext();
  // }

  Future<void> _playNext() async {
    if (!hasMore) {
        _played..clear()..add(_queueIndex);
    }

    final remainingIndexes = List.generate(queue.length, (i) => i)
      .where((i) => !_played.contains(i)).toList();

    _queueIndex = remainingIndexes[random.nextInt(remainingIndexes.length)];
    _played.add(_queueIndex);

    await player.open(MusicPlayerMedia(queue[_queueIndex].path));

    _emitTrackChange();
  }
  
  Track _emitTrackChange() {

    final current = queue[_queueIndex];
    final q = _played.length == queue.length && _repeat
      ? queue.asMap()
          .entries
          .where((entry) => entry.key != _queueIndex)
          .map((entry) => entry.value)
          .toList()
      : queue
          .asMap()
          .entries
          .where((entry) => !_played.contains(entry.key))
          .map((entry) => entry.value)
          .toList();

    trackChange.add(TrackChangeEvent(queue: q, current: current));

    return current;
  }
}

class SequentialPlaylist implements Playlist {
  final MusicPlayer player;
  final PlayerAudioHandler handler;
  final List<Track> queue;

  //final void Function(MusicPlayerPlaylist) onPlaylistChange;
  final StreamController<TrackChangeEvent> trackChange;
  //final void Function() onEnd;

  int _queueIndex = 0;
  //bool _repeat = false;

  SequentialPlaylist({
    required this.player,
    required this.handler,
    required this.queue,
    // required this.onPlaylistChange,
    required this.trackChange,
    required this.onEnd,
    queueIndex = 0,
    repeat = false
  }) : _repeat = repeat, _queueIndex = queueIndex;

  @override
  bool get hasMore => queueIndex < queue.length - 1;

  // @override
  // set repeat(bool enable) => _repeat = enable;

  @override
  int get queueIndex => _queueIndex;

  @override
  Future<void> playNext() => _playNext();

  @override
  Future<void> playPrevious() => player.previous();

  // @override
  // void onPlaylistChange(MusicPlayerPlaylist playlistState) {
  //   final current = _emitTrackChange();
  //   handler.setTrack(current);
  // }

  // @override
  // void onTrackCompleted() {

  //   if (!hasMore && !_repeat) {
  //       onEnd();
  //       return;
  //   }

  //   _playNext();
  // }

  Future<void> _playNext() async {
    if (!hasMore) {
        _queueIndex = 0;
    }

    await player.open(MusicPlayerMedia(queue[_queueIndex++].path));

    _emitTrackChange();
  }
  
  Track _emitTrackChange() {

    final current = queue[_queueIndex];
    final q = hasMore
      ? queue.sublist(_queueIndex)
      : queue.sublist(0, queue.length - 1);

    trackChange.add(TrackChangeEvent(queue: q, current: current));

    return current;
  }
}

class PlayerAudioService {
  static final PlayerAudioService instance = PlayerAudioService._internal();

  final MusicPlayer _player = MusicPlayer();
  late final PlayerAudioHandler _handler;

  final List<Track> _queue = [];

  late Playlist _playlist;

  PlaybackState _state = PlaybackState.stopped;
  PlayerMode _mode = PlayerMode.track;
  
  bool _queueMode = false;
  bool _shuffleMode = false;
  bool _repeatMode = false;


  MusicPlayer get player => _player;

  bool get queueMode => _queueMode;
  bool get shuffleMode => _shuffleMode;
  bool get repeatMode => _repeatMode;

  final _trackChange = StreamController<TrackChangeEvent>.broadcast();
  Stream<TrackChangeEvent> get track => _trackChange.stream;

  final _stateChange = StreamController<PlaybackState>.broadcast();
  Stream<PlaybackState> get state => _stateChange.stream;

  final _modeChange = StreamController<PlayerMode>.broadcast();
  Stream<PlayerMode> get mode => _modeChange.stream;

  static const _keyQueueMode = 'player_queue_mode';
  static const _keyShuffleMode = 'player_shuffle_mode';
  static const _keyRepeatMode = 'player_repeat_mode';

  PlayerAudioService._internal() {
    _player.stream.playing.listen((bool isPlaying) async {

      debugPrint('[PLAYER SERVICE] state change: playing=$isPlaying');

      switch (_state) {
        case PlaybackState.stopped:
        if (!isPlaying) {
          _stateChange.add(PlaybackState.stopped);
          _handler.setPlaying(false);
        }
        break;

        case PlaybackState.paused:
        if (!isPlaying) {
          _stateChange.add(PlaybackState.paused);
          _handler.setPlaying(false);
        }
        break;

        case PlaybackState.playing:
        if (isPlaying) {
          _stateChange.add(PlaybackState.playing);
          _handler.setPlaying(true);
        }
        break;

        default:
        break;
      }

    });

    _player.stream.buffering.listen((bool isBuffering) {

      debugPrint('[PLAYER SERVICE] state change: buffering=$isBuffering');

      if (_state == PlaybackState.playing) {

        if (isBuffering) {
          _stateChange.add(PlaybackState.buffering);
          _handler.setState(AudioProcessingState.buffering);
        }
        else {
          _stateChange.add(PlaybackState.playing);
          _handler.setState(AudioProcessingState.ready);
        }

      }
    });

    _player.stream.playlist.listen((playlistState) {
      // debugPrint('[PLAYER] playlist state change: ${_player.state.shuffle} => ${playlistState.index} ${playlistState.medias.map((i) => p.basename(i.uri)).toString()}');

      final lines = playlistState.medias.asMap().entries.map((entry) {
        final marker = entry.key == playlistState.index ? '>' : ' ';
        return '$marker ${p.basename(entry.value.uri)}';
      }).join('\n');

      debugPrint(
        '[PLAYER] playlist state change: shuffle=${_player.state.shuffle}\n$lines'
      );

      _playlist.onPlaylistChange(playlistState);
    });

    _player.stream.completed.listen((isCompleted) {
      debugPrint('[PLAYER] track state change: completed=$isCompleted');

      if (isCompleted) {
        _playlist.onTrackCompleted();
      }
    });
  }

  Future<void> init() async {
    
    _handler = await AudioService.init(
      builder: () => PlayerAudioHandler(_player),
      config: const AudioServiceConfig(
        androidNotificationChannelId: 'io.sipme.pulse_player.playback',
        androidNotificationChannelName: 'Pulse Player Media Playback',
        androidNotificationOngoing: true, // Prevents background swipes while active
        androidShowNotificationBadge: true,
      ),
    );

    await initPreferences();
    await _createPlaylist(0);
  }

  Future<void> initPreferences() async {
    final prefs = await SharedPreferences.getInstance();

    // 1. Read values from local disk layout (falling back to defaults if empty)
    _queueMode = prefs.getBool(_keyQueueMode) ?? false;
    _shuffleMode = prefs.getBool(_keyShuffleMode) ?? false;
    _repeatMode = prefs.getBool(_keyRepeatMode) ?? false;
  }

  void dispose() {
    _player.dispose();
    _trackChange.close();
  }

  Future<void> playNext() => _playlist.playNext();
  Future<void> playPrevious() => _playlist.playPrevious();
  Future<void> seek(Duration position) => _player.seek(position);

  Future<void> playRadio(RadioStation station) async {

    if (_mode != PlayerMode.radio) {
      _player.stop();

      _mode = PlayerMode.radio;
      _modeChange.add(_mode);

      _handler.setRadioMode();
    }

    _state = PlaybackState.playing;

    await RadioPlayer.setStation(
        title: station.name,
        url: station.url,
    );

    await RadioPlayer.play();

    _handler.setStation(station);
  }

  Future<void> playTrack(Track track, bool force) async {

    if (_mode != PlayerMode.track) {
      await RadioPlayer.reset();

      _state = PlaybackState.stopped;

      _mode = PlayerMode.track;
      _modeChange.add(_mode);

      _handler.setPlayerMode();
    }

    final play = _state == PlaybackState.stopped;

    _state = PlaybackState.playing;

    if (_queueMode) {
      //await _playlist.addTrack(track, play);

      _queue.add(track);

      if (play) await _player.open(MusicPlayerMedia(track.path));

    }
    else {
      await _playTrack(track);
    }
  }

  Future<void> play() async {
    if (_mode == PlayerMode.radio) {
      await RadioPlayer.play();
    } else {
      await player.play();
    }
  }

  Future<void> stop() async {
    debugPrint('[AUDIO SERVICE]: stop');

    if (_mode == PlayerMode.radio) {
      await RadioPlayer.reset();
    } else {
      await player.stop();
    }

    _handler.stop();
  }

  Future<void> pause() async {
    if (_mode == PlayerMode.radio) {
      await RadioPlayer.pause();
    } else {
      await player.pause();
    }

    _handler.pause();
  }

  Future<bool> toggleQueueMode() async {

    _queueMode = !_queueMode;
    
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_keyQueueMode, _queueMode);

    return _queueMode;
  }

  Future<bool> toggleRepeatMode() async {

    _repeatMode = !_repeatMode;
    
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_keyRepeatMode, _repeatMode); // Stores integer mapping of Enum (0, 1, 2)

    _playlist.repeat = _repeatMode;
  
    return _repeatMode;
  }

  Future<bool> toggleShuffleMode() async {
   
    _shuffleMode = !_shuffleMode;
    
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_keyShuffleMode, _shuffleMode);

    //await _player.setShuffle(_shuffleMode);

    await _createPlaylist(_playlist.queueIndex);

    return _shuffleMode;
  }

  void onEnd() {

  }

  Future<void> _createPlaylist(int queueIndex) async {


    _playlist = _shuffleMode
      ? ShufflePlaylist(
          player: _player, 
          handler: _handler, 
          queue: _queue, 
          trackChange: _trackChange, 
          onEnd: onEnd,
          repeat: _repeatMode,
          queueIndex: queueIndex
        )
      : SequentialPlaylist(
          player: _player, 
          handler: _handler, 
          queue: _queue, 
          trackChange: _trackChange, 
          onEnd: onEnd,
          repeat: _repeatMode,
          queueIndex: queueIndex
        );
  }

  Future<void> _playTrack(Track track) async {

    _state = PlaybackState.playing;

    await _player.open(MusicPlayerMedia(track.path), play: true);

    _handler.setTrack(track);
  }

  // Track? _emitTrackChange() {
  //   if (_queue.isEmpty) {
  //     _trackChange.add(TrackChangeEvent(queue: [], current: null));
  //     return null;
  //   }

  //   final queue = _queue.sublist(_queueIndex + 1);
  //   final current = _queue[_queueIndex];

  //   _trackChange.add(TrackChangeEvent(queue: queue, current: current));

  //   return current;
  // }
}

// class SequentialInternalQueueExecutor implements Playlist {
//   final MusicPlayer player;
//   final PlayerAudioHandler handler;
//   final List<Track> queue;

//   //final void Function(MusicPlayerPlaylist) onPlaylistChange;
//   final StreamController<TrackChangeEvent> trackChange;
//   final void Function() onEnd;

//   bool _repeat = false;
//   int _queueIndex = -1;

//   // set repeat(bool enable) => _repeat = enable;

//   SequentialInternalQueueExecutor({
//     required this.player,
//     required this.handler,
//     required this.queue,
//     // required this.onPlaylistChange,
//     required this.trackChange,
//     required this.onEnd,
//   });

//   bool get isRpeatMode => player.state.playlistMode != MusicPlayerPlaylistMode.none;

//   @override
//   set repeat(bool enable) => _repeat = enable;

//   @override
//   Future<void> playNext() => player.next();

//   @override
//   Future<void> playPrevious() => player.previous();

//   // @override
//   // Future<void> setRepeat(bool enable) => player.setPlaylistMode(enable ? MusicPlayerPlaylistMode.loop : MusicPlayerPlaylistMode.none);

//   @override
//   Future<void> addTrack(Track track, bool play) async {
//     queue.add(track);

//     final media = MusicPlayerMedia(track.path);

//     if (play && queue.length == 1) {
//       await player.open(media);
//     }
//     else {
//       await player.add(media);
//     }
//   }

//   @override
//   void onPlaylistChange(MusicPlayerPlaylist playlistState) {
//     if (_queueIndex != playlistState.index) {
//       _queueIndex = playlistState.index;
//       _onTrackChange();
//     }
//     else {
//       _emitTrackChange();
//     }
//   }

//   @override
//   void onTrackCompleted() {
//     if (_queueIndex == queue.length - 1) {
//       if (player.state.playlistMode == MusicPlayerPlaylistMode.none) {
//         onEnd();
//       }
//     }
//   }

//   void _onTrackChange() {
//     final track = _emitTrackChange();
//     handler.setTrack(track);
//   }

//   Track _emitTrackChange() {

//     final q = _queueIndex == queue.length - 1 && isRpeatMode
//       ? queue.sublist(0, _queueIndex)
//       : queue.sublist(_queueIndex + 1);

//     final current = queue[_queueIndex];

//     trackChange.add(TrackChangeEvent(queue: q, current: current));

//     return current;
//   }
// }

