
import 'package:media_kit/media_kit.dart';

abstract interface class PlayerAudioServiceInterface {

  Player get player;

  Future<void> playNext();
  Future<void> playPrevious();

  Future<void> play();
  Future<void> pause();
  Future<void> stop();

  Future<void> togglePlay();

}