import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:media_kit/media_kit.dart' as player;
import 'package:audio_service/audio_service.dart';
import 'package:radio_player/radio_player.dart' as radio;
import 'package:shared_preferences/shared_preferences.dart';

import '../../shared/models/track.dart';
import '../../shared/models/radio_station.dart';

import '../database/local_database.dart';

import 'audio_service_interface.dart';
import 'audio_handler.dart';
import 'player_mode.dart';
import 'playlist.dart';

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

class PlayerAudioService implements PlayerAudioServiceInterface {
  static final PlayerAudioService instance = PlayerAudioService._internal();

  final MusicPlayer _player = MusicPlayer();
  late final PlayerAudioHandler _handler;

  final TrackList _tracks = [];

  late Playlist _playlist;

  PlaybackState _state = PlaybackState.stopped;
  PlayerMode _mode = PlayerMode.initial;
  
  bool _queueMode = false;
  bool _shuffleMode = false;
  bool _repeatMode = false;

  @override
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

      debugPrint('[PLAYER SERVICE] playlist state change: shuffle=${_player.state.shuffle}\n${formatQueue(playlistState)}');

      _playlist.onPlaylistChange(playlistState);
    });

    _player.stream.completed.listen((isCompleted) {
      debugPrint('[PLAYER SERVICE] track state change: completed=$isCompleted');

      if (isCompleted) {
        if (_tracks.isNotEmpty && (_playlist.hasMore || _repeatMode)) {
          _playlist.onTrackCompleted();
        }
        else {
          _state = PlaybackState.stopped;
          _handler.setPlaying(false);
          _stateChange.add(PlaybackState.stopped);
          _trackChange.add(TrackChangeEvent(queue: [], current: null));

          _player.stop();
        }
      }
    });
  }

  Future<void> init() async {
    
    _handler = await AudioService.init(
      builder: () => PlayerAudioHandler(this),
      config: const AudioServiceConfig(
        androidNotificationChannelId: 'io.sipme.pulse_player.playback',
        androidNotificationChannelName: 'Pulse Player Media Playback',
        androidNotificationOngoing: true, // Prevents background swipes while active
        androidShowNotificationBadge: true,
      ),
    );

    await initPreferences();
    await _createPlaylist(0);

    await _player.setPlaylistMode(_repeatMode 
      ? MusicPlayerPlaylistMode.loop 
      : MusicPlayerPlaylistMode.none);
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

  @override
  Future<void> playNext() async {
    if (_repeatMode || _playlist.hasMore) {
      await _playlist.playNext();
    }
  }

  @override
  Future<void> playPrevious() => _playlist.playPrevious();

  Future<void> seek(Duration position) => _player.seek(position);

  Future<void> playRadio(RadioStation station) async {

    await _checkMode(PlayerMode.radio);

    _state = PlaybackState.playing;

    await RadioPlayer.setStation(
        title: station.name,
        url: station.url,
    );

    await RadioPlayer.play();

    _handler.setStation(station);
  }

  Future<void> playTrack(Track track, bool force) async {

    await _checkMode(PlayerMode.track);

    debugPrint('[PLAYER SERVICE] play track: $_state, force=$force, ${track.title}');

    final play = _state == PlaybackState.stopped || force;

    _state = PlaybackState.playing;

    if (_queueMode) {
      if (play) {
        await _playlist.playTrack(track);
      }
      else {
        _playlist.addTrack(track);
      }
    }
    else {
      // await _player.open(MusicPlayerMedia(track.path), play: true);
      
      // _handler.setTrack(track);

      await _playlist.playTrack(track);
    }
  }

  Future<void> playTracks(TrackList tracks) async {
    if (tracks.isEmpty) return;

    await _checkMode(PlayerMode.track);

    debugPrint('[PLAYER SERVICE] play tracks: $_state');

    final isStopped = _state == PlaybackState.stopped;

     _state = PlaybackState.playing;

    if (isStopped || !_queueMode) {
      await _playlist.playTracks(tracks);
    }
    else {
      _playlist.addTracks(tracks);
    }
  }

  void removeTrack(Track track) => _playlist.removeTrack(track);

  @override
  Future<void> play() async {
    _state = PlaybackState.playing;

    if (_mode == PlayerMode.radio) {
      await RadioPlayer.play();

      _handler.setPlaying(true);
      _stateChange.add(PlaybackState.playing);

    } else {
      await player.play();
    }

  }

  @override
  Future<void> stop() async {
    debugPrint('[AUDIO SERVICE]: stop');

    if (_mode == PlayerMode.radio) {
      await RadioPlayer.reset();
    } else {
      await player.stop();
    }

    //_handler.stop();
  }

  @override
  Future<void> pause() async {

    _state = PlaybackState.paused;

    if (_mode == PlayerMode.radio) {
      await RadioPlayer.pause();

      _handler.setPlaying(false);
      _stateChange.add(PlaybackState.paused);

    } else {
      await player.pause();
    }
  }

  @override
  Future<void> togglePlay() async {

    debugPrint('[PLAYER SERVICE] toggle play: $_state'); 

    if (_state == PlaybackState.playing) {
      await pause();
    }
    else if (_state == PlaybackState.paused) {
      await play();
    }
  }

  void clearQueue() {
    _tracks.clear();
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

    //_playlist.setRepeat(_repeatMode);
    await _player.setPlaylistMode(_repeatMode 
      ? MusicPlayerPlaylistMode.loop 
      : MusicPlayerPlaylistMode.none);

    _playlist.repeat = _repeatMode;
  
    return _repeatMode;
  }

  Future<bool> toggleShuffleMode() async {
   
    _shuffleMode = !_shuffleMode;
    
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_keyShuffleMode, _shuffleMode);

    //await _player.setShuffle(_shuffleMode);

    await _createPlaylist(_playlist.queueIndex + 1);

    return _shuffleMode;
  }
 
  void _onTrackChange(Track current, TrackList queue, bool changed) {

    debugPrint('[PLAYER SERVICE] on track change: ${current.title}');

    _trackChange.add(TrackChangeEvent(queue: queue, current: current));

    if (changed) {
      _handler.setTrack(current);
      updateStatistics(current);
    }

  }

  Future<void> _createPlaylist(int queueIndex) async {

    _playlist = _shuffleMode
      ? ShufflePlaylist(
          player: _player, 
          handler: _handler, 
          queue: _tracks, 
          onTrackChange: _onTrackChange,
          queueIndex: queueIndex,
          repeat: _repeatMode
        )
      : SequentialPlaylist(
          player: _player, 
          handler: _handler, 
          queue: _tracks,
          onTrackChange: _onTrackChange,
          queueIndex: queueIndex,
          repeat: _repeatMode
        );
  }
  
  Future<void> _checkMode(PlayerMode mode) async  {

    debugPrint('[PLAYER SERVICE] check mode: $_mode => $mode');

    if (_mode != mode) {

      if (_mode == PlayerMode.radio) {
        await RadioPlayer.reset();
      }
      else if (_mode == PlayerMode.track) {
        await _player.stop();
      }

      _state = PlaybackState.stopped;

      _mode = mode;
      _modeChange.add(_mode);

      if (mode == PlayerMode.radio) {
        _handler.setRadioMode();
      } else if (mode == PlayerMode.track) {
        _handler.setPlayerMode();
      }
    }
  }

  Future<void> updateStatistics(Track track) async {
    if (!track.isRemote) {
      await Database.instance.incrementTrackPlaybackStats(track.id);
    }
  }
}

String formatQueue(player.Playlist state) {
  return state.medias.asMap().entries.map((entry) {
      final marker = entry.key == state.index ? '>' : ' ';
      return '$marker ${p.basename(entry.value.uri)}';
    }).join('\n');
}