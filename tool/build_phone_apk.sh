#!/bin/bash
# Builds the fast release APK on this Mac and signs it with the Mac's own Android debug
# key, so every build installs over the last one and keeps its library.
# The key never leaves ~/.android. Usage: tool/build_phone_apk.sh [--install]
set -euo pipefail
cd "$(dirname "$0")/.."

export PATH="${FLUTTER_HOME:-$HOME/development/flutter}/bin:$PATH"
export ANDROID_HOME="${PMH_ANDROID_SDK:-/opt/homebrew/share/android-commandlinetools}"
key="$HOME/.android/debug.keystore"
[ -f "$key" ] || { echo "No key at $key" >&2; exit 1; }

free=$(df -m . | awk 'NR==2{print $4}')
[ "$free" -ge 1500 ] || { echo "Only $free MB free: the build needs 1500 MB" >&2; exit 1; }

# Generated code is made again only when something it is made from is newer.
stamp=.dart_tool/pmh_generated
if [ ! -f "$stamp" ] || [ -n "$(find pigeons lib pubspec.yaml -name '*.dart' ! -name '*.g.dart' ! -name '*.freezed.dart' -newer "$stamp" -print -quit)" ] || [ pubspec.yaml -nt "$stamp" ]; then
  flutter pub get
  dart run pigeon --input pigeons/device_diagnostics_api.dart
  dart run pigeon --input pigeons/system_api.dart
  dart run build_runner build --delete-conflicting-outputs
  touch "$stamp"
fi

# Higher than every build made on GitHub, and higher with every commit.
number=$((1000 + $(git rev-list --count HEAD)))
flutter build apk --release --target-platform android-arm64 --build-number="$number"

out=build/phone; mkdir -p "$out"
tools=$(ls -d "$ANDROID_HOME"/build-tools/* | sort -V | tail -1)
"$tools/zipalign" -f -P 16 4 build/app/outputs/flutter-apk/app-release.apk "$out/aligned.apk"
"$tools/apksigner" sign --ks "$key" --ks-pass pass:android --out "$out/personal-media-hub.apk" "$out/aligned.apk"
rm "$out/aligned.apk"
"$tools/apksigner" verify "$out/personal-media-hub.apk"
echo "Ready: $out/personal-media-hub.apk (build $number)"

if [ "${1:-}" = --install ]; then adb install -r "$out/personal-media-hub.apk"; fi
