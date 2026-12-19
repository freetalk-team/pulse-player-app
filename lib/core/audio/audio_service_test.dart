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
    
    // 1. CLEAN UP: Simplified Playing Stream Listener
    _player.stream.playing.listen((bool isPlaying) {
      if (isPlaying) {
        _state = PlaybackState.playing;
        _stateChange.add(PlaybackState.playing);
        _handler.setPlaying(true);
        _handler.setState(AudioProcessingState.ready);
      } else {
        // Only treat as paused if it wasn't completely stopped by the user
        if (_state != PlaybackState.stopped) {
          _state = PlaybackState.paused;
          _stateChange.add(PlaybackState.paused);
          _handler.setPlaying(false);
        }
      }
    });

    _player.stream.buffering.listen((bool isBuffering) {
      if (_state == PlaybackState.playing) {
        if (isBuffering) {
          _stateChange.add(PlaybackState.buffering);
          _handler.setState(AudioProcessingState.buffering);
        } else {
          _stateChange.add(PlaybackState.playing);
          _handler.setState(AudioProcessingState.ready);
        }
      }
    });

    // 2. CRITICAL FIX: Robust playlist listener that maps URLs, not unstable array indices
    _player.stream.playlist.listen((playlistState) {
      if (_state == PlaybackState.stopped || playlistState.medias.isEmpty) return;

      final int nativePointerIndex = playlistState.index;
      if (nativePointerIndex < 0 || nativePointerIndex >= playlistState.medias.length) return;

      // Extract the absolute file path/URL currently handled by the C++ engine
      final String activeMediaUri = playlistState.medias[nativePointerIndex].uri;

      // Locate where this file lives inside our true master order array
      final int correctMasterIndex = _queue.indexWhere((t) => t.path == activeMediaUri);

      if (correctMasterIndex != -1 && _queueIndex != correctMasterIndex) {
        _queueIndex = correctMasterIndex;

        final current = _emitTrackChange();
        if (current != null) {
          _handler.setTrack(current);
        }
      }
    });

    _player.stream.completed.listen((isCompleted) {
      if (isCompleted) {
        // Check if we are at the end of our master track collection
        if (_queueIndex == _queue.length - 1 && !_repeatMode) {
          stopAllTrackPlayback();
        }
      }
    });
  }

  /// Wipe playlist states when collection naturally completes execution loops
  void stopAllTrackPlayback() {
    _state = PlaybackState.stopped;
    _queue = [];
    _queueIndex = -1;

    _player.open(MusicPlayerPlaylist([]), play: false);

    _emitTrackChange();
    _stateChange.add(PlaybackState.stopped);

    _handler.setPlaying(false);
    _handler.setState(AudioProcessingState.idle);
  }

  // ... (Keep init, initPreferences, dispose, playNext, playPrevious, seek, playRadio, play, stop, pause)

  // 3. CRITICAL FIX: Re-architected entry point for track execution sequences
  Future<void> playTrack(Track track, bool force, {List<Track>? fullContextCollection}) async {
    if (_mode != PlayerMode.track) {
      await RadioPlayer.reset();
      _state = PlaybackState.stopped;
      _mode = PlayerMode.track;
      _modeChange.add(_mode);
      _handler.setPlayerMode();
    }

    if (_queueMode) {
      // Append mode logic: add directly to running engines
      _queue.add(track);
      if (_state == PlaybackState.stopped) {
        await _openNewNativePlaylist([track], 0);
      } else {
        await _player.add(MusicPlayerMedia(track.path));
        _emitTrackChange();
      }
    } else {
      // Standard Context Mode: If user passes an album/playlist block, load everything together
      final List<Track> executionList = fullContextCollection ?? [track];
      final int clickIndex = executionList.indexWhere((t) => t.id == track.id);
      final int safeStartIndex = clickIndex != -1 ? clickIndex : 0;

      await _openNewNativePlaylist(executionList, safeStartIndex);
    }
  }

  /// Internal utility that ensures shuffle settings apply correctly to new lists
  Future<void> _openNewNativePlaylist(List<Track> targetTracks, int targetIndex) async {
    _state = PlaybackState.playing;
    _queue = List.from(targetTracks);
    _queueIndex = targetIndex;

    // Convert our standard track collection directly into media objects
    final mediaList = _queue.map((t) => MusicPlayerMedia(t.path)).toList();

    // Open as a coherent playlist sequence so media_kit knows what can be shuffled next
    await _player.open(
      MusicPlayerPlaylist(mediaList, index: targetIndex),
      play: true,
    );

    // Re-assert our user shuffle choice instantly on the freshly initialized C++ pipeline
    await _player.setShuffle(_shuffleMode);
  }

  Track? _emitTrackChange() {
    if (_queue.isEmpty || _queueIndex == -1) {
      _trackChange.add(TrackChangeEvent(queue: [], current: null));
      return null;
    }

    final currentTrack = _queue[_queueIndex];
    // Split the remaining items following chronological index layouts
    final upcomingQueue = _queue.sublist(_queueIndex + 1);

    _trackChange.add(TrackChangeEvent(queue: upcomingQueue, current: currentTrack));
    return currentTrack;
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

  
}