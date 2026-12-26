#!/bin/zsh
# SPDX-License-Identifier: GPL-3.0-or-later
# Copyright (C) 2026 Island Capture contributors
set -euo pipefail
sdk=$1
bundle="build/lab.noindex/Island Capture.app"
scratch="$(mktemp -d)"
trap 'rm -rf "$scratch"' EXIT
contents="$scratch/Island Capture.app/Contents"
mkdir -p "$contents/MacOS" "$contents/Resources" build/lab.noindex
cp build/IslandCapture "$contents/MacOS/"
cp Resources/Info.plist "$contents/Info.plist"
for key in CFBundleDisplayName CFBundleName; do
    /usr/libexec/PlistBuddy -c "Set :$key Island Capture" "$contents/Info.plist"
done
/usr/libexec/PlistBuddy -c 'Set :CFBundleIdentifier local.islandcapture.dev' \
    -c 'Set :CFBundleExecutable IslandCapture' -c 'Delete :CFBundleURLTypes' \
    -c 'Delete :UTExportedTypeDeclarations' -c 'Delete :CFBundleIconName' \
    -c 'Set :NSDesktopFolderUsageDescription Island Capture sichert ausgewählte Bilder im Ordner Screenshots.' \
    -c 'Set :NSDocumentsFolderUsageDescription Island Capture öffnet und sichert Bilder nach deiner Auswahl.' \
    -c 'Set :NSDownloadsFolderUsageDescription Island Capture öffnet und sichert Bilder nach deiner Auswahl.' \
    "$contents/Info.plist"
swift -sdk "$sdk" Tools/IslandIcon.swift "$scratch/AppIcon.iconset"
iconutil -c icns "$scratch/AppIcon.iconset" -o "$contents/Resources/AppIcon.icns"
cp LICENSE "$contents/Resources/"
codesign --force --sign - "$scratch/Island Capture.app"
if [[ -d "$bundle" ]]; then mv "$bundle" "$scratch/previous.app"; fi
ditto --noextattr --noqtn "$scratch/Island Capture.app" "$bundle"
codesign --verify --deep --strict "$bundle"
echo "✓ $bundle"
