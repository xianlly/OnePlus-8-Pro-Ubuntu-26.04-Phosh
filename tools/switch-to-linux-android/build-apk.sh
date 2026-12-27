#!/bin/sh
# Build the one-way ColorOS -> Ubuntu Phosh app without Gradle/AndroidX.
set -eu
HERE=$(CDPATH= cd -- "$(dirname "$0")" && pwd)
REPO=$(CDPATH= cd -- "$HERE/../.." && pwd)
SDK=${ANDROID_SDK_ROOT:-/usr/lib/android-sdk}
BT=${BUILD_TOOLS:-$SDK/build-tools/35.0.0}
PLATFORM=${ANDROID_JAR:-$SDK/platforms/android-35/android.jar}
SRC="$HERE/app/src/main"
BUILD=/tmp/switch-to-linux-apk-build
OUT=${SWITCH_TO_LINUX_OUT:-$REPO/out/switch-to-linux-android}
KEYSTORE=${SWITCH_ANDROID_KEYSTORE:-$HERE/debug.keystore}

for x in java javac keytool zip; do command -v "$x" >/dev/null 2>&1 || { echo "missing $x" >&2; exit 1; }; done
for f in "$PLATFORM" "$BT/aapt2" "$BT/d8" "$BT/zipalign" "$BT/apksigner"; do
    [ -e "$f" ] || { echo "missing Android SDK component: $f" >&2; exit 1; }
done

rm -rf "$BUILD"
mkdir -p "$BUILD/res" "$BUILD/classes" "$BUILD/dex" "$OUT"
"$BT/aapt2" compile --dir "$SRC/res" -o "$BUILD/res.zip"
"$BT/aapt2" link \
    -I "$PLATFORM" --manifest "$SRC/AndroidManifest.xml" -A "$SRC/assets" \
    "$BUILD/res.zip" --java "$BUILD/gen" \
    --min-sdk-version 26 --target-sdk-version 35 \
    --version-code 4 --version-name 2.2 -o "$BUILD/base.apk"
find "$SRC/java" "$BUILD/gen" -name '*.java' > "$BUILD/sources.list"
javac -encoding UTF-8 -source 8 -target 8 -Xlint:-options \
    -classpath "$PLATFORM" -d "$BUILD/classes" @"$BUILD/sources.list"
"$BT/d8" --lib "$PLATFORM" --min-api 26 --output "$BUILD/dex" \
    $(find "$BUILD/classes" -name '*.class')
cp "$BUILD/base.apk" "$BUILD/unaligned.apk"
( cd "$BUILD/dex" && zip -q -u "$BUILD/unaligned.apk" classes.dex )
"$BT/zipalign" -f 4 "$BUILD/unaligned.apk" "$BUILD/aligned.apk"
if [ ! -f "$KEYSTORE" ]; then
    keytool -genkeypair -keystore "$KEYSTORE" -storepass android \
        -alias androiddebugkey -keypass android -keyalg RSA -keysize 2048 \
        -validity 10000 -dname 'CN=DualBoot Switch Debug,O=OnePlus8Pro' >/dev/null 2>&1
fi
APK="$OUT/SwitchToPhosh-2.2-debug.apk"
"$BT/apksigner" sign --ks "$KEYSTORE" --ks-key-alias androiddebugkey \
    --ks-pass pass:android --key-pass pass:android --out "$APK" "$BUILD/aligned.apk"
"$BT/apksigner" verify --verbose --print-certs "$APK" > "$OUT/apksigner-verify.txt"
"$BT/aapt2" dump badging "$APK" > "$OUT/aapt2-badging.txt"
rm -rf "$BUILD"
echo "built $APK"
ls -lh "$APK"
head -3 "$OUT/apksigner-verify.txt"
grep -E '^package:|^application-label:' "$OUT/aapt2-badging.txt" | head -3
