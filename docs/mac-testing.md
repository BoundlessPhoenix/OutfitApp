# Testing OutfitApp on your iPhone

This guide covers building OutfitApp on your Mac and running it on your iPhone. Do the one-time setup once, then follow "Each test session" whenever there is something new to try.

You only need a free Apple ID. The paid Apple Developer Program is not required to run the app on your own phone.

## 1. What you need

- **A Mac** on a macOS version that can run the current Xcode. To see your macOS version and chip, open the Apple menu and choose **About This Mac**. The Xcode page in the Mac App Store lists the minimum macOS it needs.
- **Xcode 16 or later** from the Mac App Store. Flutter 3.50 requires at least Xcode 15; 16 or later is recommended.
- **An iPhone** and a cable to connect it to the Mac.
- **A free Apple ID.**

## 2. One-time Mac setup

### 2.1 Install Xcode

1. Install Xcode from the Mac App Store.
2. Open Xcode once. When it offers to install the iOS platform, accept.
3. In Terminal, point the command-line tools at Xcode and finish its first-launch setup:

   ```bash
   sudo xcode-select --switch /Applications/Xcode.app/Contents/Developer
   sudo xcodebuild -runFirstLaunch
   ```

### 2.2 Install Flutter 3.50.1

Use exactly **Flutter 3.50.1** (stable), the same version the project is developed with.

Download the Flutter 3.50.1 stable zip for macOS from the Flutter SDK archive (https://docs.flutter.dev/install/archive). Choose the build for your chip (Apple silicon or Intel; see "About This Mac"). Unzip it to a folder such as `~/development/flutter`.

> **Stay on 3.50.1.** Don't run `flutter upgrade` or `flutter channel`, even if Flutter suggests it, unless a pull request asks you to. The project's version changes only through a pull request.

Add Flutter to your PATH. Open `~/.zprofile` in a text editor (create it if it doesn't exist) and add this line, adjusting the folder if you unzipped it elsewhere:

```bash
export PATH="$HOME/development/flutter/bin:$PATH"
```

Open a new Terminal window and check the version:

```bash
flutter --version
```

It should show **Flutter 3.50.1** and **Dart 3.14.0**. If Flutter asks you to install Rosetta, do so; otherwise you don't need it.

### 2.3 Check the setup

```bash
flutter doctor
```

- The **Xcode** line must show a check mark. If it doesn't, follow the fix `flutter doctor` prints.
- Warnings about **Android**, **Chrome**, or **CocoaPods** can be ignored. The project uses Swift Package Manager, so CocoaPods isn't needed.

Make sure Swift Package Manager hasn't been turned off:

```bash
flutter config --list
```

By default it shows `enable-swift-package-manager: (Not set)`, which is fine. Only if it shows `enable-swift-package-manager: false`, turn it on:

```bash
flutter config --enable-swift-package-manager
```

### 2.4 Get the code

Clone the repository into a folder that **isn't synced to iCloud**. If iCloud syncs your Desktop and Documents folders, don't use them: synced folders cause code-signing errors that mention "resource fork, Finder information, or similar detritus".

```bash
mkdir -p ~/dev
cd ~/dev
git clone https://github.com/BoundlessPhoenix/OutfitApp.git
cd OutfitApp
```

### 2.5 Sign in to Xcode with your Apple ID

1. Open Xcode, then **Xcode > Settings > Accounts**.
2. Click **+**, choose **Apple ID**, and sign in.
3. Select your account, select the team named **"(Personal Team)"**, and click **Manage Certificates**.
4. Click **+** and choose **Apple Development**. Close the window.

### 2.6 Prepare the iPhone

1. Connect the iPhone to the Mac with the cable and unlock it.
2. When the phone asks **"Trust This Computer?"**, tap **Trust** and enter your passcode.
3. In Xcode, open **Window > Devices and Simulators**. Select your iPhone and wait while Xcode prepares it. This can take a few minutes the first time.
4. On the iPhone, go to **Settings > Privacy & Security > Developer Mode** and turn it on. The phone restarts; after it does, confirm when asked. (The Developer Mode option appears only after the phone has been connected to Xcode.)

The one-time setup is done.

## 3. Each test session

### 3.1 Get the latest code

In Terminal, go to the project folder. To test a pull request, switch to its branch (the branch name is shown on the pull request page):

```bash
cd ~/dev/OutfitApp
git fetch origin
git switch <branch-name>
git pull
flutter pub get
```

To test the latest merged version instead:

```bash
git switch main
git pull
flutter pub get
```

`flutter pub get` should finish without errors.

### 3.2 Run the app on the iPhone

1. Connect and unlock the iPhone.
2. Find its device id:

   ```bash
   flutter devices
   ```

   Your iPhone is listed with its name and an id.
3. Build and run:

   ```bash
   flutter run -d <device-id>
   ```

   The first build takes several minutes; later builds are faster. If Flutter asks you to choose a signing identity, choose your **Apple Development** one. Flutter remembers the choice. Signing this way doesn't change any project files.
4. **First launch only:** the phone may show **"Untrusted Developer"**. On the iPhone, go to **Settings > General > VPN & Device Management**, tap your Apple ID under "Developer App", and tap **Trust**. Then press `q` in Terminal if `flutter run` is still running, and run `flutter run -d <device-id>` again.
5. **"Find and connect to devices on your local network"** prompt: allow it. This prompt appears **only in debug builds**: it is the Flutter debugger on your Mac connecting to the app. Release builds never ask, and the app itself uses no network.
6. Try out the things listed in the pull request's checklist.
7. Press `q` in Terminal to stop the app.

### 3.3 Run the on-device tests

With the iPhone still connected and unlocked:

```bash
flutter test integration_test -d <device-id>
```

It should end with **"All tests passed!"**.

### 3.4 Check for leftover changes

```bash
git status
```

It should say **"nothing to commit, working tree clean"**. If any files are listed, copy the output into a comment on the pull request. **Don't commit or push anything**; the changes will be handled in the pull request.

### 3.5 Report back

Comment on the pull request with:

- pass or fail for each checklist item,
- the output of any command that failed (copy the text from Terminal),
- screenshots if something looks wrong on the phone.

## 4. An install you can open later

A debug build launched with `flutter run` only works while it is attached to the Mac. To install a copy you can open from the home screen any time, build in release mode:

```bash
flutter run --release -d <device-id>
```

With a free Personal Team, apps installed this way **expire after 7 days**. After that the app won't open; run the command again to refresh it.

## 5. Troubleshooting

### "No profiles for ..." or "Failed to register bundle identifier"

Xcode needs to create a provisioning profile once with your Personal Team:

1. Run `flutter pub get` in the project folder (needed before opening the project in Xcode). If Xcode later complains about missing packages, also run `flutter build ios --config-only`.
2. Open the workspace (not the `.xcodeproj`):

   ```bash
   open ios/Runner.xcworkspace
   ```

3. Select **Runner** in the left sidebar, then the **Runner** target, then the **Signing & Capabilities** tab.
4. Under **Team**, choose your **(Personal Team)**.
5. Build once with **Cmd+B**.
6. Undo the project change Xcode just made, so your team id never ends up in the public repository:

   ```bash
   git checkout -- ios/Runner.xcodeproj/project.pbxproj
   ```

7. Go back to `flutter run -d <device-id>`.

**Never commit a change to `DEVELOPMENT_TEAM`** (your team id) in the iOS project. `git status` after a session should always be clean.

### Free Apple ID limits

A free Personal Team can have **3 apps** sideloaded on a device at a time and register **10 app IDs per 7 days**. If you hit either limit, delete an older sideloaded app from the phone or wait for the 7-day window to pass.

### The iPhone isn't listed, or the install fails

- Unlock the phone and keep it unlocked during the build and install.
- Check that **Settings > Privacy & Security > Developer Mode** is on.
- Unplug and reconnect the cable, and tap **Trust** if the phone asks again.

### "iOS x.y is not installed"

Xcode is missing support for your phone's iOS version. Open **Xcode > Settings > Components** and install the iOS platform it lists, then try again.

### Flutter version mismatch

If `flutter pub get` fails because of the `flutter >=3.50.1` requirement, or if `pubspec.lock` shows up as changed in `git status`, your Mac's Flutter version doesn't match the project's. Check with `flutter --version` and install Flutter 3.50.1 (see 2.2).

### Code-signing error mentioning "detritus"

The project is in a folder synced to iCloud. Clone it again somewhere outside iCloud, such as `~/dev/OutfitApp` (see 2.4).

## 6. Windows preview vs. iPhone

The app is developed on Windows, and the Windows preview doesn't look exactly like the iPhone: fonts differ (Windows doesn't have Apple's San Francisco font) and some details such as scrolling feel different. **The iPhone is the reference.** If something looks wrong on the phone, report it even if it looked fine in a Windows screenshot.
