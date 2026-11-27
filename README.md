# SONORA

Lecteur musical multiplateforme Flutter, pensé pour une bibliothèque locale avec des fonctions connectées facultatives.

## État du projet

Cette première base contient une interface Flutter, une bibliothèque locale persistante, l'import de fichiers audio, la lecture via `just_audio`, une session multimédia `audio_service`, les contrôles de lecture système et une base de réglages. Elle constitue une base de développement et doit encore être complétée et validée sur appareils physiques.

**Fonctions à terminer avant une version de production :**
- égaliseur réellement connecté aux effets audio natifs (l'écran actuel est une interface de réglage, pas encore un DSP actif) ;
- lecture des paroles LRC et synchronisation ;
- widgets d'accueil natifs WidgetKit / Android AppWidget ;
- intégration de services de streaming avec API et licences autorisées ;
- persistance sécurisée des accès aux fichiers iOS et métadonnées/pochettes ;
- tests sur appareils réels, gestion complète des erreurs et accessibilité.

Le Bluetooth et les sorties audio sont sélectionnés par le système iOS/Android ; SONORA utilise la session audio et les commandes multimédias du système plutôt que de contourner son gestionnaire de périphériques.

## Prérequis

- Flutter stable (Dart 3.4 ou supérieur)
- Android Studio / Android SDK pour Android
- macOS + Xcode pour compiler iOS
- Java 17 pour Android Gradle

## Préparer les projets natifs

Les dossiers Android et iOS sont générés à partir du modèle officiel Flutter afin d'éviter de maintenir des fichiers natifs obsolètes dans cette archive :

```bash
./scripts/bootstrap_platforms.sh
flutter pub get
```

## Lancer

```bash
flutter run
```

## Construire Android

```bash
flutter build apk --release
```

APK : `build/app/outputs/flutter-apk/app-release.apk`

## Construire iOS

Sur macOS avec Xcode :

```bash
flutter build ipa --release --no-codesign
```

Ce build est non signé et ne peut pas être installé directement sur un iPhone. Pour distribuer une IPA installable, configurez la signature Apple (certificat, profil de provisioning et équipe de développement) dans Xcode ou dans un workflow CI sécurisé. Ne stockez jamais les certificats ou mots de passe dans le dépôt.

## GitHub Actions

Les workflows `.github/workflows/android.yml`, `ios.yml` et `quality.yml` génèrent les plateformes natives, récupèrent les dépendances, exécutent l'analyse et les tests, puis construisent les artefacts. Les builds Android et iOS tournent sur des runners différents ; iOS requiert macOS.

Les tags `v*` publient l'APK dans une GitHub Release. L'IPA de CI est non signée ; une signature Apple reste nécessaire pour une distribution publique ou une installation directe.

## Formats audio

L'import utilise le sélecteur de fichiers du système et le moteur audio décode les formats pris en charge par la plateforme et ses codecs. La prise en charge exacte dépend de l'OS et du fichier.
