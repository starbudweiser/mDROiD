# mDROÏD : guide utilisateur

Version 1.1.2 · DESKTOP MAC TOOLKIT · Starbudweiser & Gemini (Google) · [English version](USER_GUIDE_EN.md)

mDROÏD installe, ouvre et observe des applications Android depuis un Mac Apple Silicon (macOS 15 ou plus). Chaque appli s'affiche dans sa propre fenêtre. Ni les services Google Play ni un compte Google ne sont nécessaires.

## Les cibles

| Cible | Ce qu'il faut savoir |
|---|---|
| VM (sous-système) | **Démarrer** lance QEMU avec l'accélération Apple HVF, sans fenêtre. La connexion adb peut demander jusqu'à une minute. |
| AV (émulateur SDK) | Les AVD de `~/.android/avd` sont listés. Pour installer et ouvrir des applis, cliquez sur **Démarrer** et attendez qu'il soit actif. Un émulateur lancé ailleurs avant mDROÏD apparaît sous « emulator-… ». |
| US (USB) | Activez le débogage USB sur l'appareil et acceptez la demande d'autorisation. |
| WF (Wi-Fi) | Un appareil déjà connecté avec `adb connect`. |

La liste des appareils est lue au lancement : branchez l'appareil avant d'ouvrir mDROÏD.

## Premier lancement

Quand `adb` est introuvable, un écran d'accueil montre l'état de QEMU, des platform-tools, de scrcpy et de l'image Android.

- **Installer les outils via Homebrew** installe les paquets manquants. Homebrew doit être présent.
- **Télécharger LineageOS** récupère une image LineageOS 23.2 ARM64 depuis un dépôt tiers sur Hugging Face et l'extrait.
- **Continuer (USB / Aperçu)** ferme l'écran pour travailler avec un appareil relié.

Pour utiliser votre propre image `.img` ou `.qcow2` : Réglages, Sous-système, **Importer une image**.

## Installer un APK

1. Glissez le fichier `.APK` sur la fenêtre, ou cliquez sur **Installer un APK**.
2. Choisissez les options :
   - **Créer un lanceur macOS (Dock)** : une `.app` dans `~/Applications/mDROÏD Apps`, pour le Dock ou Spotlight.
   - **Réinstallation automatique au build** : le fichier est surveillé et réinstallé sur la cible sélectionnée à chaque modification.
   - **Filtrer Logcat après installation**.
3. Cliquez sur **Ouvrir** dans la liste.

Un lanceur garde la cible, le format d'écran et les passerelles du jour de sa création. La cible doit être allumée.

## Actions sur une appli

- Applis marquées **Dev** : **Ouvrir** et **Réinstaller**.
- Autres applis : menu **⋯** avec **Créer un lanceur Dock**, **Effacer les données** et **Désinstaller**. Ces deux dernières actions s'exécutent sans demander de confirmation. Désinstaller met aussi le lanceur de l'appli à la corbeille.
- **Écran complet** recopie tout l'écran de la cible dans une fenêtre.

Si une fenêtre d'appli ne s'ouvre pas, la version d'Android n'accepte peut-être pas les écrans virtuels de scrcpy. Utilisez alors **Écran complet**.

## Logcat et captures

La console suit la cible active. Elle affiche les lignes qui contiennent le dernier mot de l'identifiant de l'appli sélectionnée, ainsi que les avertissements et les erreurs de tout le système. Les boutons `V D I W E` fixent le niveau minimal. **Copier** prend les lignes gardées en mémoire (200 au plus), **Vider** les efface.

**Capture** enregistre un PNG dans `~/Library/Application Support/mDROÏD/Captures` et le montre dans le Finder.

Changer l'**orientation** suspend la rotation automatique de la cible. Les réglages d'origine reviennent quand vous quittez mDROÏD ou arrêtez la cible. Si l'appareil a été débranché entre-temps, ils sont rendus au prochain lancement qui le détecte.

## Réglages (⌘,)

- **Général** : thème (Clair, Sombre, Auto), présence (Dock, Dock et barre de menus, barre seule), emplacement des outils.
- **Sous-système** : profil Éco (2 vCPU, 2 Go), Équilibré (4 vCPU, 4 Go) ou Perf (6 vCPU, 6 Go), image disque, profil d'écran (Écran de l'appareil, Pixel 9, Compact, Tablette 11", Pliable), orientation. Un nouveau téléchargement de l'image garde le disque de données `vdb.qcow2` ; arrêtez d'abord la machine.
- **Passerelles** :
  - Notifications : mDROÏD prévient quand un APK est installé. Les notifications Android ne sont pas relayées.
  - Presse-papiers : synchronisation entre le Mac et Android.
  - Manettes : transmises à Android.
  - Audio / Micro : le son de l'appareil sort sur le Mac. Le micro n'est pas transmis.
- **Mises à jour** : recherche quotidienne dans les versions GitHub, avec vérification de la signature Developer ID.

mDROÏD existe en français, anglais, espagnol et italien. Licence MIT, fourni en l'état et sans garantie. Inspiré de MacSubsystemForAndroid, sans lien avec ses auteurs.
