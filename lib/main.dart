import 'dart:io';

import 'package:audio_service/audio_service.dart';
import 'package:audio_session/audio_session.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;

import 'audio/sonora_audio_handler.dart';
import 'models/track.dart';
import 'services/library_store.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final session = await AudioSession.instance;
  await session.configure(const AudioSessionConfiguration.music());
  final handler = await AudioService.init(
    builder: SonoraAudioHandler.new,
    config: const AudioServiceConfig(
      androidNotificationChannelId: 'app.sonora.audio',
      androidNotificationChannelName: 'SONORA – Lecture musicale',
      androidNotificationOngoing: true,
      androidStopForegroundOnPause: true,
      fastForwardInterval: Duration(seconds: 15),
      rewindInterval: Duration(seconds: 15),
    ),
  );
  runApp(SonoraApp(handler: handler as SonoraAudioHandler));
}

class SonoraApp extends StatelessWidget {
  const SonoraApp({required this.handler, super.key});
  final SonoraAudioHandler handler;

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'SONORA',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          brightness: Brightness.dark,
          scaffoldBackgroundColor: const Color(0xFF090A0F),
          colorScheme: ColorScheme.fromSeed(
            seedColor: const Color(0xFFB7A2FF),
            brightness: Brightness.dark,
            surface: const Color(0xFF14151D),
          ),
          useMaterial3: true,
          fontFamily: 'Roboto',
          appBarTheme: const AppBarTheme(
            backgroundColor: Colors.transparent,
            elevation: 0,
            centerTitle: false,
          ),
        ),
        home: SonoraHome(handler: handler),
      );
}

class SonoraHome extends StatefulWidget {
  const SonoraHome({required this.handler, super.key});
  final SonoraAudioHandler handler;

  @override
  State<SonoraHome> createState() => _SonoraHomeState();
}

class _SonoraHomeState extends State<SonoraHome> {
  final LibraryStore _store = LibraryStore();
  final TextEditingController _search = TextEditingController();
  List<Track> _tracks = <Track>[];
  Set<String> _favorites = <String>{};
  int _tab = 0;
  bool _loading = true;
  String _query = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final tracks = await _store.loadTracks();
    final favorites = await _store.loadFavorites();
    if (!mounted) return;
    setState(() {
      _tracks = tracks;
      _favorites = favorites;
      _loading = false;
    });
  }

  Future<void> _importFiles() async {
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.audio,
        allowMultiple: true,
        withData: false,
      );
      if (result == null) return;
      final known = _tracks.map((track) => track.uri).toSet();
      final added = <Track>[];
      for (final file in result.files) {
        final path = file.path;
        if (path == null || !File(path).existsSync()) continue;
        final uri = Uri.file(path).toString();
        if (known.contains(uri)) continue;
        final base = p.basenameWithoutExtension(file.name);
        added.add(
          Track(
            id: '${DateTime.now().microsecondsSinceEpoch}_${added.length}',
            title: base.isEmpty ? 'Titre inconnu' : base,
            artist: 'Artiste inconnu',
            uri: uri,
          ),
        );
      }
      if (added.isEmpty) return;
      final updated = <Track>[..._tracks, ...added];
      await _store.saveTracks(updated);
      if (!mounted) return;
      setState(() => _tracks = updated);
      _message('${added.length} titre(s) ajouté(s) à votre bibliothèque.');
    } catch (error) {
      _message('Import impossible : $error');
    }
  }

  Future<void> _play(Track track) async {
    final index = _tracks.indexWhere((item) => item.id == track.id);
    if (index < 0) return;
    try {
      await widget.handler.playTrack(_tracks, index);
    } catch (error) {
      _message('Lecture impossible : vérifiez que le fichier est accessible.');
    }
  }

  Future<void> _toggleFavorite(Track track) async {
    setState(() {
      if (!_favorites.add(track.id)) _favorites.remove(track.id);
    });
    await _store.saveFavorites(_favorites);
  }

  void _message(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  List<Track> get _visibleTracks {
    final source = _tab == 2 ? _tracks.where((t) => _favorites.contains(t.id)).toList() : _tracks;
    if (_query.trim().isEmpty) return source;
    final q = _query.toLowerCase();
    return source.where((t) => '${t.title} ${t.artist} ${t.album}'.toLowerCase().contains(q)).toList();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Stack(
          children: [
            Positioned(
              top: -130,
              right: -100,
              child: Container(
                width: 280,
                height: 280,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(colors: [const Color(0xFF7257D8).withOpacity(.22), Colors.transparent]),
                ),
              ),
            ),
            Column(
              children: [
                Expanded(child: _buildPage()),
                if (_tracks.isNotEmpty) _MiniPlayer(handler: widget.handler, onTap: _openNowPlaying),
                _NavigationBar(selected: _tab, onSelect: (value) => setState(() => _tab = value)),
              ],
            ),
          ],
        ),
      ),
      floatingActionButton: _tab == 1 || _tab == 0
          ? FloatingActionButton.extended(
              onPressed: _importFiles,
              icon: const Icon(Icons.add_rounded),
              label: const Text('Importer'),
            )
          : null,
    );
  }

  Widget _buildPage() {
    if (_loading) return const Center(child: CircularProgressIndicator());
    return switch (_tab) {
      0 => _homePage(),
      1 => _libraryPage(),
      2 => _favoritesPage(),
      _ => _settingsPage(),
    };
  }

  Widget _homePage() => CustomScrollView(
        slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(22, 22, 22, 12),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(color: const Color(0xFFB7A2FF).withOpacity(.15), borderRadius: BorderRadius.circular(14)),
                    child: const Icon(Icons.graphic_eq_rounded, color: Color(0xFFC9B9FF)),
                  ),
                  const SizedBox(width: 12),
                  const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('SONORA', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, letterSpacing: 2.4)),
                    Text('Votre musique, sans limites.', style: TextStyle(color: Colors.white54, fontSize: 12)),
                  ]),
                  const Spacer(),
                  IconButton(onPressed: () => setState(() => _tab = 3), icon: const Icon(CupertinoIcons.slider_horizontal_3)),
                ]),
                const SizedBox(height: 30),
                const Text('Bonsoir.', style: TextStyle(fontSize: 34, fontWeight: FontWeight.w700, letterSpacing: -1.2)),
                const SizedBox(height: 5),
                Text(_tracks.isEmpty ? 'Prêt à remplir votre univers musical ?' : 'Retrouvez votre musique préférée.', style: const TextStyle(color: Colors.white60)),
                const SizedBox(height: 24),
                _SearchField(controller: _search, onChanged: (value) => setState(() => _query = value)),
                const SizedBox(height: 22),
                _heroCard(),
                const SizedBox(height: 28),
                _sectionHeader('Ajoutés récemment', trailing: 'Tout voir', onTap: () => setState(() => _tab = 1)),
                const SizedBox(height: 12),
              ]),
            ),
          ),
          if (_tracks.isEmpty)
            const SliverToBoxAdapter(child: _EmptyLibrary())
          else
            SliverList.builder(
              itemCount: _tracks.length > 5 ? 5 : _tracks.length,
              itemBuilder: (context, index) => _TrackTile(
                track: _tracks[_tracks.length - 1 - index],
                isFavorite: _favorites.contains(_tracks[_tracks.length - 1 - index].id),
                onTap: () => _play(_tracks[_tracks.length - 1 - index]),
                onFavorite: () => _toggleFavorite(_tracks[_tracks.length - 1 - index]),
              ),
            ),
          const SliverToBoxAdapter(child: SizedBox(height: 24)),
        ],
      );

  Widget _heroCard() => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(26),
          gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF34285F), Color(0xFF171522), Color(0xFF11121A)]),
          border: Border.all(color: Colors.white.withOpacity(.09)),
        ),
        child: Row(children: [
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('VOTRE ESPACE SONORE', style: TextStyle(fontSize: 10, letterSpacing: 1.5, color: Color(0xFFD4C8FF), fontWeight: FontWeight.w700)),
            const SizedBox(height: 10),
            Text(_tracks.isEmpty ? 'Commencez\nvotre collection.' : '${_tracks.length} titres\ndans votre collection.', style: const TextStyle(fontSize: 23, height: 1.12, fontWeight: FontWeight.w700)),
            const SizedBox(height: 16),
            FilledButton.tonalIcon(onPressed: _tracks.isEmpty ? _importFiles : () => _play(_tracks.first), icon: Icon(_tracks.isEmpty ? Icons.add : Icons.play_arrow_rounded), label: Text(_tracks.isEmpty ? 'Ajouter des titres' : 'Écouter')),
          ])),
          const SizedBox(width: 8),
          Container(width: 100, height: 100, decoration: BoxDecoration(shape: BoxShape.circle, color: const Color(0xFFB7A2FF).withOpacity(.10), boxShadow: [BoxShadow(color: const Color(0xFF9D82FF).withOpacity(.2), blurRadius: 35)]), child: const Icon(Icons.album_rounded, size: 76, color: Color(0xFFC5B4FF))),
        ]),
      );

  Widget _libraryPage() => Column(children: [
        Padding(padding: const EdgeInsets.fromLTRB(22, 24, 22, 12), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Bibliothèque', style: TextStyle(fontSize: 32, fontWeight: FontWeight.w700, letterSpacing: -1)),
          const SizedBox(height: 5),
          Text('${_tracks.length} titres importés', style: const TextStyle(color: Colors.white54)),
          const SizedBox(height: 18),
          _SearchField(controller: _search, onChanged: (value) => setState(() => _query = value)),
        ])),
        Expanded(child: _visibleTracks.isEmpty ? const _EmptyLibrary() : ListView.builder(itemCount: _visibleTracks.length, itemBuilder: (context, index) {
          final track = _visibleTracks[index];
          return _TrackTile(track: track, isFavorite: _favorites.contains(track.id), onTap: () => _play(track), onFavorite: () => _toggleFavorite(track));
        })),
      ]);

  Widget _favoritesPage() => Column(children: [
        const Padding(padding: EdgeInsets.fromLTRB(22, 26, 22, 16), child: Align(alignment: Alignment.centerLeft, child: Text('Favoris', style: TextStyle(fontSize: 32, fontWeight: FontWeight.w700, letterSpacing: -1)))),
        Expanded(child: _visibleTracks.isEmpty ? const Center(child: Text('Vos titres favoris apparaîtront ici.', style: TextStyle(color: Colors.white54))) : ListView.builder(itemCount: _visibleTracks.length, itemBuilder: (context, index) {
          final track = _visibleTracks[index];
          return _TrackTile(track: track, isFavorite: true, onTap: () => _play(track), onFavorite: () => _toggleFavorite(track));
        })),
      ]);

  Widget _settingsPage() => ListView(padding: const EdgeInsets.fromLTRB(22, 24, 22, 30), children: [
        const Text('Réglages', style: TextStyle(fontSize: 32, fontWeight: FontWeight.w700, letterSpacing: -1)),
        const SizedBox(height: 22),
        _settingsGroup('SON', [
          _SettingRow(icon: Icons.equalizer_rounded, title: 'Égaliseur', subtitle: 'Pré-réglages et réglages audio', onTap: _showEqualizer),
          _SettingRow(icon: Icons.bluetooth_rounded, title: 'Bluetooth & appareils', subtitle: 'La sortie audio est gérée par iOS / Android', onTap: () => _message('Connectez vos écouteurs dans les réglages Bluetooth du téléphone.')),
          _SettingRow(icon: Icons.lyrics_rounded, title: 'Paroles', subtitle: 'Importez un fichier .lrc à côté de votre musique', onTap: () => _message('La prise en charge des paroles synchronisées sera activée avec le module LRC.')),
        ]),
        const SizedBox(height: 16),
        _settingsGroup('APPLICATION', [
          _SettingRow(icon: Icons.notifications_active_outlined, title: 'Écran verrouillé', subtitle: 'Commandes multimédias système', onTap: () => _message('Les commandes apparaissent pendant la lecture.')),
          _SettingRow(icon: Icons.widgets_outlined, title: 'Widgets', subtitle: 'Intégration native à finaliser par plateforme', onTap: () => _message('Les widgets d’accueil nécessitent les extensions natives iOS et Android.')),
          _SettingRow(icon: Icons.info_outline_rounded, title: 'À propos de SONORA', subtitle: 'Version 1.0.0 • Lecteur local hybride', onTap: () => showAboutDialog(context: context, applicationName: 'SONORA', applicationVersion: '1.0.0', applicationLegalese: 'Lecteur musical multiplateforme.')),
        ]),
        const SizedBox(height: 20),
        const Text('SONORA privilégie vos fichiers locaux. Les fonctions en ligne restent facultatives.', style: TextStyle(color: Colors.white38, height: 1.5)),
      ]);

  Widget _settingsGroup(String title, List<Widget> children) => Container(
        decoration: BoxDecoration(color: const Color(0xFF14151D), borderRadius: BorderRadius.circular(20), border: Border.all(color: Colors.white.withOpacity(.05))),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Padding(padding: const EdgeInsets.fromLTRB(16, 15, 16, 5), child: Text(title, style: const TextStyle(fontSize: 10, color: Color(0xFFB7A2FF), letterSpacing: 1.4, fontWeight: FontWeight.w700))),
          ...children,
        ]),
      );

  void _showEqualizer() {
    showModalBottomSheet<void>(context: context, isScrollControlled: true, backgroundColor: const Color(0xFF171821), builder: (context) => const _EqualizerSheet());
  }

  Widget _sectionHeader(String title, {String? trailing, VoidCallback? onTap}) => Row(children: [Text(title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)), const Spacer(), if (trailing != null) TextButton(onPressed: onTap, child: Text(trailing))]);

  void _openNowPlaying() => showModalBottomSheet<void>(context: context, isScrollControlled: true, backgroundColor: const Color(0xFF101118), builder: (context) => _NowPlayingSheet(handler: widget.handler, tracks: _tracks, favorites: _favorites, onFavorite: _toggleFavorite));
}

class _NavigationBar extends StatelessWidget {
  const _NavigationBar({required this.selected, required this.onSelect});
  final int selected;
  final ValueChanged<int> onSelect;
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
        decoration: BoxDecoration(color: const Color(0xF0111219), border: Border(top: BorderSide(color: Colors.white.withOpacity(.06)))),
        child: Row(mainAxisAlignment: MainAxisAlignment.spaceAround, children: [
          _NavItem(icon: CupertinoIcons.house_fill, label: 'Accueil', active: selected == 0, onTap: () => onSelect(0)),
          _NavItem(icon: CupertinoIcons.music_note_list, label: 'Titres', active: selected == 1, onTap: () => onSelect(1)),
          _NavItem(icon: CupertinoIcons.heart_fill, label: 'Favoris', active: selected == 2, onTap: () => onSelect(2)),
          _NavItem(icon: CupertinoIcons.gear, label: 'Réglages', active: selected == 3, onTap: () => onSelect(3)),
        ]),
      );
}

class _NavItem extends StatelessWidget {
  const _NavItem({required this.icon, required this.label, required this.active, required this.onTap});
  final IconData icon;
  final String label;
  final bool active;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => InkWell(onTap: onTap, borderRadius: BorderRadius.circular(14), child: Padding(padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 5), child: Column(mainAxisSize: MainAxisSize.min, children: [Icon(icon, size: 21, color: active ? const Color(0xFFC8B7FF) : Colors.white54), const SizedBox(height: 4), Text(label, style: TextStyle(fontSize: 10, color: active ? const Color(0xFFC8B7FF) : Colors.white54, fontWeight: active ? FontWeight.w600 : FontWeight.normal))])));
}

class _SearchField extends StatelessWidget {
  const _SearchField({required this.controller, required this.onChanged});
  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  @override
  Widget build(BuildContext context) => TextField(controller: controller, onChanged: onChanged, decoration: InputDecoration(hintText: 'Rechercher un titre, un artiste…', hintStyle: const TextStyle(color: Colors.white38, fontSize: 13), prefixIcon: const Icon(CupertinoIcons.search, size: 19), filled: true, fillColor: const Color(0xFF171821), contentPadding: const EdgeInsets.symmetric(vertical: 14), border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none)));
}

class _TrackTile extends StatelessWidget {
  const _TrackTile({required this.track, required this.isFavorite, required this.onTap, required this.onFavorite});
  final Track track;
  final bool isFavorite;
  final VoidCallback onTap;
  final VoidCallback onFavorite;
  @override
  Widget build(BuildContext context) => ListTile(
        onTap: onTap,
        contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 3),
        leading: _Artwork(track: track, size: 48),
        title: Text(track.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
        subtitle: Text(track.artist, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white54, fontSize: 12)),
        trailing: IconButton(onPressed: onFavorite, icon: Icon(isFavorite ? CupertinoIcons.heart_fill : CupertinoIcons.heart, color: isFavorite ? const Color(0xFFCE9EB5) : Colors.white38, size: 20)),
      );
}

class _Artwork extends StatelessWidget {
  const _Artwork({required this.track, this.size = 52});
  final Track track;
  final double size;
  @override
  Widget build(BuildContext context) {
    final uri = track.artworkUri;
    return Container(width: size, height: size, decoration: BoxDecoration(borderRadius: BorderRadius.circular(13), gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF5B4B8E), Color(0xFF1C1C2C)])), clipBehavior: Clip.antiAlias, child: uri != null && File(uri).existsSync() ? Image.file(File(uri), fit: BoxFit.cover) : Icon(Icons.album_rounded, color: Colors.white.withOpacity(.72), size: size * .64));
  }
}

class _EmptyLibrary extends StatelessWidget {
  const _EmptyLibrary();
  @override
  Widget build(BuildContext context) => Center(child: Padding(padding: const EdgeInsets.all(32), child: Column(mainAxisSize: MainAxisSize.min, children: [Container(width: 76, height: 76, decoration: BoxDecoration(color: const Color(0xFFB7A2FF).withOpacity(.1), shape: BoxShape.circle), child: const Icon(Icons.library_music_rounded, size: 34, color: Color(0xFFC8B7FF))), const SizedBox(height: 18), const Text('Votre bibliothèque est vide', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)), const SizedBox(height: 7), const Text('Importez vos fichiers audio pour commencer à écouter.', textAlign: TextAlign.center, style: TextStyle(color: Colors.white54, height: 1.5))])));
}

class _MiniPlayer extends StatelessWidget {
  const _MiniPlayer({required this.handler, required this.onTap});
  final SonoraAudioHandler handler;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => StreamBuilder<MediaItem?>(stream: handler.mediaItem, builder: (context, snapshot) {
    final item = snapshot.data;
    if (item == null) return const SizedBox.shrink();
    return Padding(padding: const EdgeInsets.fromLTRB(12, 4, 12, 8), child: Material(color: const Color(0xFF242330), borderRadius: BorderRadius.circular(17), child: InkWell(onTap: onTap, borderRadius: BorderRadius.circular(17), child: Padding(padding: const EdgeInsets.all(9), child: Row(children: [Container(width: 42, height: 42, decoration: BoxDecoration(color: const Color(0xFF514477), borderRadius: BorderRadius.circular(10)), child: const Icon(Icons.music_note_rounded, color: Colors.white)), const SizedBox(width: 11), Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(item.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)), Text(item.artist ?? 'Artiste inconnu', style: const TextStyle(color: Colors.white54, fontSize: 11))])), StreamBuilder<PlaybackState>(stream: handler.playbackState, builder: (context, state) => IconButton(onPressed: () => state.data?.playing == true ? handler.pause() : handler.play(), icon: Icon(state.data?.playing == true ? CupertinoIcons.pause_fill : CupertinoIcons.play_fill))), IconButton(onPressed: handler.skipToNext, icon: const Icon(CupertinoIcons.forward_end_fill, size: 19))])))));
  });
}

class _NowPlayingSheet extends StatelessWidget {
  const _NowPlayingSheet({required this.handler, required this.tracks, required this.favorites, required this.onFavorite});
  final SonoraAudioHandler handler;
  final List<Track> tracks;
  final Set<String> favorites;
  final ValueChanged<Track> onFavorite;
  @override
  Widget build(BuildContext context) => SafeArea(child: Padding(padding: const EdgeInsets.fromLTRB(24, 14, 24, 24), child: StreamBuilder<MediaItem?>(stream: handler.mediaItem, builder: (context, snapshot) {
    final item = snapshot.data;
    if (item == null) return const SizedBox(height: 280, child: Center(child: Text('Aucun titre en lecture.')));
    final track = tracks.where((t) => t.uri == item.id).firstOrNull;
    return Column(mainAxisSize: MainAxisSize.min, children: [
      Container(width: 38, height: 4, decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(4))),
      const SizedBox(height: 28),
      Container(width: 270, height: 270, decoration: BoxDecoration(borderRadius: BorderRadius.circular(28), boxShadow: [BoxShadow(color: const Color(0xFF9B7CFF).withOpacity(.18), blurRadius: 50)]), child: track == null ? const _GenericCover() : _Artwork(track: track, size: 270)),
      const SizedBox(height: 28),
      Row(children: [Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(item.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700)), Text(item.artist ?? 'Artiste inconnu', style: const TextStyle(color: Colors.white54, fontSize: 15))])), if (track != null) IconButton(onPressed: () => onFavorite(track), icon: Icon(favorites.contains(track.id) ? CupertinoIcons.heart_fill : CupertinoIcons.heart, color: const Color(0xFFC9B8FF), size: 25))]),
      const SizedBox(height: 18),
      StreamBuilder<Duration>(stream: handler.player.positionStream, builder: (context, position) => StreamBuilder<Duration?>(stream: handler.player.durationStream, builder: (context, duration) {
        final total = duration.data ?? Duration.zero;
        final current = position.data ?? Duration.zero;
        return Column(children: [Slider(value: total.inMilliseconds == 0 ? 0 : current.inMilliseconds.clamp(0, total.inMilliseconds).toDouble(), max: total.inMilliseconds == 0 ? 1 : total.inMilliseconds.toDouble(), onChanged: (value) => handler.seek(Duration(milliseconds: value.round())), activeColor: const Color(0xFFC9B8FF)), Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [Text(_time(current), style: const TextStyle(color: Colors.white38, fontSize: 11)), Text(_time(total), style: const TextStyle(color: Colors.white38, fontSize: 11))])]);
      })),
      const SizedBox(height: 8),
      StreamBuilder<PlaybackState>(stream: handler.playbackState, builder: (context, state) => Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [IconButton(onPressed: handler.skipToPrevious, icon: const Icon(CupertinoIcons.backward_end_fill, size: 28)), Container(width: 66, height: 66, decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0xFFC5B4FF)), child: IconButton(onPressed: () => state.data?.playing == true ? handler.pause() : handler.play(), icon: Icon(state.data?.playing == true ? CupertinoIcons.pause_fill : CupertinoIcons.play_fill, color: const Color(0xFF171421), size: 27))), IconButton(onPressed: handler.skipToNext, icon: const Icon(CupertinoIcons.forward_end_fill, size: 28))])),
      const SizedBox(height: 12),
      const Text('Lecture locale • commandes système disponibles', style: TextStyle(color: Colors.white38, fontSize: 11)),
    ]);
  })));
}

class _GenericCover extends StatelessWidget {
  const _GenericCover();
  @override
  Widget build(BuildContext context) => Container(decoration: BoxDecoration(borderRadius: BorderRadius.circular(28), gradient: const LinearGradient(colors: [Color(0xFF5C4A91), Color(0xFF181724)], begin: Alignment.topLeft, end: Alignment.bottomRight)), child: const Icon(Icons.album_rounded, size: 170, color: Color(0xFFC9B8FF)));
}

class _SettingRow extends StatelessWidget {
  const _SettingRow({required this.icon, required this.title, required this.subtitle, required this.onTap});
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => ListTile(onTap: onTap, leading: Icon(icon, color: const Color(0xFFC5B4FF)), title: Text(title, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)), subtitle: Text(subtitle, style: const TextStyle(fontSize: 11, color: Colors.white45)), trailing: const Icon(CupertinoIcons.chevron_right, size: 15, color: Colors.white30));
}

class _EqualizerSheet extends StatefulWidget {
  const _EqualizerSheet();
  @override
  State<_EqualizerSheet> createState() => _EqualizerSheetState();
}

class _EqualizerSheetState extends State<_EqualizerSheet> {
  final List<String> _bands = ['60 Hz', '230 Hz', '910 Hz', '3,6 kHz', '14 kHz'];
  final List<double> _values = [0, 0, 0, 0, 0];
  String _preset = 'Personnalisé';
  @override
  Widget build(BuildContext context) => SafeArea(child: Padding(padding: const EdgeInsets.fromLTRB(22, 20, 22, 28), child: Column(mainAxisSize: MainAxisSize.min, children: [
    const Text('Égaliseur', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
    const SizedBox(height: 6),
    const Text('Réglages d’interface — traitement natif à connecter selon la plateforme.', textAlign: TextAlign.center, style: TextStyle(color: Colors.white45, fontSize: 11)),
    const SizedBox(height: 18),
    DropdownButtonFormField<String>(value: _preset, decoration: const InputDecoration(labelText: 'Préréglage'), items: ['Personnalisé', 'Flat', 'Bass Boost', 'Voix', 'Classique', 'Électronique'].map((v) => DropdownMenuItem(value: v, child: Text(v))).toList(), onChanged: (value) => setState(() { _preset = value ?? 'Personnalisé'; final preset = switch (_preset) { 'Bass Boost' => [6.0, 4.0, 0.0, 1.0, 2.0], 'Voix' => [-2.0, 0.0, 4.0, 3.0, 0.0], 'Classique' => [3.0, 2.0, -1.0, 2.0, 3.0], 'Électronique' => [4.0, 2.0, 0.0, 3.0, 4.0], _ => [0.0, 0.0, 0.0, 0.0, 0.0] }; for (var i = 0; i < 5; i++) { _values[i] = preset[i]; } })),
    const SizedBox(height: 18),
    SizedBox(height: 170, child: Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: List.generate(5, (i) => Column(children: [Text('${_values[i].round()} dB', style: const TextStyle(fontSize: 10, color: Colors.white60)), Expanded(child: RotatedBox(quarterTurns: 3, child: Slider(min: -12, max: 12, value: _values[i], onChanged: (v) => setState(() { _values[i] = v; _preset = 'Personnalisé'; })))), Text(_bands[i], style: const TextStyle(fontSize: 10, color: Colors.white54))])))),
    const SizedBox(height: 14),
    SizedBox(width: double.infinity, child: OutlinedButton(onPressed: () => setState(() { _values.fillRange(0, 5, 0); _preset = 'Flat'; }), child: const Text('Réinitialiser'))),
  ])));
}

String _time(Duration duration) {
  final minutes = duration.inMinutes.remainder(60).toString().padLeft(2, '0');
  final seconds = duration.inSeconds.remainder(60).toString().padLeft(2, '0');
  return '$minutes:$seconds';
}
