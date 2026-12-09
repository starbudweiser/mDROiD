# mDROÎD — Documentation technique et architecture

Version 1.0.0 · Swift 5 (SwiftUI + AppKit) · macOS 15+ Apple Silicon (arm64)

## 1. Vue d'ensemble de l'architecture

mDROÎD est structuré autour d'une séparation nette entre les services système (virtualisation, ADB, streaming vidéo, surveillance de fichiers) et l'interface SwiftUI/AppKit conforme à Socle (Flat Mat Design).

| Module | Rôle |
|---|---|
| `mDROiDApp.swift` | Cycle de vie `NSApplicationDelegate`, fenêtre Flat Mat, positionnement des boutons de fenêtre, présence Dock + barre de menus (`socleShow`), mode silencieux `--silent` et captures `--capture`. |
| `AppState.swift` | État observable central (`@MainActor`), persistance JSON (`Application Support/mDROÎD/state.json`), boucle de télémétrie CPU/RAM et coordination des services. |
| `EnvironmentService.swift` | Détection des binaires (`qemu-system-aarch64`, `adb`, `scrcpy`, `emulator`, `brew`), découverte des images ARM64 et des AVD locaux, installation guidée via Homebrew. |
| `VMManager.swift` | Supervision des processus QEMU (`-M virt,highmem=on -accel hvf -cpu host`) avec redirection ADB `127.0.0.1:5555` et mesure CPU/RAM via `ps`. |
| `ADBClient.swift` | Exécution asynchrone de `adb` (`devices -l`, `pm list packages`, `install -r -d`, `pm clear`, `uninstall`, `exec-out screencap -p`, streaming `logcat -v time`). |
| `ScrcpyLauncher.swift` | Lancement de fenêtres macOS isolées par application Android (`scrcpy --new-display=<WxH/DPI> --start-app=<pkg> --no-vd-destroy-content`) et suivi des processus actifs. |
| `DockBridge.swift` | Génération de paquets lanceurs `.app` autonomes dans `~/Applications/mDROÎD Apps` avec `CFBundleIdentifier` unique. |
| `APKWatcher.swift` | Surveillance périodique de la date de modification des `.APK` suivis pour déclencher une réinstallation automatique après recompilation Gradle. |
| `MacBridges.swift` | Intégration `UNUserNotificationCenter`, `NSPasteboard` et `GCController` (jusqu'à 8 manettes). |
| `Theme.swift` / `L10n.swift` | Tokens dynamiques Flat Mat (sombre `#131316`, clair sable `#ece3d0`, accent `#0a84ff`), coloration du `m` de `mDROÎD`, traductions `fr`, `en`, `es`, `it`. |
| `Updater.swift` / `AboutWindow.swift` | Mise à jour automatique GitHub Releases avec vérification `codesign` TeamID `35KLMK53PN`, fenêtre « À propos » conforme Socle. |

## 2. Isolation de l'édition de développement (.dev)

La variable `DEV=1` dans `build_app.sh` produit `mDROÎD Dev.app` avec :
- `CFBundleIdentifier = fr.stephan.mdroid.dev`
- Dossier de données séparé : `~/Library/Application Support/mDROÎD Dev`
- Dossier de lanceurs séparé : `~/Applications/mDROÎD Dev Apps`
- Désactivation de l'installation automatique de mises à jour (`Paths.isDev`).

## 3. Compilation, signature et notarisation

- **Compilation locale :** `swiftc -O -swift-version 5 -parse-as-library -target arm64-apple-macos15`.
- **Signature :** `/Volumes/OWC 6To/TAF/DEV/_TOOLS/sign_app.sh` (certificat Developer ID stable).
- **Installation locale :** `/Volumes/OWC 6To/TAF/DEV/_TOOLS/build_all.sh mDROÎD` vers `~/Applications/Applications Personnelles`.
- **Release et notarisation :** `./release.sh` (appelle `DEV/_TOOLS/notarize_app.sh` puis crée la release GitHub).
