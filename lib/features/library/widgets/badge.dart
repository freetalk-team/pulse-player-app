import 'package:flutter/material.dart';

import '../../../core/utils.dart';

import '../../../core/network/download_manager.dart';
import '../../../core/network/download_state.dart';

Widget buildCardDownloadIndicator(DownloadType type, int id) {

  Widget getIndicatorWidgetForStatus(DownloadTask task) {
    switch (task.status) {
      case DownloadStatus.pending:
        return const Icon(Icons.schedule_rounded, color: Colors.amber, size: 16);
        
      case DownloadStatus.downloading:
        return Stack(
          alignment: Alignment.center,
          children: [
            SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(
                value: task.progress,
                strokeWidth: 2,
                color: Colors.blueAccent,
                backgroundColor: Colors.white10,
              ),
            ),
            Text(
              '${task.downloadedTracks}',
              style: const TextStyle(color: Colors.white, fontSize: 8, fontWeight: FontWeight.bold),
            ),
          ],
        );
        
      case DownloadStatus.completed:
        return const Icon(Icons.check_circle_rounded, color: Colors.green, size: 16);
        
      case DownloadStatus.failed:
        return const Icon(Icons.error_outline_rounded, color: Colors.red, size: 16);
    }
  }
  
  return ValueListenableBuilder<Map<DownloadKey, DownloadTask>>(
    valueListenable: DownloadManager.instance,
    builder: (context, tasks, child) {
      final searchKey = DownloadKey(type: type, id: id);
      final task = tasks[searchKey];

      // If not in the active download queue or cleanup timer completed, hide indicator
      if (task == null) return const SizedBox.shrink();

      // Standardized translucent round background wrapper for art consistency
      return CircleAvatar(
        radius: 14,
        backgroundColor: Colors.black87,
        child: getIndicatorWidgetForStatus(task),
      );
    },
  );
}

Widget buildDuration(int duration) {
  return Container(
    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
    decoration: BoxDecoration(
      color: Colors.black87,
      borderRadius: BorderRadius.circular(4),
    ),
    child: Text(
      formatDuration(duration),
      style: const TextStyle(
        color: Colors.white,
        fontSize: 10,
        fontWeight: FontWeight.bold,
      ),
    ),
  );
}