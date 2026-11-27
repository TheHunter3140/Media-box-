# État de développement — SONORA 1.0.0 (base initiale)

## Présent dans cette livraison
- Application Flutter avec identité visuelle SONORA.
- Navigation Accueil / Titres / Favoris / Réglages.
- Import multiple de fichiers audio via le sélecteur du système.
- Persistance de la bibliothèque et des favoris.
- Lecture, pause, précédent, suivant, seek et file de lecture via `just_audio`.
- Session et contrôles multimédias système via `audio_service` et `audio_session`.
- Workflows GitHub Actions Android, iOS et qualité.
- Script de génération des projets natifs Android/iOS et configuration audio en arrière-plan.

## À ne pas considérer comme terminé
- L'égaliseur est actuellement une interface de réglage, sans connexion à un moteur DSP natif.
- Les paroles synchronisées LRC sont prévues mais pas encore implémentées.
- Les widgets d'écran d'accueil nécessitent des extensions natives WidgetKit et Android AppWidget.
- Le streaming nécessite l'intégration d'un fournisseur, ses API, ses licences et sa gestion des droits.
- Les playlists personnalisées, l'extraction complète des métadonnées et les pochettes intégrées restent à développer.
- La sélection de périphériques Bluetooth est laissée au système ; le lecteur utilise la sortie active et les commandes multimédias.

## Validation
L'environnement de création utilisé pour cette archive ne dispose pas du SDK Flutter, de Dart ni de Xcode. Les fichiers n'ont donc pas pu être compilés ici. Les workflows CI sont fournis pour effectuer `flutter analyze`, `flutter test`, le build APK sur Linux et le build iOS sur macOS.

Une IPA non signée n'est pas installable sur un iPhone. La distribution nécessite un certificat et un profil Apple valides.
