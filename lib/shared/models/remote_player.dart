class RemotePlayer {
  final String name;
  final String host;
  final int port;
  final String username;
  final String version;
  final String instanceId;

  DateTime lastSeen;

  RemotePlayer({
    required this.name,
    required this.host,
    required this.port,
    required this.username,
    required this.version,
    required this.instanceId,
    required this.lastSeen,
  });
}
