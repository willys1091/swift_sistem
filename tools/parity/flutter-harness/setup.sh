#!/bin/bash
set -e
HERE="$(cd "$(dirname "$0")" && pwd)"
SRC=${SRC:-$HOME/StudioProjects/aglift}
WORK=${WORK:-/private/tmp/aglift-flutter-ref}
DD=${DD:-/private/tmp/aglift-flutter-dd}
SIM=${FLUTTER_SIM:?isi FLUTTER_SIM dengan UDID simulator Flutter}
SRC="$SRC" python3 "$HERE/refresh_overlay.py"
mkdir -p "$WORK"
rsync -a --delete --exclude build --exclude .dart_tool "$SRC/" "$WORK/"
cp -R "$HERE/overlay/lib/." "$WORK/lib/"
MOCK_URL=${MOCK_URL:-http://127.0.0.1:8000/api}
STRINGS="$WORK/lib/core/constants/app_strings.dart"
sed -i '' -E "s#^(  static const String baseUrl = )'[^']*'#\1'$MOCK_URL'#" "$STRINGS"
grep -q "^  static const String baseUrl = '$MOCK_URL'" "$STRINGS" || { echo "baseUrl mock gagal dipasang"; exit 1; }
sed -i '' -E "s/^# platform :ios, '[0-9.]+'/platform :ios, '15.0'/" "$WORK/ios/Podfile"
cd "$WORK"
flutter build ios --simulator --debug --config-only
cd ios
xcodebuild -workspace Runner.xcworkspace -scheme Runner -sdk iphonesimulator -configuration Debug ARCHS=arm64 ONLY_ACTIVE_ARCH=YES IPHONEOS_DEPLOYMENT_TARGET=15.0 -derivedDataPath "$DD" build | grep -E "error:|BUILD (SUCCEEDED|FAILED)"
xcrun simctl install "$SIM" "$DD/Build/Products/Debug-iphonesimulator/Runner.app"
