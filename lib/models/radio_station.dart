import 'radio_text_case.dart';

/// Datenmodell für einen Radiosender (API-Sender oder eigener Sender).
class RadioStation {
  final String stationUuid;
  final String name;
  final String urlResolved;
  final String favicon;
  final String homepage;
  final String country;
  final String state;
  final String tags;
  final int votes;
  final String codec;
  final int bitrate;
  final int borderRadius;
  final String customLogoBase64;
  final bool isCustom;

  /// Sender-spezifische Radiotext-Schreibweise. `null` = globale Einstellung.
  final RadioTextCase? radioTextCase;

  const RadioStation({
    required this.stationUuid,
    required this.name,
    required this.urlResolved,
    this.favicon = '',
    this.homepage = '',
    this.country = '',
    this.state = '',
    this.tags = '',
    this.votes = 0,
    this.codec = '',
    this.bitrate = 0,
    this.borderRadius = 0,
    this.customLogoBase64 = '',
    this.isCustom = false,
    this.radioTextCase,
  });

  RadioStation copyWith({
    String? stationUuid,
    String? name,
    String? urlResolved,
    String? favicon,
    String? homepage,
    String? country,
    String? state,
    String? tags,
    int? votes,
    int? borderRadius,
    String? codec,
    int? bitrate,
    String? customLogoBase64,
    bool? isCustom,
    RadioTextCase? radioTextCase,
  }) {
    return RadioStation(
      stationUuid: stationUuid ?? this.stationUuid,
      name: name ?? this.name,
      urlResolved: urlResolved ?? this.urlResolved,
      favicon: favicon ?? this.favicon,
      homepage: homepage ?? this.homepage,
      country: country ?? this.country,
      state: state ?? this.state,
      tags: tags ?? this.tags,
      votes: votes ?? this.votes,
      borderRadius: borderRadius ?? this.borderRadius,
      codec: codec ?? this.codec,
      bitrate: bitrate ?? this.bitrate,
      customLogoBase64: customLogoBase64 ?? this.customLogoBase64,
      isCustom: isCustom ?? this.isCustom,
      radioTextCase: radioTextCase ?? this.radioTextCase,
    );
  }

  factory RadioStation.fromJson(Map<String, dynamic> json) {
    return RadioStation(
      stationUuid: json['stationuuid'] as String? ?? '',
      name: json['name'] as String? ?? '',
      urlResolved:
          json['url_resolved'] as String? ?? json['url'] as String? ?? '',
      favicon: json['favicon'] as String? ?? '',
      homepage: json['homepage'] as String? ?? '',
      country: json['country'] as String? ?? '',
      state: json['state'] as String? ?? '',
      tags: json['tags'] as String? ?? '',
      votes: json['votes'] as int? ?? 0,
      borderRadius: json['borderRadius'] as int? ?? 0,
      codec: json['codec'] as String? ?? '',
      bitrate: json['bitrate'] as int? ?? 0,
      customLogoBase64: json['customLogoBase64'] as String? ?? '',
      isCustom: json['isCustom'] as bool? ?? false,
      radioTextCase: parseRadioTextCase(json['radioTextCase'] as String?),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'stationuuid': stationUuid,
      'name': name,
      'url_resolved': urlResolved,
      'favicon': favicon,
      if (homepage.isNotEmpty) 'homepage': homepage,
      'country': country,
      'state': state,
      'tags': tags,
      'votes': votes,
      'borderRadius': borderRadius,
      'codec': codec,
      'bitrate': bitrate,
      if (customLogoBase64.isNotEmpty) 'customLogoBase64': customLogoBase64,
      if (isCustom) 'isCustom': isCustom,
      if (radioTextCase != null) 'radioTextCase': radioTextCase!.name,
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
