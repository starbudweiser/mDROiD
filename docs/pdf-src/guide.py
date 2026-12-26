"""mDROÏD, document « Guide d'utilisation » (FR | EN)."""
from socle_pdf import *

d = Doc("guide", ("Guide d'utilisation", "User Guide"), "cover-guide.jpg")
d.cover(("Premier lancement, installation d'APK, fenêtres d'applications, Logcat et réglages.",
         "First launch, APK installs, app windows, Logcat and settings."))
d.toc()

# 1
d.opener("1", ("Démarrer", "Getting started"),
         ("Les outils, l'image Android et la première cible.", "The tools, the Android image and your first target."),
         "start.jpg", ("Démarrer", "Start"))

d.add(title(("Démarrer", "Start"), ("Premier lancement", "First launch")) +
      shot("onboarding", ("Cet écran s'affiche quand adb est introuvable.", "This screen appears when adb cannot be found.")) +
      bullets([("<b>Installer les outils via Homebrew</b> installe QEMU, platform-tools et scrcpy s'ils manquent. Homebrew doit être présent.", "<b>Install tools via Homebrew</b> installs QEMU, platform-tools and scrcpy when missing. Homebrew must already be there."),
               ("<b>Télécharger LineageOS</b> récupère l'image ARM64 (dépôt tiers sur Hugging Face) et l'extrait.", "<b>Download LineageOS</b> fetches the ARM64 image (third-party Hugging Face repository) and unpacks it."),
               ("<b>Continuer (USB / Aperçu)</b> ferme l'écran pour travailler avec un appareil relié.", "<b>Continue (USB / Preview)</b> closes the screen so you can work with a connected device.")]),
      ("Démarrer", "Start"))

d.add(title(("Démarrer", "Start"), ("La fenêtre principale", "The main window")) +
      shot_marked("main", [(25.5, 17), (25.5, 34), (25.5, 54), (80, 4.5), (62, 40), (75, 92)],
          [("Cibles Android. Un point vert signale une cible active.", "Android targets. A green dot marks an active one."),
           ("Ressources de la machine virtuelle, orientation et profil Éco, Équilibré ou Perf.", "Virtual machine resources, orientation and Eco, Balanced or Perf profile."),
           ("Passerelles : notifications, presse-papiers, manettes, audio.", "Bridges: notifications, clipboard, gamepads, audio."),
           ("État de la cible, Écran complet, Redémarrer, Arrêter, Capture et orientation.", "Target status, Full display, Restart, Stop, Screenshot and orientation."),
           ("Applications, recherche et filtres Toutes, Mes applis, Actives.", "Apps, search and the All, My apps and Running filters."),
           ("Logcat.", "Logcat.")]),
      ("Démarrer", "Start"))

d.add(title(("Cibles", "Targets"), ("Choisir où tourne l'appli", "Choose where the app runs")) +
      table((["Cible", "Ce qu'il faut savoir"], ["Target", "What to know"]),
            [(["VM (sous-système)", "Démarrer lance QEMU avec l'accélération Apple HVF, sans fenêtre. La connexion adb peut demander jusqu'à une minute."], ["VM (subsystem)", "Start launches QEMU with Apple HVF acceleration, without a window. The adb connection can take up to a minute."]),
             (["AV (émulateur SDK)", "Les AVD de ~/.android/avd sont listés. Pour installer et ouvrir des applis, cliquez sur Démarrer et attendez qu'il soit actif. Lancé ailleurs avant mDROÏD, il apparaît sous « emulator-… »."], ["AV (SDK emulator)", "AVDs in ~/.android/avd are listed. To install and open apps, click Start and wait until it is running. One launched elsewhere before mDROÏD shows up as “emulator-…”."]),
             (["US (USB)", "Activez le débogage USB sur l'appareil et acceptez la demande d'autorisation."], ["US (USB)", "Turn on USB debugging on the device and accept the authorization prompt."]),
             (["WF (Wi-Fi)", "Un appareil déjà connecté avec adb connect."], ["WF (Wi-Fi)", "A device already connected with adb connect."])]) +
      note(("Branchez l'appareil avant de lancer mDROÏD : la liste est lue au démarrage.", "Plug the device in before launching mDROÏD: the list is read at startup.")),
      ("Cibles", "Targets"))

# 2
d.opener("2", ("Installer et ouvrir", "Install and open"),
         ("Un APK déposé sur la fenêtre devient une appli qu'on ouvre, épingle et réinstalle.", "An APK dropped on the window becomes an app you can open, pin and reinstall."),
         "install.jpg", ("Applications", "Apps"), right=True)

d.add(title(("Applications", "Apps"), ("La feuille d'installation", "The install sheet")) +
      shot("sheet", ("Glissez un fichier .APK sur la fenêtre, ou cliquez sur Installer un APK.", "Drag an .APK onto the window, or click Install APK.")) +
      bullets([("<b>Lanceur macOS</b> : une .app dans ~/Applications/mDROÏD Apps, pour le Dock ou Spotlight.", "<b>macOS launcher</b>: an .app in ~/Applications/mDROÏD Apps, for the Dock or Spotlight."),
               ("<b>Réinstallation au build</b> : le fichier est surveillé et réinstallé sur la cible sélectionnée à chaque modification.", "<b>Reinstall on build</b>: the file is watched and reinstalled on the selected target after each change."),
               ("<b>Filtrer Logcat</b> : sélectionne le paquet installé.", "<b>Filter Logcat</b>: selects the installed package.")]),
      ("Applications", "Apps"))

d.add(title(("Applications", "Apps"), ("Au quotidien", "Day to day")) +
      table((["Action", "Effet"], ["Action", "Effect"]),
            [(["Ouvrir / Afficher", "Ouvre l'appli dans sa fenêtre scrcpy, ou la ramène devant."], ["Open / Show", "Opens the app in its scrcpy window, or brings it forward."]),
             (["Réinstaller", "Sur les applis marquées Dev : réinstalle le même fichier APK."], ["Reinstall", "On apps tagged Dev: reinstalls the same APK file."]),
             (["⋯ Créer un lanceur Dock", "Sur les autres applis : ajoute la .app de lancement."], ["⋯ Create Dock launcher", "On other apps: adds the launcher .app."]),
             (["⋯ Effacer les données", "Vide les données de l'appli, immédiatement et sans confirmation."], ["⋯ Clear data", "Wipes the app data, right away and without confirmation."]),
             (["⋯ Désinstaller", "Retire l'appli de la cible, sans confirmation, et met son lanceur à la corbeille."], ["⋯ Uninstall", "Removes the app from the target, without confirmation, and moves its launcher to the Trash."]),
             (["Écran complet", "Recopie l'écran entier de la cible dans une fenêtre."], ["Full display", "Mirrors the whole target screen in a window."])]) +
      note(("Un lanceur garde la cible, le format d'écran et les passerelles du jour de sa création. La cible doit être allumée ; recréez le lanceur si vous en changez.",
            "A launcher keeps the target, screen format and bridges it was created with. The target must be running; create the launcher again if you change them.")),
      ("Applications", "Apps"))

# 3
d.opener("3", ("Journaux et captures", "Logs and screenshots"),
         ("Suivre ce que fait l'appli pendant qu'elle tourne.", "Follow what the app does while it runs."),
         "logs.jpg", ("Développement", "Development"))

d.add(title(("Développement", "Development"), ("Logcat et captures", "Logcat and screenshots")) +
      bullets([("La console suit la cible active. Elle affiche les lignes qui contiennent le dernier mot de l'identifiant de l'appli sélectionnée, ainsi que les avertissements et les erreurs de tout le système.", "The console follows the active target. It shows lines that contain the last word of the selected app's identifier, plus warnings and errors from the whole system."),
               ("<kbd>V</kbd> <kbd>D</kbd> <kbd>I</kbd> <kbd>W</kbd> <kbd>E</kbd> fixent le niveau minimal. La fenêtre montre les 30 dernières lignes.", "<kbd>V</kbd> <kbd>D</kbd> <kbd>I</kbd> <kbd>W</kbd> <kbd>E</kbd> set the minimum level. The window shows the last 30 lines."),
               ("<b>Copier</b> met dans le presse-papiers les lignes gardées en mémoire (200 au plus). <b>Vider</b> les efface.", "<b>Copy</b> puts the lines held in memory (200 at most) on the clipboard. <b>Clear</b> empties them."),
               ("<b>Capture</b> enregistre un PNG dans <code>~/Library/Application Support/mDROÏD/Captures</code> et le montre dans le Finder.", "<b>Screenshot</b> saves a PNG in <code>~/Library/Application Support/mDROÏD/Captures</code> and reveals it in Finder."),
               ("<b>Orientation</b> change la rotation de la cible et suspend sa rotation automatique. Les réglages d'origine reviennent quand vous quittez mDROÏD ou arrêtez la cible.", "<b>Orientation</b> changes the target rotation and suspends auto-rotate. The original settings come back when you quit mDROÏD or stop the target.")]),
      ("Développement", "Development"))

# 4
d.opener("4", ("Réglages", "Settings"),
         ("Quatre onglets, ouverts avec ⌘, ou le bouton en bas du panneau.", "Four tabs, opened with ⌘, or the button at the bottom of the sidebar."),
         "settings.jpg", ("Réglages", "Settings"), right=True)

d.add(title(("Réglages", "Settings"), ("Général et sous-système", "General and subsystem")) +
      shot("set-general", ("Thème, présence dans macOS et emplacement des outils.", "Theme, presence in macOS and tool locations."), width="70%") +
      shot("set-subsystem", ("Profil de performances, image disque, format d'écran et orientation.", "Performance profile, disk image, screen profile and orientation."), width="70%"),
      ("Réglages", "Settings"))

d.add(title(("Réglages", "Settings"), ("Les choix", "The options")) +
      table((["Réglage", "Valeurs"], ["Setting", "Values"]),
            [(["Performances", "Éco : 2 vCPU, 2 Go. Équilibré : 4 vCPU, 4 Go. Perf : 6 vCPU, 6 Go. Pris en compte au prochain démarrage."], ["Performance", "Eco: 2 vCPU, 2 GB. Balanced: 4 vCPU, 4 GB. Perf: 6 vCPU, 6 GB. Applied at the next start."]),
             (["Profil d'écran", "Écran de l'appareil, Pixel 9, Compact, Tablette 11\", Pliable."], ["Screen profile", "Device screen, Pixel 9, Compact, Tablet 11\", Foldable."]),
             (["Présence", "Dock, Dock et barre de menus, barre de menus seule."], ["Presence", "Dock, Dock and menu bar, menu bar only."]),
             (["Image disque", "Télécharger à nouveau remplace le système et garde le disque de données vdb.qcow2. La machine doit être arrêtée."], ["Disk image", "Downloading again replaces the system and keeps the vdb.qcow2 data disk. The machine must be stopped."])]),
      ("Réglages", "Settings"))

d.add(title(("Réglages", "Settings"), ("Passerelles", "Bridges")) +
      shot("set-bridges", ("Les mêmes interrupteurs que dans le panneau latéral.", "The same switches as in the sidebar."), width="80%") +
      bullets([("<b>Notifications</b> : mDROÏD prévient quand un APK est installé. Les notifications Android ne sont pas relayées.", "<b>Notifications</b>: mDROÏD tells you when an APK is installed. Android notifications are not forwarded."),
               ("<b>Presse-papiers</b> : synchronisation scrcpy entre le Mac et Android.", "<b>Clipboard</b>: scrcpy sync between the Mac and Android."),
               ("<b>Manettes</b> : transmises à Android ; le compteur va jusqu'à 8.", "<b>Gamepads</b>: forwarded to Android; the counter goes up to 8."),
               ("<b>Audio / Micro</b> : le son de l'appareil sort sur le Mac. Le micro n'est pas transmis.", "<b>Audio / Mic</b>: device sound plays on the Mac. The microphone is not forwarded.")]),
      ("Réglages", "Settings"))

d.chapter("5", ("Dépannage et licence", "Troubleshooting and license"))
d.add(title(("Dépannage", "Troubleshooting"), ("Quand ça coince", "When something goes wrong")) +
      table((["Symptôme", "À vérifier"], ["Symptom", "Check"]),
            [(["Appareil absent", "Débogage USB actif et autorisé, puis relancer mDROÏD."], ["Missing device", "USB debugging on and authorized, then relaunch mDROÏD."]),
             (["Aucune image ARM64", "Réglages, Sous-système : télécharger ou importer une image."], ["No ARM64 image", "Settings, Subsystem: download or import an image."]),
             (["La fenêtre d'appli ne s'ouvre pas", "La version d'Android doit accepter les écrans virtuels de scrcpy. Sinon utilisez Écran complet."], ["App window does not open", "The Android version must support scrcpy virtual displays. Otherwise use Full display."])]) +
      identity("mDROÏD 1.1.2, licence MIT, fourni en l'état et sans garantie. DESKTOP MAC TOOLKIT.", "mDROÏD 1.1.2, MIT license, provided as is and without warranty. DESKTOP MAC TOOLKIT.") +
      note(("Code et nouvelles versions : github.com/starbudweiser/mDROiD. Soutien facultatif : github.com/sponsors/starbudweiser.",
            "Code and releases: github.com/starbudweiser/mDROiD. Optional support: github.com/sponsors/starbudweiser.")),
      ("Dépannage", "Troubleshooting"))
