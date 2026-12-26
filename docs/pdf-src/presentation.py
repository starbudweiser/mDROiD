"""mDROÏD, document « Présentation » (FR | EN)."""
from socle_pdf import *

d = Doc("presentation", ("Présentation", "Overview"), "cover-presentation.jpg")
d.cover(("Essayer ses applications Android dans des fenêtres macOS, sur un Mac Apple Silicon.",
         "Run your Android apps in macOS windows on an Apple Silicon Mac."))
d.toc()

d.opener("1", ("Pourquoi mDROÏD", "Why mDROÏD"),
         ("Pour essayer une nouvelle version d'une appli, il faut souvent brancher un téléphone, taper des commandes et surveiller les journaux dans un autre programme. mDROÏD réunit ces gestes dans une fenêtre.",
          "Trying a new build of an app often means plugging in a phone, typing commands and reading logs in another program. mDROÏD puts those steps in one window."),
         "why.jpg", ("Présentation", "Overview"))

d.add(title(("Présentation", "Overview"), ("Ce que fait mDROÏD", "What mDROÏD does")) +
      cards([("Trois sortes de cibles", "Une machine virtuelle Android lancée par QEMU, les émulateurs Android SDK présents sur le Mac, et les appareils reliés par USB ou Wi-Fi.",
              "Three kinds of targets", "An Android virtual machine run by QEMU, the Android SDK emulators found on the Mac, and devices connected over USB or Wi-Fi."),
             ("Une fenêtre par appli", "scrcpy ouvre l'appli dans sa propre fenêtre macOS, au format d'écran et à l'orientation choisis.",
              "One window per app", "scrcpy opens the app in its own macOS window, with the screen profile and orientation you pick."),
             ("Boucle de développement", "Installation d'un APK par glisser-déposer, réinstallation à chaque recompilation, console Logcat et capture d'écran.",
              "Development loop", "Drag an APK to install it, reinstall on every rebuild, read Logcat and take screenshots."),
             ("Sans compte Google", "mDROÏD n'a besoin ni des services Google Play ni d'un compte Google.",
              "No Google account", "mDROÏD needs neither Google Play Services nor a Google account.")]),
      ("Présentation", "Overview"))

d.add(title(("Fenêtre", "Window"), ("Tout au même endroit", "Everything in one place")) +
      shot("main", ("Cibles, ressources et passerelles à gauche, applications au centre, Logcat en bas. Les applications et les appareils de la capture sont des exemples.",
                    "Targets, resources and bridges on the left, apps in the middle, Logcat at the bottom. The apps and devices in the picture are samples.")),
      ("Présentation", "Overview"))

d.opener("2", ("Comment ça marche", "How it works"),
         ("Choisir une cible, déposer un APK, ouvrir l'appli.", "Pick a target, drop an APK, open the app."),
         "how.jpg", ("Fonctionnement", "How it works"), right=True)

d.add(title(("Fonctionnement", "How it works"), ("En quatre étapes", "In four steps")) +
      steps([("<b>Préparer les outils.</b> QEMU, adb et scrcpy s'installent avec Homebrew. mDROÏD propose de le faire quand adb manque.",
              "<b>Set up the tools.</b> QEMU, adb and scrcpy install through Homebrew. mDROÏD offers to do it when adb is missing."),
             ("<b>Choisir la cible.</b> Démarrez la machine virtuelle ou sélectionnez un appareil déjà branché au lancement de l'appli.",
              "<b>Pick a target.</b> Start the virtual machine or select a device that was plugged in when the app launched."),
             ("<b>Déposer un APK.</b> La feuille d'installation propose un lanceur macOS, la réinstallation automatique et le filtre Logcat.",
              "<b>Drop an APK.</b> The install sheet offers a macOS launcher, automatic reinstall and a Logcat filter."),
             ("<b>Ouvrir.</b> L'application apparaît dans sa propre fenêtre.", "<b>Open.</b> The app shows up in its own window.")]),
      ("Fonctionnement", "How it works"))

d.opener("3", ("En bref", "At a glance"),
         ("La fiche technique et les limites de mDROÏD.", "The specs and the limits of mDROÏD."),
         "logs.jpg", ("En bref", "At a glance"))

d.add(title(("En bref", "At a glance"), ("Fiche technique", "Facts and limits")) +
      table((["Sujet", "Détail"], ["Topic", "Detail"]),
            [(["Version", "1.1.2, licence MIT"], ["Version", "1.1.2, MIT license"]),
             (["Système", "macOS 15 ou plus, Apple Silicon"], ["System", "macOS 15 or later, Apple Silicon"]),
             (["Langues", "français, anglais, espagnol, italien"], ["Languages", "French, English, Spanish, Italian"]),
             (["Outils externes", "QEMU, Android platform-tools, scrcpy"], ["External tools", "QEMU, Android platform-tools, scrcpy"]),
             (["Image Android", "LineageOS 23.2 ARM64 téléchargeable depuis l'appli, ou image .img, .qcow2 à importer"], ["Android image", "LineageOS 23.2 ARM64 downloadable from the app, or your own .img or .qcow2 file"])]) +
      h3(("À savoir", "Good to know")) +
      bullets([("L'image téléchargée vient d'un dépôt tiers sur Hugging Face.", "The downloadable image comes from a third-party repository on Hugging Face."),
               ("Le son de l'appareil arrive sur le Mac ; le micro du Mac n'est pas transmis à Android.", "Device sound plays on the Mac; the Mac microphone is not sent to Android."),
               ("La liste des appareils est lue au lancement de mDROÏD.", "The device list is read when mDROÏD starts.")]),
      ("En bref", "At a glance"))

d.chapter("4", ("Licence et soutien", "License and support"))
d.add(title(("Licence et soutien", "License and support"), ("Libre et gratuit", "Free and open source")) +
      identity("mDROÏD fait partie du DESKTOP MAC TOOLKIT.", "mDROÏD is part of the DESKTOP MAC TOOLKIT.") +
      text(["mDROÏD est publié sous <b>licence MIT</b>, en l'état et sans garantie. Le code est sur <b>github.com/starbudweiser/mDROiD</b>.",
            "Inspiré de MacSubsystemForAndroid, sans lien avec ses auteurs."],
           ["mDROÏD is released under the <b>MIT license</b>, as is and without warranty. The code is at <b>github.com/starbudweiser/mDROiD</b>.",
            "Inspired by MacSubsystemForAndroid, unaffiliated with its authors."], tags=True) +
      note(("<b>♥ Soutenir le projet</b> est facultatif et ne débloque rien : github.com/sponsors/starbudweiser.",
            "<b>♥ Supporting the project</b> is optional and unlocks nothing: github.com/sponsors/starbudweiser.")) +
      stats([("3", ("sortes de cibles", "kinds of targets")), ("5", ("profils d'écran", "screen profiles")), ("4", ("langues", "languages")), ("1.1.2", ("version décrite ici", "version described here"))]),
      ("Licence", "License"))
