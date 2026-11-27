import 'package:flutter_test/flutter_test.dart';
import 'package:sonora/models/track.dart';

void main() {
  group('Track', () {
    test('serializes and restores a track', () {
      const original = Track(
        id: 'track-1',
        title: 'Night Drive',
        artist: 'SONORA Demo',
        album: 'After Hours',
        uri: 'file:///music/night-drive.mp3',
        durationMs: 215000,
      );

      final restored = Track.fromJson(original.toJson());

      expect(restored.id, original.id);
      expect(restored.title, original.title);
      expect(restored.artist, original.artist);
      expect(restored.album, original.album);
      expect(restored.uri, original.uri);
      expect(restored.durationMs, original.durationMs);
    });
  });
}
