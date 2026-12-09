# mDROÏD — Guide utilisateur

Version 1.0.0 · Collection DESKTOP MAC TOOLKIT · Starbudweiser & Gemini (Google)

## 1. Présentation

mDROÏD exécute et pilote vos applications Android sur Mac Apple Silicon dans des fenêtres macOS indépendantes, sans nécessiter Google Play Services ni compte Google. L'application gère trois types de cibles Android depuis une seule interface :

1. **Sous-système QEMU (Apple HVF) :** une machine virtuelle Android ARM64 headless démarrée localement avec accélération matérielle Hypervisor.framework.
2. **Émulateurs Android SDK (AVD) :** les appareils virtuels existants dans `~/.android/avd`.
3. **Appareils physiques (USB ou Wi-Fi) :** tout téléphone ou tablette Android connecté avec le débogage USB actif.

## 2. Premier lancement

À la première ouverture, mDROÏD vérifie la présence des outils requis :

- `qemu-system-aarch64` (virtualisation ARM64 via Apple HVF)
- `adb` (`android-platform-tools`, pont de commandes et Logcat)
- `scrcpy` (affichage vidéo et fenêtres dédiées par application)
- Une image disque Android ARM64 (`.img` ou `.qcow2`) pour le mode VM autonome.

Si Homebrew est présent, le bouton **Installer les outils via Homebrew** installe automatiquement les paquets manquants. Vous pouvez également cliquer sur **Continuer (USB / Aperçu)** pour travailler directement avec un appareil branché en USB.

## 3. Installer et tester un APK

1. Glissez-déposez un fichier `.APK` n'importe où dans la fenêtre, ou cliquez sur **+ Installer un APK…** en bas de la barre latérale.
2. Choisissez les options souhaitées dans la feuille d'installation :
   - **Créer un lanceur macOS (Dock) :** génère un paquet `<Nom>.app` dans `~/Applications/mDROÏD Apps` pour lancer l'application depuis le Dock ou Spotlight.
   - **Réinstallation automatique au build :** surveille le fichier `.APK` (par exemple `app/build/outputs/apk/debug/app-debug.apk`). À chaque recompilation, mDROÏD réinstalle automatiquement le nouvel APK sur la cible active.
   - **Filtrer Logcat après installation :** sélectionne le paquet dans le panneau Logcat inférieur.
3. Cliquez sur **Ouvrir** dans la liste pour afficher l'application dans sa fenêtre dédiée.

## 4. Console Logcat et captures

- Le panneau **Logcat** en bas de la carte principale affiche les journaux en temps réel de l'application sélectionnée.
- Filtrez l'affichage par niveau minimal : `V` (Verbose), `D` (Debug), `I` (Info), `W` (Avertissement) ou `E` (Erreur).
- Le bouton **Capture** dans la barre supérieure enregistre une capture PNG de la cible active dans `~/Library/Application Support/mDROÏD/Captures` et la révèle dans le Finder.

## 5. Réglages et présence macOS

Ouvrez les réglages via l'icône en bas de la barre latérale ou le raccourci `⌘,` :

- **Général :** choix du thème (Clair sable, Sombre, Auto), présence dans macOS (Dock, Dock + Barre de menus, Barre de menus seule) et chemins des outils CLI.
- **Sous-système :** profil de performances VM (Éco : 2 vCPU / 2 Go, Équilibré : 4 vCPU / 4 Go, Perf : 6 vCPU / 6 Go), sélection de l'image disque ARM64, profil d'écran (Pixel 9, Compact, Tablette 11", Pliable) et orientation.
- **Passerelles :** activation des notifications macOS, du presse-papiers partagé, des manettes de jeu (jusqu'à 8) et de l'audio/micro.
- **Mises à jour :** recherche automatique quotidienne dans les releases GitHub avec vérification de signature Developer ID.
