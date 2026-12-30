# RetroShare Mobile

RetroShare Mobile runs a RetroShare node on a phone: chats, chat rooms, forums,
channels and files, between friends, with no central server. The phone connects
only to the nodes of the people you added as friends, and every connection is
encrypted. It runs on Android; the iOS app is in development.

This repository is a fork of [RetroShare/retroshare-mobile-v2](https://github.com/RetroShare/retroshare-mobile-v2),
the Flutter app of RetroShare. Its branch `bleeding-edge` is the mobile app of
RetroShare Bleeding Edge. Its core is the library of Bleeding Edge, the branch `bleeding-edge` of
[jolavillette/libretroshare](https://github.com/jolavillette/libretroshare), built for
the phone and run inside the app.

The app is in development: test builds only.

## Branches

| Branch | Content |
|---|---|
| `bleeding-edge` | the Bleeding Edge app: `master` with our branches merged, never rewritten |
| `fix/...`, `feature/...` | one branch per change, all merged in `bleeding-edge` |
| `master` | the official commit `bleeding-edge` is based on |

## Features

- **Bases**: a friend whose desktop RetroShare runs all the time keeps what can
  wait while the phone sleeps, and wakes it for new messages. Keep-alive per
  network, a Battery page.
- **Chat**: private chats, distant chats with read receipts, chat rooms with
  their history from friends, notifications, quotes, a draft per chat, files
  and pictures.
- **People**: signed and pseudonymous identities, contacts, avatars, circles.
- **Network**: your friends' nodes and their details, RetroShare IDs (long,
  short, QR code), friend requests.
- **Forums and channels**: reading, subscriptions, notification of new posts,
  automatic download of a channel's files. Off until you turn them on.
- **Files and links**: download folder, file and collection links, links to
  identities, forums, channels, posts and circles.
- **Privacy**: nothing goes to cloud backups; optional "Stay logged in", with
  the password in the Android keystore or the iOS keychain; switches for
  Discovery and the DHT; the phone relays no tunnels.
- **Updates**: the published Android app installs its new versions from a RetroShare
  channel (Preferences > Updates); an app you build yourself does not.
- A manual inside the app: the **?** button.

## Build

Both apps need git, Flutter 3.41.9 (see `.tool-versions`) and the branch
`bleeding-edge`. Flutter on Linux, as flutter.dev installs it (on macOS,
follow [flutter.dev](https://docs.flutter.dev/install/manual)):

    sudo apt install -y git curl unzip xz-utils zip libglu1-mesa
    cd ~ && curl -LO https://storage.googleapis.com/flutter_infra_release/releases/stable/linux/flutter_linux_3.41.9-stable.tar.xz
    tar -xf flutter_linux_3.41.9-stable.tar.xz && rm flutter_linux_3.41.9-stable.tar.xz
    echo 'export PATH="$HOME/flutter/bin:$PATH"' >> ~/.bashrc
    export PATH="$HOME/flutter/bin:$PATH"

Then the sources:

    git clone -b bleeding-edge https://github.com/jolavillette/retroshare-mobile.git ~/retroshare-mobile

`flutter pub upgrade retroshare_api_wrapper`, below, fetches the Dart API wrapper
the app talks to its core with, the branch `bleeding-edge` of
[jolavillette/Retroshare-Wrapper](https://github.com/jolavillette/Retroshare-Wrapper).

### Android

The app runs on 64-bit ARM phones (arm64-v8a) only, Android 9 or later. It is
built on Linux x86-64 (these commands are for Ubuntu 24.04 or newer); on
Windows, use WSL 2. You need JDK 17, about 20 GB of free disk space and about 10 GB of free
memory for the app (step 2).

**1. The library**, as an Android archive (AAR):

    sudo apt install -y build-essential git wget unzip tar python3 openjdk-17-jdk \
      qemu-user cmake autoconf automake libtool pkg-config doxygen
    git clone -b bleeding-edge https://github.com/jolavillette/libretroshare.git ~/libretroshare
    mkdir -p ~/rs-android-work && cd ~/rs-android-work
    export ANDROID_SDK_PATH="$HOME/Android/sdk"
    ~/libretroshare/misc/Android/prepare-toolchain-clang.sh install_android_sdk
    cd ~/libretroshare
    echo "sdk.dir=$HOME/Android/sdk" > local.properties
    JAVA_HOME=/usr/lib/jvm/java-17-openjdk-amd64 ./gradlew assembleDebug \
      -PANDROID_MIN_API_LEVEL=24 -PNATIVE_TOOLCHAINS_DIR="$HOME/rs-android-toolchains/"

The SDK installer **deletes** the folder `ANDROID_SDK_PATH` names before
installing: never point it at an SDK you want to keep. The first build compiles
every native dependency and takes a long time; it runs one job per core, so set
`HOST_NUM_CPU` to a lower number if memory runs short (about 2 GB per job;
4 jobs peaked at 3.6 GB).
The result is `build/outputs/aar/libretroshare-MinApiLevel24-debug.aar`.

**2. The app**, with that library in place of the one `build.gradle` names:

    yes | ~/Android/sdk/cmdline-tools/latest/bin/sdkmanager --sdk_root="$HOME/Android/sdk" \
      "platforms;android-36" "build-tools;36.0.0" "ndk;28.2.13676358" "cmake;3.22.1"
    cd ~/retroshare-mobile
    mkdir -p android/app/libs
    cp ~/libretroshare/build/outputs/aar/libretroshare-MinApiLevel24-debug.aar android/app/libs/
    sed -i "s|^\( *\)implementation \"org\.retroshare\.service:libretroshare.*\"|\1implementation files('libs/libretroshare-MinApiLevel24-debug.aar')|" \
      android/app/build.gradle
    export ANDROID_HOME="$HOME/Android/sdk"
    flutter pub upgrade retroshare_api_wrapper
    flutter build apk --debug --target-platform android-arm64

Without `ANDROID_HOME` Flutter does not find the SDK (`No Android SDK found`).
On its first run Gradle also downloads the NDK and the build tools the app asks
for (NDK 27.0.12077973, Build-Tools 35). Gradle takes up to 6 GB of memory (4 GB
of heap and 2 GB of metaspace, `android/gradle.properties`) and the Kotlin and
Dart compilers run beside it: with less than about 10 GB free, this step fails
after a long time with `Gradle build daemon disappeared unexpectedly`.

The APK is `build/app/outputs/flutter-apk/app-debug.apk`. It installs as
**RetroShare Debug** (`org.rhizolink.app.debug`), beside the release app, with a
profile of its own. A `--release` build is `org.rhizolink.app`, signed with the
key that `android/key.properties` names, or else with the debug key.

### iOS

The iOS app is in development: it runs in the iOS simulator, and there is no
build for an iPhone yet. It needs a Mac with Apple silicon, Xcode with its iOS
simulator, and Homebrew.

**1. The library**, as a static library for the simulator:

    brew install cmake ninja doxygen pkg-config python3 cocoapods
    git clone -b bleeding-edge https://github.com/jolavillette/libretroshare.git ~/libretroshare
    ~/libretroshare/misc/iOS/build-ios-core.sh

It builds what iOS does not ship (OpenSSL, SQLCipher, Botan, json-c) in
`~/rs-ios-build`, then the library, and writes `~/rs-ios-core`:
`include/rsios.h` and `simulator/libretroshare-core.a`. The first run takes
about 5 minutes; afterwards `build-ios-core.sh lib` then
`build-ios-core.sh package` rebuild the library alone. `JOBS=<n>` sets the
number of compile jobs.

**2. The app**, with that library:

    cp -R ~/rs-ios-core ~/retroshare-mobile/ios/RetroShareCore
    cd ~/retroshare-mobile
    flutter pub upgrade retroshare_api_wrapper
    flutter build ios --simulator --debug

The app is `build/ios/iphonesimulator/Runner.app`. To run it, boot a simulator
and install it there:

    open -a Simulator
    xcrun simctl install booted build/ios/iphonesimulator/Runner.app

## Credits

The app was written by [Avinash Kumar](https://github.com/Kumaravinash9),
[defnax](https://github.com/defnax), [Cyril Soler](https://github.com/csoler) and the
RetroShare contributors.

## License

RetroShare Mobile is free software: you can redistribute it and/or modify it under the terms of the GNU Affero General Public License as published by the Free Software Foundation, either version 3 of the License, or (at your option) any later version.

It is distributed WITHOUT ANY WARRANTY. See the [LICENSE](LICENSE) file for the full text.

Bundled third-party fonts, icons and libraries remain under their own licenses.

SPDX-License-Identifier: `AGPL-3.0-or-later`
