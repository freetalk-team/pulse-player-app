import 'dart:async';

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

class PlayerAudioService {
  static final PlayerAudioService instance = PlayerAudioService._internal();

  final MusicPlayer _player = MusicPlayer();
  late final PlayerAudioHandler _handler;

  List<Track> _queue = [];
  int _queueIndex = -1;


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

      // debugPrint('[PLAYER SERVICE] state change: playing=$isPlaying');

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

      // debugPrint('[PLAYER SERVICE] state change: buffering=$isBuffering');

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

      if (_state != PlaybackState.playing) return;

      if (_queueIndex != playlistState.index) {
        _queueIndex = playlistState.index;

        final current = _emitTrackChange();

        if (current != null) {
          _handler.setTrack(current);
        }
      }
    });

    _player.stream.completed.listen((isCompleted) {
      debugPrint('[PLAYER] track state change: completed=$isCompleted');

      if (isCompleted) {

        // if (_queueIndex == _queue.length - 1 && !_repeatMode) {
        //   _state = PlaybackState.stopped;
        //   _queue = [];
        //   _queueIndex = -1;

        //   _player.open(
        //     MusicPlayerPlaylist([]),
        //     play: false,
        //   );

        //   _emitTrackChange();
        //   _stateChange.add(PlaybackState.stopped);

        //   _handler.setPlaying(false);
        //   _handler.setState(AudioProcessingState.idle);
        // }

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

    final mode = _repeatMode ? MusicPlayerPlaylistMode.loop : MusicPlayerPlaylistMode.none;

    await _player.setPlaylistMode(mode);
    await _player.setShuffle(_shuffleMode);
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

  Future<void> playNext() => _player.next();
  Future<void> playPrevious() => _player.previous();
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

    if (_queueMode) {

      _queue.add(track);

      switch (_state) {
        case PlaybackState.stopped:
        await _playTrack(track);
        break;

        case PlaybackState.paused:
        break;

        case PlaybackState.playing:
        await _player.add(MusicPlayerMedia(track.path));

        _emitTrackChange();
        break;

        default:
        break;
      }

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
  
    return _repeatMode;
  }

  Future<bool> toggleShuffleMode() async {
   
    _shuffleMode = !_shuffleMode;
    
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_keyShuffleMode, _shuffleMode);

    await _player.setShuffle(_shuffleMode);

    return _shuffleMode;
  }


  Future<void> _playTrack(Track track) async {

    _state = PlaybackState.playing;

    _queueIndex = -1;
    _queue = [track];

    await _player.open(MusicPlayerMedia(track.path), play: true);


    //_handler.setPlaying(true);
    //_handler.setTrack(track);
  }

  Track? _emitTrackChange() {
    if (_queue.isEmpty) {
      _trackChange.add(TrackChangeEvent(queue: [], current: null));
      return null;
    }

    final queue = _queue.sublist(_queueIndex + 1);
    final current = _queue[_queueIndex];

    _trackChange.add(TrackChangeEvent(queue: queue, current: current));

    return current;
  }
}