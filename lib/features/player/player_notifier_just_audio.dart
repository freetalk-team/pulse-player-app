// lib/features/player/player_notifier.dart
import 'package:flutter/material.dart' hide RepeatMode;
import 'package:just_audio/just_audio.dart';
import 'package:video_player/video_player.dart';
import '../../shared/models/track.dart';
import 'player_state.dart';

class PlayerNotifier extends ValueNotifier<PlaybackState> {
  static final PlayerNotifier instance = PlayerNotifier._internal();

  final AudioPlayer _audioPlayer = AudioPlayer();
  VideoPlayerController? videoController;

  // Expose just_audio streams directly for progress tracking sliders
  Stream<Duration> get positionStream => _audioPlayer.positionStream;
  Stream<Duration?> get durationStream => _audioPlayer.durationStream;

  PlayerNotifier._internal() : super(PlaybackState()) {
    _audioPlayer.playerStateStream.listen((state) {
      value = value.copyWith(isPlaying: state.playing);
      
      if (state.processingState == ProcessingState.completed) {
        _handleTrackCompletion();
      }
    });
  }

  void _handleTrackCompletion() {
    if (value.repeatMode == RepeatMode.one && value.currentTrack != null) {
      // Repeat the exact same track
      playTrack(value.currentTrack!, value.currentBaseUrl);
    } else {
      playNext();
    }
  }

  void seek(Duration position) {
    _audioPlayer.seek(position);
  }

  void handleTrackTap(Track track, String baseUrl) {
    if (value.isQueueModeEnabled) {
      final List<Track> updatedQueue = List.from(value.queueTracks);
      updatedQueue.add(track);
      
      final List<Track> updatedOrig = List.from(value.originalQueueTracks);
      updatedOrig.add(track);

      value = value.copyWith(queueTracks: updatedQueue, originalQueueTracks: updatedOrig);
      if (value.currentTrack == null) playTrack(track, baseUrl);
    } else {
      value = value.copyWith(queueTracks: [], originalQueueTracks: []);
      playTrack(track, baseUrl);
    }
  }

  Future<void> playTrack(Track track, String baseUrl) async {
    await _disposeVideo();
    value = value.copyWith(currentTrack: track, currentBaseUrl: baseUrl, isPlaying: false);
    final streamUrl = '$baseUrl${track.path}';

    try {
      if (track.type == 'video') {
        videoController = VideoPlayerController.networkUrl(Uri.parse(streamUrl));
        await videoController!.initialize();
        videoController!.setLooping(true);
        await videoController!.setVolume(0); 
        await videoController!.play();
      }

      await _audioPlayer.setUrl(streamUrl);
      _audioPlayer.play();
      value = value.copyWith(isPlaying: true, showVideoPanel: track.type == 'video');
    } catch (e) {
      print('Playback Engine error: $e');
    }
  }

  void togglePlayPause() {
    if (value.currentTrack == null) return;
    if (value.isPlaying) {
      _audioPlayer.pause();
      videoController?.pause();
    } else {
      _audioPlayer.play();
      videoController?.play();
    }
  }

  void toggleVideoPanel() => value = value.copyWith(showVideoPanel: !value.showVideoPanel);
  void toggleQueueMode() => value = value.copyWith(isQueueModeEnabled: !value.isQueueModeEnabled);

  void toggleRepeatMode() {
    RepeatMode nextMode;
    switch (value.repeatMode) {
      case RepeatMode.none: nextMode = RepeatMode.all; break;
      case RepeatMode.all:  nextMode = RepeatMode.one; break;
      case RepeatMode.one:  nextMode = RepeatMode.none; break;
    }
    value = value.copyWith(repeatMode: nextMode);
  }

  void toggleShuffleMode() {
    final bool nextShuffle = !value.isShuffleEnabled;
    List<Track> workingQueue = List.from(value.queueTracks);

    if (nextShuffle) {
      // Shuffle active list layout
      workingQueue.shuffle();
    } else {
      // Revert back to original layout order
      workingQueue = List.from(value.originalQueueTracks);
    }

    value = value.copyWith(isShuffleEnabled: nextShuffle, queueTracks: workingQueue);
  }

  void playPrevious() {
    if (value.recentlyPlayedTracks.isEmpty) return;

    final List<Track> updatedHistory = List.from(value.recentlyPlayedTracks);
    final Track previousTrack = updatedHistory.removeLast();

    final List<Track> updatedQueue = List.from(value.queueTracks);
    if (value.currentTrack != null) {
      updatedQueue.insert(0, value.currentTrack!);
    }

    value = value.copyWith(queueTracks: updatedQueue, recentlyPlayedTracks: updatedHistory);
    playTrack(previousTrack, value.currentBaseUrl);
  }

  void playNext() {
    if (value.queueTracks.isNotEmpty) {
      final List<Track> updatedHistory = List.from(value.recentlyPlayedTracks);
      if (value.currentTrack != null) updatedHistory.add(value.currentTrack!);

      final List<Track> updatedQueue = List.from(value.queueTracks);
      final Track nextTrack = updatedQueue.removeAt(0);

      value = value.copyWith(queueTracks: updatedQueue, recentlyPlayedTracks: updatedHistory);
      playTrack(nextTrack, value.currentBaseUrl);
    } else if (value.repeatMode == RepeatMode.all && value.recentlyPlayedTracks.isNotEmpty) {
      // Loop the whole history/queue cycle over again
      final List<Track> fullCycle = List.from(value.recentlyPlayedTracks);
      if (value.currentTrack != null) fullCycle.add(value.currentTrack!);
      
      final Track restartTrack = fullCycle.removeAt(0);
      value = value.copyWith(queueTracks: fullCycle, recentlyPlayedTracks: []);
      playTrack(restartTrack, value.currentBaseUrl);
    } else {
      _audioPlayer.stop();
      _disposeVideo();
      value = value.copyWith(isPlaying: false);
    }
  }

  void playTrackDirectly(Track track) {
    final List<Track> updatedHistory = List.from(value.recentlyPlayedTracks);
    if (value.currentTrack != null) updatedHistory.add(value.currentTrack!);

    final List<Track> updatedQueue = List.from(value.queueTracks);
    final int queueIdx = updatedQueue.indexWhere((t) => t.id == track.id);
    if (queueIdx != -1) updatedQueue.removeRange(0, queueIdx + 1);

    value = value.copyWith(queueTracks: updatedQueue, recentlyPlayedTracks: updatedHistory);
    playTrack(track, value.currentBaseUrl);
  }

  void removeFromQueue(int index) {
    final List<Track> updatedQueue = List.from(value.queueTracks);
    final Track removedTrack = updatedQueue.removeAt(index);

    // Keep original reference tracking index clean
    final List<Track> updatedOrig = List.from(value.originalQueueTracks);
    updatedOrig.removeWhere((t) => t.id == removedTrack.id);

    value = value.copyWith(queueTracks: updatedQueue, originalQueueTracks: updatedOrig);
  }

  void clearQueue() {
    value = value.copyWith(queueTracks: [], originalQueueTracks: []);
  }

  Future<void> _disposeVideo() async {
    if (videoController != null) {
      await videoController!.pause();
      await videoController!.dispose();
      videoController = null;
    }
  }
}
