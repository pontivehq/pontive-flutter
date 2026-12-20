#!/usr/bin/env bash
# Launches the built example on a running Android emulator or iOS simulator and
# waits for the line the example prints once the native SDK has read its store
# and sent the state back to Dart: `pontive: SignedOut()` on a new install.
# That is the plugin working end to end, without `flutter test`'s connection
# to the app, which hangs now and then on CI runners.
#
#   scripts/launch-check.sh android                 the APK in example/build, on the one emulator
#   scripts/launch-check.sh ios <simulator udid>    the simulator build in example/build
set -euo pipefail

want='pontive: SignedOut()'
deadline=$((SECONDS + 60))

case "$1" in
android)
  adb="${ANDROID_HOME:?}/platform-tools/adb"
  app=com.pontive.pontive_flutter_example
  "$adb" install -r example/build/app/outputs/flutter-apk/app-debug.apk > /dev/null
  "$adb" logcat -c
  "$adb" shell am start -W -n "$app/.MainActivity" > /dev/null
  until "$adb" logcat -d -s flutter | grep -qF "$want"; do
    if [ $SECONDS -ge $deadline ]; then
      echo "::error::No '$want' within a minute of launch"
      "$adb" logcat -d | grep -E 'flutter|AndroidRuntime|pontive' | tail -60
      exit 1
    fi
    sleep 2
  done
  "$adb" logcat -d -s flutter | grep -E 'pontive:|Exception' || true
  "$adb" uninstall "$app" > /dev/null
  ;;
ios)
  device="${2:?simulator udid}"
  app=com.pontive.pontiveFlutterExample
  xcrun simctl install "$device" example/build/ios/iphonesimulator/Runner.app
  xcrun simctl launch --terminate-running-process "$device" "$app" > /dev/null
  until xcrun simctl spawn "$device" log show --last 2m --style compact --predicate 'process == "Runner"' 2>/dev/null | grep -qF "$want"; do
    if [ $SECONDS -ge $deadline ]; then
      echo "::error::No '$want' within a minute of launch"
      xcrun simctl spawn "$device" log show --last 2m --style compact --predicate 'process == "Runner"' 2>/dev/null | tail -60
      exit 1
    fi
    sleep 3
  done
  xcrun simctl spawn "$device" log show --last 2m --style compact --predicate 'process == "Runner"' 2>/dev/null | grep -F 'pontive:' || true
  xcrun simctl uninstall "$device" "$app"
  ;;
*)
  echo "usage: $0 android | ios <simulator udid>" >&2
  exit 2
  ;;
esac
echo "The example launched and is signed out: the plugin reached the native SDK and back."
