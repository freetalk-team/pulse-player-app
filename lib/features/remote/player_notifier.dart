import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/network/discovery_service.dart';
import '../../shared/models/remote_player.dart';


class RemotePlayersNotifier extends ValueNotifier<List<RemotePlayer>> {
  final DiscoveryService _service;
  StreamSubscription? _subAdd;
  StreamSubscription? _subRem;
  StreamSubscription? _subUpd;

  RemotePlayersNotifier(this._service) : super([]) {
    _init();
  }

  void _init() {
    // 1. Instantly read out whatever is currently cached in the service layer
    _refresh();
    debugPrint('[REMOTE NOTIFIER] Initial Count: ${value.length}');

    // 2. Listen for continuous network events seamlessly
    _subAdd = _service.onAdded.listen((player) {
      debugPrint('[REMOTE NOTIFIER] added ${player.name}');
      _refresh();
    });
    
    _subRem = _service.onRemoved.listen((player) {
      debugPrint('[REMOTE NOTIFIER] removed: ${player.name}. Updating UI state...');
      _refresh();
    });

    _subUpd = _service.onUpdated.listen((player) => _refresh());
  }

  void _refresh() {
    value = List<RemotePlayer>.from(_service.currentPlayers);
  }

  @override
  void dispose() {
    _subAdd?.cancel();
    _subRem?.cancel();
    _subUpd?.cancel();
    super.dispose();
  }
}
