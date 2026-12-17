#!/bin/zsh
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
APP_NAME="LAN Transfer"
EXECUTABLE="LANTransfer"
BUILD_DIR="$ROOT/build"
APP_DIR="$BUILD_DIR/$APP_NAME.app"
CONTENTS="$APP_DIR/Contents"

APP_VERSION="${APP_VERSION:-1.1.0}"
BUILD_NUMBER="${BUILD_NUMBER:-2}"
BUILD_ARCH="${BUILD_ARCH:-universal}"
CODESIGN_IDENTITY="${CODESIGN_IDENTITY:--}"
ENABLE_SANDBOX="${ENABLE_SANDBOX:-0}"

for arg in "$@"; do
  case "$arg" in
    --universal)
      BUILD_ARCH="universal"
      ;;
    --host-only)
      BUILD_ARCH="host"
      ;;
    --sandbox)
      ENABLE_SANDBOX="1"
      ;;
    *)
      echo "Unknown argument: $arg (supported: --universal, --host-only, --sandbox)" >&2
      exit 1
      ;;
  esac
done

cd "$ROOT"

if [ -d "$BUILD_DIR" ]; then
  rm -rf "$BUILD_DIR"
fi
mkdir -p "$CONTENTS/MacOS" "$CONTENTS/Resources"

if [ "$BUILD_ARCH" = "universal" ]; then
  echo "Building Universal Binary (arm64 + x86_64)..."
  ARM_SCRATCH="$ROOT/.build/universal-arm64"
  X86_SCRATCH="$ROOT/.build/universal-x86_64"
  swift build -c release --product "$EXECUTABLE" --triple arm64-apple-macosx --scratch-path "$ARM_SCRATCH"
  swift build -c release --product "$EXECUTABLE" --triple x86_64-apple-macosx --scratch-path "$X86_SCRATCH"
  ARM_BIN="$(swift build -c release --triple arm64-apple-macosx --scratch-path "$ARM_SCRATCH" --show-bin-path)/$EXECUTABLE"
  X86_BIN="$(swift build -c release --triple x86_64-apple-macosx --scratch-path "$X86_SCRATCH" --show-bin-path)/$EXECUTABLE"
  if [ ! -f "$ARM_BIN" ] || [ ! -f "$X86_BIN" ]; then
    echo "Expected slice binaries not found: arm64=$ARM_BIN x86_64=$X86_BIN" >&2
    exit 1
  fi
  lipo -create -output "$CONTENTS/MacOS/$EXECUTABLE" "$ARM_BIN" "$X86_BIN"
else
  echo "Building host architecture ($(uname -m))..."
  swift build -c release --product "$EXECUTABLE"
  BINARY_PATH="$(swift build -c release --show-bin-path)/$EXECUTABLE"
  if [ ! -f "$BINARY_PATH" ]; then
    echo "Expected built binary not found at: $BINARY_PATH" >&2
    exit 1
  fi
  cp "$BINARY_PATH" "$CONTENTS/MacOS/$EXECUTABLE"
fi

cat > "$CONTENTS/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleDevelopmentRegion</key><string>en</string>
  <key>CFBundleDisplayName</key><string>LAN Transfer</string>
  <key>CFBundleExecutable</key><string>LANTransfer</string>
  <key>CFBundleIdentifier</key><string>com.zxs.lantransfer</string>
  <key>CFBundleInfoDictionaryVersion</key><string>6.0</string>
  <key>CFBundleName</key><string>LAN Transfer</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>${APP_VERSION}</string>
  <key>CFBundleVersion</key><string>${BUILD_NUMBER}</string>
  <key>ITSAppUsesNonExemptEncryption</key><false/>
  <key>LSApplicationCategoryType</key><string>public.app-category.utilities</string>
  <key>LSMinimumSystemVersion</key><string>14.0</string>
  <key>LSUIElement</key><true/>
  <key>NSHighResolutionCapable</key><true/>
  <key>NSHumanReadableCopyright</key><string>Copyright © 2026 LAN Transfer. All rights reserved.</string>
  <key>NSLocalNetworkUsageDescription</key><string>LAN Transfer uses your local network to transfer files and text directly between this Mac and your phone. / 邻传通过局域网在 Mac 与手机之间直接互传文件和文本。</string>
</dict>
</plist>
PLIST

if [ -f "$ROOT/Resources/AppIcon.icns" ]; then
  cp "$ROOT/Resources/AppIcon.icns" "$CONTENTS/Resources/AppIcon.icns"
  /usr/libexec/PlistBuddy -c "Add :CFBundleIconFile string AppIcon" "$CONTENTS/Info.plist"
fi

if [ -f "$ROOT/Resources/PrivacyInfo.xcprivacy" ]; then
  cp "$ROOT/Resources/PrivacyInfo.xcprivacy" "$CONTENTS/Resources/PrivacyInfo.xcprivacy"
fi

plutil -lint "$CONTENTS/Info.plist" >/dev/null
if [ -f "$CONTENTS/Resources/PrivacyInfo.xcprivacy" ]; then
  plutil -lint "$CONTENTS/Resources/PrivacyInfo.xcprivacy" >/dev/null
fi

SIGN_ARGS=(--force --deep --sign "$CODESIGN_IDENTITY")
if [ "$ENABLE_SANDBOX" = "1" ] && [ -f "$ROOT/Resources/LANTransfer.entitlements" ]; then
  SIGN_ARGS+=(--entitlements "$ROOT/Resources/LANTransfer.entitlements")
fi
if [ "$CODESIGN_IDENTITY" != "-" ]; then
  SIGN_ARGS+=(--options runtime)
fi

codesign "${SIGN_ARGS[@]}" "$APP_DIR" >/dev/null
echo "Built: $APP_DIR ($(lipo -archs "$CONTENTS/MacOS/$EXECUTABLE"))"
