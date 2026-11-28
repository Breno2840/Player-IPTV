String _str(dynamic v, [String fallback = '']) => v == null ? fallback : v.toString();
int? _int(dynamic v) => v is int ? v : int.tryParse(v?.toString() ?? '');
Map<String, dynamic>? _obj(dynamic v) => v is Map ? Map<String, dynamic>.from(v) : null;

class PlaybackServer {
  const PlaybackServer({required this.provider, required this.quality, required this.embedUrl});
  final String provider, quality, embedUrl;

  factory PlaybackServer.fromJson(Map<String, dynamic> j) => PlaybackServer(
    provider: _str(j['provider'] ?? j['name'] ?? j['provider_name']),
    quality: _str(j['quality'] ?? j['resolution']),
    embedUrl: _str(j['embed_url'] ?? j['embedUrl'] ?? j['url'] ?? j['embed']),
  );
}

class ProgramInfo {
  const ProgramInfo({required this.title, this.description = '', this.time = '', this.imageUrl = '', this.start, this.end});
  final String title, description, time, imageUrl;
  final int? start, end;

  factory ProgramInfo.fromJson(Map<String, dynamic> j) => ProgramInfo(
    title: _str(j['title'] ?? j['name']),
    description: _str(j['description']),
    time: _str(j['time'] ?? j['formatted_time'] ?? j['schedule']),
    imageUrl: _str(j['image'] ?? j['image_url'] ?? j['thumbnail']),
    start: _int(j['start'] ?? j['start_time']),
    end: _int(j['end'] ?? j['end_time']),
  );
}

class Channel {
  const Channel({required this.id, required this.name, required this.description, required this.logoUrl, required this.category, required this.servers, this.currentProgram, this.nextProgram});
  final String id, name, description, logoUrl, category;
  final List<PlaybackServer> servers;
  final ProgramInfo? currentProgram, nextProgram;

  factory Channel.fromJson(Map<String, dynamic> j) {
    final epg = _obj(j['schedule'] ?? j['epg'] ?? j['programming']);
    final current = _obj(j['current_program'] ?? j['current'] ?? epg?['current']);
    final next = _obj(j['next_program'] ?? j['next'] ?? epg?['next']);

    // The API's documented schema uses "embeds". Keep legacy aliases too.
    final raw = j['embeds'] ?? j['servers'] ?? j['playback_servers'];
    final servers = raw is List
        ? raw.whereType<Map>()
            .map((e) => PlaybackServer.fromJson(Map<String, dynamic>.from(e)))
            .where((server) => server.embedUrl.trim().isNotEmpty)
            .toList()
        : <PlaybackServer>[];

    return Channel(
      id: _str(j['id'] ?? j['channel_id']),
      name: _str(j['name'] ?? j['title'], 'Canal sem nome'),
      description: _str(j['description']),
      logoUrl: _str(j['logo_url'] ?? j['logo'] ?? j['image']),
      category: _str(j['category'] ?? j['group']),
      servers: servers,
      currentProgram: current == null ? null : ProgramInfo.fromJson(current),
      nextProgram: next == null ? null : ProgramInfo.fromJson(next),
    );
  }
}
