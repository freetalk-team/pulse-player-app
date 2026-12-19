import 'dart:math';

import 'package:flutter/rendering.dart';
import 'package:media_kit/media_kit.dart' as p;
import 'audio_handler.dart';

import '../../shared/models/track.dart';

typedef MediaPlaylist = p.Playlist;

abstract interface class Playlist {

  bool get hasMore;
  int get queueIndex;

  set repeat(bool enable);

  Future<void> playTrack(Track track);
  Future<void> playTracks(TrackList tracks);

  Future<void> playNext();
  Future<void> playPrevious(); 

  void addTrack(Track track,);
  void addTracks(TrackList tracks);

  void removeTrack(Track track);

  // void setRepeat(bool enable);

  void onTrackCompleted();
  void onPlaylistChange(MediaPlaylist playlist);
}

abstract class PlaylistBase implements Playlist {
  final p.Player player;
  final PlayerAudioHandler handler;
  final TrackList queue;
  final void Function(Track current, TrackList queue, bool changed) onTrackChange;

  int _queueIndex = 0;
  bool _repeat = false;

  PlaylistBase({
    required this.player,
    required this.handler,
    required this.queue,
    required this.onTrackChange,
    queueIndex = 0,
    repeat = false
  }) : _queueIndex = queueIndex, _repeat = repeat;

  Track get current => queue[_queueIndex];

  @override
  int get queueIndex => _queueIndex;

  @override
  set repeat(bool enable) => _repeat = enable;

  @override
  Future<void> playTrack(Track track) => playTracks([track]);

  @override
  void addTrack(Track track) => addTracks([track]);

  @override
  void addTracks(TrackList tracks) {
    final newTracks = _filter(tracks);
    queue.addAll(newTracks);

    _emitTrackChange();
  }

  // @override
  // void setRepeat(bool enable) {
  //   repeat = enable;
  // }

  @override
  void onTrackCompleted() => playNext();

  @override
  void onPlaylistChange(MediaPlaylist playlist) {

  }

  TrackList _getQueue();

  Future<void> _play() async {
    await player.open(p.Media(current.path));
    _emitTrackChange(changed: true);
  }
  
  void _emitTrackChange({ bool changed = false }) {
    final q = _getQueue(); 

    onTrackChange(current, q, changed);
  }

  TrackList _filter(TrackList tracks) {
    return tracks.where((i) => ! queue.contains(i)).toList();
  }
}

final Random random = Random();

class ShufflePlaylistSimple extends PlaylistBase {

  final Set<int> _played = {};

  ShufflePlaylistSimple({
    required super.player,
    required super.handler,
    required super.queue,
    required super.onTrackChange,
    super.queueIndex = 0,
    super.repeat = false
  });


  @override
  bool get hasMore => queue.isNotEmpty && _played.length < queue.length;

  @override
  Future<void> playTrack(Track track) async {

    int idx = queue.indexOf(track);
    if (idx == -1) {
      queue.add(track);
      idx = queue.length - 1;
    }

    _played.add(idx);
    _queueIndex = idx;

    await _play();
  }

  @override
  Future<void> playTracks(TrackList tracks) async {
    final newTracks = _filter(tracks);
    queue.addAll(newTracks);

    _played.add(_queueIndex++);

    await _play();
  }

  @override
  Future<void> playNext() async {
    if (!hasMore) {
        _played..clear()..add(_queueIndex);
    }

    final remainingIndexes = List.generate(queue.length, (i) => i)
      .where((i) => !_played.contains(i)).toList();

    _queueIndex = remainingIndexes[random.nextInt(remainingIndexes.length)];
    _played.add(_queueIndex);

    await _play();
  }

  @override
  Future<void> playPrevious() async {
    // todo
  }

  @override
  void removeTrack(Track track) {
    final idx = queue.indexOf(track);
    if (idx == -1) return;

    _played.remove(idx);

    final updated = _played
      .map((v) => v > idx ? v - 1 : v)
      .toSet();

    _played
      ..clear()
      ..addAll(updated);

    queue.removeAt(idx);

    if (_queueIndex >= idx) _queueIndex--;

    _emitTrackChange();
  }

  @override
  List<Track> _getQueue() {
    return _repeat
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
  }
}

class SequentialPlaylistSimple extends PlaylistBase {

  SequentialPlaylistSimple({
    required super.player,
    required super.handler,
    required super.queue,
    required super.onTrackChange,
    super.queueIndex = -1,
    super.repeat = false
  });

  @override
  bool get hasMore => queue.isNotEmpty && queueIndex < queue.length;
  
  @override
  Future<void> playTrack(Track track) async {
    int idx = queue.indexOf(track);
    if (idx == -1) {
      queue.add(track);
      idx = queue.length - 1;
    }

    _queueIndex = idx;

    await _play();
  }

  @override
  Future<void> playTracks(TrackList tracks) async {
    final newTracks = _filter(tracks);
    queue.addAll(newTracks);

    _queueIndex++;

    await _play();
  }

  @override
  Future<void> playNext() async {
    _queueIndex++;

    if (!hasMore) _queueIndex = 0;

    await _play();
  }

  @override
  Future<void> playPrevious() async {
    // todo
  }

  @override
  void removeTrack(Track track) {

    final idx = queue.indexOf(track);
    if (idx == -1) return;

    queue.removeAt(idx);

    if (_queueIndex >= idx) _queueIndex--;
    
    _emitTrackChange();
  }

  @override
  List<Track> _getQueue() {
    return _queueIndex > 0 
      ? _repeat 
        ? [...queue.sublist(_queueIndex + 1), ...queue.sublist(0, _queueIndex)]
        : queue.sublist(_queueIndex + 1)
      : queue.sublist(1);
  }
}

class SequentialPlaylistInternalQueue extends PlaylistBase {

  bool _dirty = true;

  SequentialPlaylistInternalQueue({
    required super.player,
    required super.handler,
    required super.queue,
    required super.onTrackChange,
    super.queueIndex = -1,
    super.repeat

  });


  @override
  bool get hasMore => queue.isNotEmpty && queueIndex < queue.length;
  

  @override
  Future<void> playTracks(TrackList tracks) async {

    queue..clear()..addAll(tracks);
    _queueIndex = 0;
    _dirty = true;

    await _play();
  }

  @override
  Future<void> playNext() => _playNext(force: true);

  @override
  Future<void> playPrevious() async {
    // todo
  }

  @override
  void addTracks(TrackList tracks) {
    super.addTracks(tracks);
    _dirty = true;
  }

  @override
  void removeTrack(Track track) {

    final idx = queue.indexOf(track);
    if (idx == -1) return;

    queue.removeAt(idx);

    if (_queueIndex >= idx) _queueIndex--;

    _dirty = true;
    
    _emitTrackChange();
  }

  @override
  void setRepeat(bool enable) {
    repeat = enable;
    _dirty = true;
  }

  @override
  void onTrackCompleted() => _playNext();

  @override
  Future<void> _play() async {
    //await player.open(Media(current.path));

    if (_dirty) {

      // final internalQueue = _repeat
      //   ? queueIndex > 0
      //     ? [...queue.sublist(queueIndex), ...queue.sublist(0, queueIndex)] 
      //     : queue
      //   : queue.sublist(queueIndex);

      final internalQueue = queueIndex > 0
          ? [...queue.sublist(queueIndex), ...queue.sublist(0, queueIndex)] 
          : queue;

      final playlist = internalQueue.map((i) => p.Media(i.path)).toList();

      await player.open(p.Playlist(playlist));
      // await player.setPlaylistMode(_repeat ? p.PlaylistMode.loop : p.PlaylistMode.none);

      _dirty = false;
    }

    _emitTrackChange(changed: true);
  }

  @override
  List<Track> _getQueue() {
    return _queueIndex > 0 
      ? _repeat 
        ? [...queue.sublist(_queueIndex + 1), ...queue.sublist(0, _queueIndex)]
        : queue.sublist(_queueIndex + 1)
      : queue.sublist(1);
  }

  Future<void> _playNext({ bool force = false }) async {
    _queueIndex++;

    if (!hasMore) _queueIndex = 0;
    if (!_dirty && force) await player.next();

    await _play();
  }
}

class ShufflePlaylistInternalQueue extends PlaylistBase {

  bool _dirty = true;
  TrackList _queue;

  ShufflePlaylistInternalQueue({
    required super.player,
    required super.handler,
    required super.queue,
    required super.onTrackChange,
    super.queueIndex = -1,
    super.repeat
  }) : _queue = queue;

  @override
  Track get current => _queue[_queueIndex];

  @override
  bool get hasMore => _queue.isNotEmpty && queueIndex < _queue.length;
  
  @override
  Future<void> playTrack(Track track) async {
    int idx = _queue.indexOf(track);
    if (idx == -1) {
      queue.add(track);
      idx = queue.length - 1;
    }

    debugPrint('[PLAYLIST] playing track: id=${track.id}, url=${track.path}');

    _queueIndex = idx;
    _dirty = true;

    await _play();
  }

  @override
  Future<void> playTracks(TrackList tracks) async {

    _queue..clear()..addAll(tracks);
    _queueIndex = 0;
    _dirty = true;

    await _play();

  }

  @override
  Future<void> playNext() => _playNext(force: true);

  @override
  Future<void> playPrevious() async {
    // todo
  }

  @override
  void addTracks(TrackList tracks) {
    super.addTracks(tracks);
    _dirty = true;
  }

  @override
  void removeTrack(Track track) {

    final idx = _queue.indexOf(track);
    if (idx == -1) return;

    queue.remove(track);
    _queue.removeAt(idx);

    if (_queueIndex >= idx) _queueIndex--;

    _dirty = true;
    
    _emitTrackChange();
  }

  @override
  void setRepeat(bool enable) {
    repeat = enable;
    _dirty = true;
  }

  @override
  void onTrackCompleted() => _playNext();

  @override
  Future<void> _play() async {
    //await player.open(Media(current.path));

    if (_dirty) {

      final played = _queue.sublist(0, queueIndex);
      final remaining = queue.where((i) => !played.contains(i)).toList()..shuffle();

      debugPrint('[PLAYLIST] shuffle queue:\n${_queue.map((i) => '  ${i.title}').join('\n')}');

       _queue = [...played, ...remaining];

      final internalQueue = [...remaining, ...played];

      debugPrint('[PLAYLIST] shuffle queue after:\n${_queue.map((i) => '  ${i.title}').join('\n')}');

      final playlist = internalQueue.map((i) => p.Media(i.path)).toList();

      await player.open(p.Playlist(playlist));
      //await player.setPlaylistMode(_repeat ? p.PlaylistMode.loop : p.PlaylistMode.none);

      _dirty = false;
    }

    _emitTrackChange(changed: true);
  }

  @override
  List<Track> _getQueue() {
    return _queueIndex > 0 
      ? _repeat 
        ? [..._queue.sublist(_queueIndex + 1), ..._queue.sublist(0, _queueIndex)]
        : _queue.sublist(_queueIndex + 1)
      : _queue.sublist(1);
  }

  Future<void> _playNext({ bool force = false }) async {
    _queueIndex++;

    if (!hasMore) _queueIndex = 0;
    if (!_dirty && force) await player.next();

    await _play();
  }
}

class ShufflePlaylistInternalQueueShuffle extends PlaylistBase {

  bool _dirty = true;
  TrackList _queue;
  int _played = 0;

  ShufflePlaylistInternalQueueShuffle({
    required super.player,
    required super.handler,
    required super.queue,
    required super.onTrackChange,
    super.queueIndex = -1,
    super.repeat
  }) : _queue = queue;

  @override
  Track get current => _queue[_queueIndex];

  @override
  bool get hasMore => queue.isNotEmpty && _played < queue.length;
  
  @override
  Future<void> playTrack(Track track) async {
    int idx = queue.indexOf(track);
    if (idx == -1) {
      queue.add(track);
      idx = queue.length - 1;
    }

    debugPrint('[PLAYLIST] playing track: id=${track.id}, url=${track.path}');

    _dirty = true;

    await _play();
  }

  @override
  Future<void> playTracks(TrackList tracks) async {
    
  }

  @override
  Future<void> playNext() => _playNext(force: true);

  @override
  Future<void> playPrevious() async {
    // todo
  }

  @override
  void addTrack(Track track) {
    super.addTrack(track);
    _dirty = true;
  }

  @override
  void addTracks(TrackList tracks) {
    super.addTracks(tracks);
    _dirty = true;
  }

  @override
  void removeTrack(Track track) {

    final idx = queue.indexOf(track);
    if (idx == -1) return;

    queue.removeAt(idx);

    _dirty = true;
    
    _emitTrackChange();
  }

  @override
  void setRepeat(bool enable) {
    repeat = enable;
    _dirty = true;
  }

  @override
  void onTrackCompleted() {
    _played++;
  }

  @override
  void onPlaylistChange(MediaPlaylist playlist) {
    _queueIndex = playlist.index;
    _emitTrackChange(changed: true);
  }

  @override
  Future<void> _play() async {
    //await player.open(Media(current.path));

    if (_dirty) {

      _queue = _repeat
        ? queueIndex > 0
          ? [...queue.sublist(queueIndex), ...queue.sublist(0, queueIndex)] 
          : queue
        : queue.sublist(queueIndex);

      final playlist = _queue.map((i) => p.Media(i.path));

      await player.open(MediaPlaylist(playlist.toList()));
      await player.setPlaylistMode(_repeat ? p.PlaylistMode.loop : p.PlaylistMode.none);
      await player.setShuffle(true);

      for (var i = 0; i < 10; i++) {
        await player.next();
        await Future.delayed(const Duration(milliseconds: 200));

        debugPrint(
          'index=${player.state.playlist.index}',
        );
      }


      _dirty = false;
      //_remaining = queue.length;
    }

    _played++;

    //_emitTrackChange(changed: true);
  }

  @override
  List<Track> _getQueue() {
    return _queueIndex > 0 
      ? _repeat 
        ? [...queue.sublist(_queueIndex + 1), ...queue.sublist(0, _queueIndex)]
        : queue.sublist(_queueIndex + 1)
      : queue.sublist(1);
  }

  Future<void> _playNext({ bool force = false }) async {
    if (!_dirty && force) await player.next();

    await _play();
  }
}

//typedef SequentialPlaylist = SequentialPlaylistSimple;
typedef SequentialPlaylist = SequentialPlaylistInternalQueue;
typedef ShufflePlaylist = ShufflePlaylistInternalQueue;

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

/*

final shuffled = [...tracks];
shuffled.shuffle(Random());

*/