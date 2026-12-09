# mDROÏD — Plan d'architecture et état d'avancement

## 1. Objectif
Application macOS native en Swift (SwiftUI + AppKit), inspirée de MacSubsystemForAndroid (MAS), dédiée au développement et au test d'applications Android sur Apple Silicon :
- Sous-système Android ARM64 headless via QEMU + Apple Hypervisor.framework (HVF) avec image LineageOS ARM64 (hors Google Play).
- Mode hybride : détection automatique des émulateurs Android SDK (AVD) et des téléphones physiques branchés en USB/Wi-Fi via `adb`.
- Fenêtres natives indépendantes par application Android via `scrcpy --new-display` (avec lanceurs `.app` générés pour le Dock dans `~/Applications/mDROÏD Apps`).
- Outils développeur intégrés : installation/réinstallation `.APK` par glisser-déposer, surveillance de fichier `.APK` (auto-réinstallation après recompilation Gradle), console Logcat filtrée par paquet et niveau, capture d'écran, profils d'écran/DPI, passerelles macOS (notifications, presse-papiers, manettes, audio/micro).

## 2. Choix validés
- **Design** : Flat Mat Design (Socle — sombre `#131316` / clair sable `#ece3d0`, surfaces mates opaques, capsules flottantes, couleur d'accent bleu `#0a84ff` avec texte blanc `#ffffff`).
- **Moteur** : Hybride (QEMU HVF + détection ADB pour AVD et appareils USB/Wi-Fi).
- **Présence** : Dock + barre de menus (icône en couleur, menu ouvert par `statusItem.socleShow(menu)`).
- **Auteurs** : Starbudweiser & Gemini (Google).
- **Langues** : `fr`, `en`, `es`, `it` (aucun texte visible en dur).
- **Collection** : DESKTOP MAC TOOLKIT (`~/Applications/Applications Personnelles`).

## 3. Architecture Swift (Package SPM)
```
mDROÏD/
├── Package.swift
├── Sources/
│   ├── mDROiDApp.swift          # Point d'entrée NSApplication / AppDelegate, fenêtre Flat Mat, présence Dock + barre de menus
│   ├── Socle.swift              # Copié/synchronisé depuis Socle (tokens, AboutWindow, socleShow, socleCenter)
│   ├── Theme.swift              # Couleurs Flat Mat Design (sombre / clair sable), modificateur .mat()
│   ├── L10n.swift               # Internationalisation fr / en / es / it
│   ├── Models.swift             # AndroidTarget (VM / AVD / USB), AndroidApp, PowerProfile, ScreenProfile, BridgeState, LogEntry
│   ├── EnvironmentService.swift # Détection brew, qemu-system-aarch64, adb, scrcpy, emulator, images Android + installation guidée
│   ├── VMManager.swift          # Pilotage QEMU ARM64 (HVF), profils d'énergie, métriques CPU/RAM, démarrage/arrêt/redémarrage
│   ├── ADBClient.swift          # Découverte cibles (`adb devices -l`), liste paquets, install/reinstall APK, capture, Logcat streaming
│   ├── ScrcpyLauncher.swift     # Lancement de fenêtres dédiées par app (`scrcpy --new-display --start-app=`), gestion des processus actifs
│   ├── DockBridge.swift         # Extraction icône APK/paquet + génération de mini-lanceurs `.app` dans ~/Applications/mDROÏD Apps
│   ├── APKWatcher.swift         # Surveillance FSEvents/DispatchSource d'un .APK pour réinstallation automatique au build
│   ├── MacBridges.swift         # Passerelles macOS : notifications (UNUserNotificationCenter), presse-papiers, manettes (GCController), audio/micro
│   ├── AppState.swift           # ObservableObject central reliant les services à l'UI
│   ├── MainView.swift           # Fenêtre principale Flat Mat (barre latérale, capsules d'outils, liste d'apps, Logcat)
│   ├── OnboardingView.swift     # Assistant premier lancement et vérification des dépendances
│   ├── InstallAPKSheet.swift    # Feuille flottante (rayon 26) d'installation APK + création lanceur Dock
│   ├── SettingsView.swift       # Fenêtre Réglages (620 px, 4 onglets : Général, Sous-système, Passerelles, Mises à jour)
│   ├── Updater.swift            # Mise à jour automatique via GitHub Releases (vérification signature Developer ID)
│   └── AboutWindow.swift        # Fenêtre « À propos » conforme Socle
├── assets/
│   ├── AppIcon-1024.png         # Icône plate (motif clair/blanc sur fond vert émeraude, sans effet ni ombre)
│   ├── AppIcon.icns             # Icône macOS générée depuis AppIcon-1024.png
│   └── FolderIcon.png           # Icône de dossier bleu nuit (via Socle/outils/icone_dossier.sh)
├── docs/
│   ├── GUIDE_UTILISATEUR.md     # Documentation complète + export PDF
│   ├── ARCHITECTURE_DEV.md      # Documentation technique + export PDF
│   └── *.pdf                    # PDF générés à la fin du dev
├── maquettes/
│   ├── maquettes.html           # Maquettes comparatives (3 designs Socle)
│   └── maquettes-flat-mat.html  # Maquettes détaillées Flat Mat Design (5 écrans)
├── build.sh                     # Build .dev et production, signature Developer ID via DEV/_TOOLS/sign_app.sh
└── release.sh                   # Packaging ZIP + notarisation via DEV/_TOOLS/notarize_app.sh
```

## 4. Flux principaux
1. **Démarrage** : `EnvironmentService` vérifie `qemu-system-aarch64`, `adb`, `scrcpy` et les images/cibles. Si rien n'est prêt, affichage de `OnboardingView` ; sinon `ADBClient` scanne les cibles (`VM`, `AVD`, `USB`).
2. **Sous-système QEMU HVF** : `VMManager` démarre `qemu-system-aarch64 -accel hvf -cpu host ...` avec redirection ADB (`127.0.0.1:5555`), puis `ADBClient` s'y connecte.
3. **Installation & test d'un APK** : glisser-déposer ou `InstallAPKSheet` -> `adb -s <target> install -r <apk>` -> optionnellement `DockBridge` crée `<App>.app` et `APKWatcher` surveille le fichier pour réinstaller à chaque nouveau build.
4. **Ouverture en fenêtre native** : `ScrcpyLauncher` ouvre `scrcpy -s <target> --new-display=<WxH/DPI> --start-app=<package>` (ou fallback affichage principal si l'appareil ne supporte pas `--new-display`).
5. **Logcat en direct** : `ADBClient` stream `adb -s <target> logcat -v time --pid=<pid>` dans le bandeau Logcat filtrable par niveau.

## 5. Étapes de réalisation
- [x] Étape 1 : Maquettes comparatives (`maquettes/maquettes.html`)
- [x] Étape 2 : Choix du design (Flat Mat Design) et des options
- [x] Étape 3 : Maquettes détaillées (`maquettes/maquettes-flat-mat.html`) et architecture (`ETAT.md`)
- [x] Étape 4 : Validation (« go ») par Stéphan
- [x] Étape 5 : Création icône d'appli + icône de dossier bleu nuit (+ ajout iCONIQ « MES APPLICATIONS »)
- [x] Étape 6 : Développement Swift complet (cœur VM/ADB/scrcpy/DockBridge/Watcher + UI Flat Mat + 4 langues + Updater + About)
- [x] Étape 7 : Build `.dev`, tests unitaires & essais visuels (captures comparées à la maquette dans les deux thèmes)
- [x] Étape 8 : Installation locale (`build_all.sh mDROÏD`)
- [x] Étape 9 : Documentation complète (README, guides Markdown et PDF)
- [x] Étape 10 : Validation finale (« on notarise et pousse ? »)
