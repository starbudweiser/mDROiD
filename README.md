# mDROÏD

Sous-système Android natif sur Apple Silicon pour développer et tester vos applications Android dans des fenêtres macOS dédiées.

## About

mDROÏD is a native macOS application (SwiftUI + AppKit) designed for Apple Silicon Macs to run and test Android applications in dedicated macOS windows, without Google Play Services. It is part of the DESKTOP MAC TOOLKIT collection.

- **Authors:** Starbudweiser & Gemini (Google)
- **License:** MIT License. © 2026 Starbudweiser.
- **Disclaimer:** Provided as is, without warranty.
- **Origin:** Inspired by MacSubsystemForAndroid, unaffiliated with its authors.
- **In-app details:** Open `mDROÏD > About mDROÏD` from the menu bar.

## Fonctionnalités

- **Moteur hybride :** lance un sous-système Android ARM64 headless via QEMU et Apple Hypervisor.framework (`hvf`), et détecte aussi vos émulateurs Android SDK (AVD) ainsi que vos téléphones physiques branchés en USB ou Wi-Fi via `adb`.
- **Fenêtres macOS dédiées :** chaque application Android s'ouvre dans sa propre fenêtre via `scrcpy --new-display` selon le profil d'écran choisi (Pixel 9, Compact, Tablette 11", Pliable) et son orientation (Portrait ou Paysage).
- **Lanceurs Dock natifs :** génération automatique d'un paquet `.app` dans `~/Applications/mDROÏD Apps` pour épingler une application Android dans le Dock ou la lancer depuis Spotlight.
- **Outils développeur :**
  - Installation et réinstallation d'APK par glisser-déposer (`adb install -r -d`).
  - Surveillance d'un fichier `.APK` (auto-réinstallation dès qu'une nouvelle compilation Gradle modifie le fichier).
  - Console Logcat en direct filtrée par paquet et par niveau (`V`, `D`, `I`, `W`, `E`), avec copie et nettoyage rapides.
  - Capture d'écran en un clic enregistrée dans `~/Library/Application Support/mDROÏD/Captures`.
- **Passerelles macOS :** notifications système, presse-papiers partagé, détection de manettes de jeu (jusqu'à 8) et son de l'appareil sur le Mac (le micro n'est pas transmis).
- **Interface Flat Mat Design :** thème sombre et thème clair sable, présence configurable (Dock, barre de menus ou les deux), quatre langues (`fr`, `en`, `es`, `it`), mise à jour automatique signée Developer ID.

## Prérequis

- Mac Apple Silicon (M1 ou plus récent), macOS 15 minimum.
- Outils CLI installables via Homebrew (guidé au premier lancement) :

```bash
brew install qemu android-platform-tools scrcpy
```

- Pour le mode VM autonome : une image disque Android ARM64. L'appli peut télécharger LineageOS 23.2 ARM64 (dépôt tiers sur Hugging Face) depuis `Réglages > Sous-système`, ou importer votre propre image `.img` ou `.qcow2`.

## Compilation et installation locale

```bash
# Version de développement isolée (fr.stephan.mdroid.dev, non installée)
DEV=1 ./build_app.sh

# Version locale signée et installée dans ~/Applications/Applications Personnelles
./build_app.sh
```

## Documentation

- Présentation : [PDF français et anglais](docs/mDRO%C3%8FD-presentation-FR-EN.pdf)
- Guide utilisateur : [français](docs/GUIDE_UTILISATEUR.md) · [English](docs/USER_GUIDE_EN.md) · [PDF](docs/mDRO%C3%8FD-guide-FR-EN.pdf)
- Architecture technique : [docs/ARCHITECTURE_DEV.md](docs/ARCHITECTURE_DEV.md) · [PDF](docs/mDROiD_Architecture_Developpeur.pdf)

## Support / Soutenir

Ce projet fait partie du DESKTOP MAC TOOLKIT. Vous pouvez soutenir son développement sur [GitHub Sponsors](https://github.com/sponsors/starbudweiser).
