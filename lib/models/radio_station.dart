/// Datenmodell für einen Radiosender (von radio-browser.info).
class RadioStation {
  final String stationUuid;
  final String name;
  final String urlResolved;
  final String favicon;
  final String country;
  final String state;
  final String tags;
  final int votes;
  final String codec;
  final int bitrate;

  const RadioStation({
    required this.stationUuid,
    required this.name,
    required this.urlResolved,
    this.favicon = '',
    this.country = '',
    this.state = '',
    this.tags = '',
    this.votes = 0,
    this.codec = '',
    this.bitrate = 0,
  });

  factory RadioStation.fromJson(Map<String, dynamic> json) {
    return RadioStation(
      stationUuid: json['stationuuid'] as String? ?? '',
      name: json['name'] as String? ?? '',
      urlResolved: json['url_resolved'] as String? ?? json['url'] as String? ?? '',
      favicon: json['favicon'] as String? ?? '',
      country: json['country'] as String? ?? '',
      state: json['state'] as String? ?? '',
      tags: json['tags'] as String? ?? '',
      votes: json['votes'] as int? ?? 0,
      codec: json['codec'] as String? ?? '',
      bitrate: json['bitrate'] as int? ?? 0,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'stationuuid': stationUuid,
      'name': name,
      'url_resolved': urlResolved,
      'favicon': favicon,
      'country': country,
      'state': state,
      'tags': tags,
      'votes': votes,
      'codec': codec,
      'bitrate': bitrate,
    };
  }

  /// Gibt die Tag-Liste als Set zurück.
  Set<String> get tagSet =>
      tags.split(',').map((t) => t.trim()).where((t) => t.isNotEmpty).toSet();

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is RadioStation &&
          runtimeType == other.runtimeType &&
          stationUuid == other.stationUuid;

  @override
  int get hashCode => stationUuid.hashCode;

  @override
  String toString() => 'RadioStation($name)';
}
