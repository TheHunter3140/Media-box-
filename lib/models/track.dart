class Track {
  const Track({
    required this.id,
    required this.title,
    required this.artist,
    required this.uri,
    this.album = 'Album inconnu',
    this.durationMs = 0,
    this.artworkUri,
  });

  final String id;
  final String title;
  final String artist;
  final String album;
  final String uri;
  final int durationMs;
  final String? artworkUri;

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'artist': artist,
        'album': album,
        'uri': uri,
        'durationMs': durationMs,
        'artworkUri': artworkUri,
      };

  factory Track.fromJson(Map<String, dynamic> json) => Track(
        id: json['id'] as String,
        title: json['title'] as String? ?? 'Titre inconnu',
        artist: json['artist'] as String? ?? 'Artiste inconnu',
        album: json['album'] as String? ?? 'Album inconnu',
        uri: json['uri'] as String,
        durationMs: json['durationMs'] as int? ?? 0,
        artworkUri: json['artworkUri'] as String?,
      );
}
