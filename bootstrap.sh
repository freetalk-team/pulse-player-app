#!/usr/bin/env bash

flutter pub add flutter_riverpod
flutter pub add go_router
flutter pub add dio
flutter pub add multicast_dns
flutter pub add just_audio

# linux
flutter pub add just_audio_media_kit
flutter pub add media_kit_libs_linux

mkdir -p lib/core/{theme,network,utils}
mkdir -p lib/features/{home,remote,player,library}
mkdir -p lib/features/remote/{widgets,models}
mkdir -p lib/shared/{widgets,models}

touch lib/app.dart

touch lib/core/app_theme.dart

touch lib/core/network/api_client.dart
touch lib/core/network/mDNS_discovery.dart

touch lib/features/home/home_screen.dart

touch lib/features/remote/remote_screen.dart
touch lib/features/remote/widgets/remote_tabs.dart
touch lib/features/remote/models/remote_player.dart

touch lib/features/player/mini_player.dart
touch lib/features/player/audio_service.dart
touch lib/features/player/player_state.dart
touch lib/features/player/player_notifier.dart

touch lib/shared/widgets/app_bottom_nav.dart

