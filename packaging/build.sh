#!/bin/sh
set -eu

PACKAGING_DIR=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
PROJECT_ROOT=$(dirname "$PACKAGING_DIR")
PLATFORM=${1:-}
VERSION=${2:-}
OUTPUT=${3:-$PROJECT_ROOT/dist}

if ! printf '%s\n' "$VERSION" | grep -Eq '^[0-9]+\.[0-9]+\.[0-9]+$'; then
  printf 'Usage: %s <windows|macos|linux> <major.minor.patch> [output directory]\n' "$0" >&2
  exit 2
fi

stage_payload() {
  destination=$1
  platform=$2
  mkdir -p "$destination/scripts/$platform" "$destination/firmware/dashboard"
  cp "$PROJECT_ROOT/firmware/ai-status-light.yaml" \
     "$PROJECT_ROOT/firmware/ai-status-light.config.json" "$destination/firmware/"
  cp "$PROJECT_ROOT/firmware/dashboard/ai-status-light-dashboard.css" \
     "$PROJECT_ROOT/firmware/dashboard/ai-status-light-dashboard.js" "$destination/firmware/dashboard/"
  cp "$PROJECT_ROOT/LICENSE" "$destination/"
  case "$platform" in
    windows)
      cp "$PROJECT_ROOT/scripts/windows/"*.ps1 "$PROJECT_ROOT/scripts/windows/ai-status-light.cmd" "$destination/scripts/windows/"
      ;;
    mac|linux)
      for script in ai-status-light install.sh set-light.sh; do
        install -m 755 "$PROJECT_ROOT/scripts/$platform/$script" "$destination/scripts/$platform/"
      done
      mkdir -p "$destination/scripts/unix"
      cp "$PROJECT_ROOT/scripts/unix/network.py" \
         "$PROJECT_ROOT/scripts/unix/check-dependencies.sh" "$destination/scripts/unix/"
      ;;
  esac
}

build_windows() {
  stage_payload "$WORK/payload" windows
  cp "$PACKAGING_DIR/windows/setup.nsi" "$WORK/"
  (cd "$WORK" && makensis -V2 setup.nsi)
  mv "$WORK/AI-Status-Light-Setup.exe" "$OUTPUT/AI-Status-Light-$VERSION-Windows.exe"
}

build_macos() {
  if [ "$(uname -s)" != Darwin ]; then
    printf 'Building the macOS disk image requires macOS with Xcode command-line tools.\n' >&2
    exit 1
  fi

  sign_identity=${MACOS_SIGN_IDENTITY:-}
  notary_profile=${MACOS_NOTARY_PROFILE:-}
  if [ -n "$sign_identity" ] || [ -n "$notary_profile" ]; then
    case "$sign_identity" in
      "Developer ID Application: "*) ;;
      *) printf 'Set MACOS_SIGN_IDENTITY to a Developer ID Application identity.\n' >&2; exit 2 ;;
    esac
    if [ -z "$notary_profile" ]; then
      printf 'Set MACOS_NOTARY_PROFILE to a notarytool Keychain profile.\n' >&2
      exit 2
    fi
  fi

  app="$WORK/disk/AI Status Light Setup.app"
  mkdir -p "$app/Contents/MacOS"
  ln -s /Applications "$WORK/disk/Applications"
  stage_payload "$app/Contents/Resources" mac
  install -m 755 "$PACKAGING_DIR/macos/setup.command" "$app/Contents/Resources/Setup AI Status Light.command"
  for architecture in arm64 x86_64; do
    xcrun swiftc -target "$architecture-apple-macos11.0" \
      "$PACKAGING_DIR/macos/Launcher.swift" -o "$WORK/launcher-$architecture"
  done
  xcrun lipo -create "$WORK/launcher-arm64" "$WORK/launcher-x86_64" \
    -output "$app/Contents/MacOS/Launcher"
  chmod 755 "$app/Contents/MacOS/Launcher"
  cat > "$app/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleDisplayName</key><string>AI Status Light Setup</string>
  <key>CFBundleExecutable</key><string>Launcher</string>
  <key>CFBundleIdentifier</key><string>com.blattmann.ai-status-light.setup</string>
  <key>CFBundleInfoDictionaryVersion</key><string>6.0</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>$VERSION</string>
  <key>CFBundleVersion</key><string>$VERSION</string>
  <key>LSMinimumSystemVersion</key><string>11.0</string>
  <key>LSUIElement</key><true/>
</dict>
</plist>
PLIST
  plutil -lint "$app/Contents/Info.plist"
  if [ -n "$sign_identity" ]; then
    codesign --force --options runtime --timestamp --sign "$sign_identity" "$app"
  else
    codesign --force --sign - "$app"
  fi
  codesign --verify --strict "$app"

  if [ -n "$sign_identity" ]; then
    name="AI-Status-Light-$VERSION-macOS.dmg"
  else
    name="AI-Status-Light-$VERSION-macOS-preview.dmg"
  fi
  hdiutil create -fs HFS+ -format UDZO -volname "AI Status Light Setup" \
    -srcfolder "$WORK/disk" "$WORK/$name"
  image="$WORK/$name"
  if [ -n "$sign_identity" ]; then
    codesign --timestamp --sign "$sign_identity" "$image"
    codesign --verify "$image"
    xcrun notarytool submit "$image" --keychain-profile "$notary_profile" --wait \
      --output-format json > "$WORK/notarization.json"
    if [ "$(plutil -extract status raw -o - "$WORK/notarization.json")" != Accepted ]; then
      cat "$WORK/notarization.json" >&2
      exit 1
    fi
    xcrun stapler staple "$image"
    xcrun stapler validate "$image"
  fi
  hdiutil verify "$image"
  mount_dir="$WORK/mounted"
  mkdir "$mount_dir"
  (
    hdiutil attach -readonly -nobrowse -mountpoint "$mount_dir" "$image" >/dev/null
    trap 'hdiutil detach "$mount_dir" >/dev/null' EXIT
    test -d "$mount_dir/AI Status Light Setup.app"
    test "$(readlink "$mount_dir/Applications")" = /Applications
  )
  printf 'Verified that the disk image contains the setup app and Applications shortcut.\n'
  mv "$image" "$OUTPUT/$name"
}

build_linux() {
  package="$WORK/deb"
  share="$package/usr/share/ai-status-light"
  stage_payload "$share" linux
  mkdir -p "$package/DEBIAN" "$package/usr/bin" "$package/usr/share/applications" "$package/usr/share/doc/ai-status-light"
  mv "$share/LICENSE" "$package/usr/share/doc/ai-status-light/copyright"
  install -m 755 "$PACKAGING_DIR/linux/ai-status-light-setup" "$share/"
  install -m 644 "$PACKAGING_DIR/linux/ai-status-light-setup.desktop" "$package/usr/share/applications/"
  ln -s ../share/ai-status-light/ai-status-light-setup "$package/usr/bin/ai-status-light-setup"
  cat > "$package/DEBIAN/control" <<CONTROL
Package: ai-status-light
Version: $VERSION
Section: utils
Priority: optional
Architecture: all
Maintainer: AI Status Light contributors
Depends: python3, curl
Homepage: https://github.com/blattmann/ai-status-light
Description: Per-account setup for the AI Status Light Copilot integration
 Installs the AI Status Light setup launcher. Open it from the applications
 menu to configure your account, ESPHome profile, and VS Code hooks.
CONTROL

  name="ai-status-light_${VERSION}_all.deb"
  dpkg-deb --root-owner-group --build "$package" "$WORK/$name"
  mv "$WORK/$name" "$OUTPUT/$name"
}

mkdir -p "$OUTPUT"
OUTPUT=$(CDPATH= cd -- "$OUTPUT" && pwd)
WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT
case "$PLATFORM" in
  windows) build_windows ;;
  macos) build_macos ;;
  linux) build_linux ;;
  *) printf 'Unknown platform: %s\n' "$PLATFORM" >&2; exit 2 ;;
esac
