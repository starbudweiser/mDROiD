# mDROÏD: user guide

Version 1.1.2 · DESKTOP MAC TOOLKIT · Starbudweiser & Gemini (Google) · [Version française](GUIDE_UTILISATEUR.md)

mDROÏD installs, opens and watches Android apps from an Apple Silicon Mac (macOS 15 or later). Each app gets its own window. You need neither Google Play Services nor a Google account.

## Targets

| Target | What to know |
|---|---|
| VM (subsystem) | **Start** launches QEMU with Apple HVF acceleration, without a window. The adb connection can take up to a minute. |
| AV (SDK emulator) | AVDs in `~/.android/avd` are listed. To install and open apps, click **Start** and wait until it is running. One launched elsewhere before mDROÏD shows up as “emulator-…”. |
| US (USB) | Turn on USB debugging on the device and accept the authorization prompt. |
| WF (Wi-Fi) | A device already connected with `adb connect`. |

The device list is read at launch, so plug the device in before opening mDROÏD.

## First launch

When `adb` cannot be found, a welcome screen shows the state of QEMU, platform-tools, scrcpy and the Android image.

- **Install tools via Homebrew** installs the missing packages. Homebrew must already be there.
- **Download LineageOS** fetches a LineageOS 23.2 ARM64 image from a third-party Hugging Face repository and unpacks it.
- **Continue (USB / Preview)** closes the screen so you can work with a connected device.

To use your own `.img` or `.qcow2` image: Settings, Subsystem, **Import image**.

## Installing an APK

1. Drop the `.APK` file on the window, or click **Install APK**.
2. Pick the options:
   - **Create macOS launcher (Dock)**: an `.app` in `~/Applications/mDROÏD Apps`, for the Dock or Spotlight.
   - **Auto-reinstall on build**: the file is watched and reinstalled on the selected target after each change.
   - **Filter Logcat after install**.
3. Click **Open** in the list.

A launcher keeps the target, screen format and bridges it was created with. The target must be running.

## App actions

- Apps tagged **Dev**: **Open** and **Reinstall**.
- Other apps: the **⋯** menu with **Create Dock launcher**, **Clear data** and **Uninstall**. The last two run without asking for confirmation. Uninstall also moves the app's launcher to the Trash.
- **Full display** mirrors the whole target screen in a window.

If an app window does not open, the Android version may not support scrcpy virtual displays. Use **Full display** instead.

## Logcat and screenshots

The console follows the active target. It shows lines that contain the last word of the selected app's identifier, plus warnings and errors from the whole system. The `V D I W E` buttons set the minimum level. **Copy** takes the lines held in memory (200 at most) and **Clear** empties them.

**Screenshot** saves a PNG in `~/Library/Application Support/mDROÏD/Captures` and reveals it in Finder.

Changing **orientation** suspends auto-rotate on the target. The original settings come back when you quit mDROÏD or stop the target. If the device was unplugged in the meantime, they are restored at the next launch that detects it.

## Settings (⌘,)

- **General**: theme (Light, Dark, Auto), presence (Dock, Dock and menu bar, menu bar only), tool locations.
- **Subsystem**: Eco (2 vCPU, 2 GB), Balanced (4 vCPU, 4 GB) or Perf (6 vCPU, 6 GB) profile, disk image, screen profile (Device screen, Pixel 9, Compact, Tablet 11", Foldable), orientation. Downloading the image again keeps the `vdb.qcow2` data disk; stop the machine first.
- **Bridges**:
  - Notifications: mDROÏD tells you when an APK is installed. Android notifications are not forwarded.
  - Clipboard: sync between the Mac and Android.
  - Gamepads: forwarded to Android.
  - Audio / Mic: device sound plays on the Mac. The microphone is not forwarded.
- **Updates**: daily check of GitHub releases, with Developer ID signature verification.

mDROÏD is available in French, English, Spanish and Italian. MIT license, provided as is and without warranty. Inspired by MacSubsystemForAndroid, unaffiliated with its authors.
