#!/usr/bin/env bash
# Installs the locked Godot editor and OpenXR Vendors plugin. Safe to run again.
# Usage: tools/setup.sh [--blender] [--pictures] [--android-templates]
set -euo pipefail
cd "$(dirname "$0")/.."
source ci/versions.env
TMP=$(mktemp -d); trap 'rm -rf "$TMP"' EXIT
GH=https://github.com
GODOT_DIR="$HOME/.local/share/quest-tools/godot-$GODOT_VERSION"
get() { curl -fsSL --retry 4 -o "$2" "$1"; }

if [ ! -x "$GODOT_DIR/godot" ]; then
  get "$GH/godotengine/godot/releases/download/$GODOT_VERSION/Godot_v${GODOT_VERSION}_linux.x86_64.zip" "$TMP/godot.zip"
  echo "$GODOT_EDITOR_SHA512  $TMP/godot.zip" | sha512sum -c -
  mkdir -p "$GODOT_DIR"
  unzip -qo "$TMP/godot.zip" -d "$GODOT_DIR"
  mv "$GODOT_DIR/Godot_v${GODOT_VERSION}_linux.x86_64" "$GODOT_DIR/godot"
fi
mkdir -p "$HOME/.local/bin"
ln -sf "$GODOT_DIR/godot" "$HOME/.local/bin/godot"

MARK=addons/godotopenxrvendors/.locked_version
if [ "$(cat $MARK 2>/dev/null || true)" != "$VENDORS_VERSION" ]; then
  get "$GH/GodotVR/godot_openxr_vendors/releases/download/$VENDORS_VERSION/godotopenxrvendorsaddon.zip" "$TMP/vendors.zip"
  echo "$VENDORS_SHA256  $TMP/vendors.zip" | sha256sum -c -
  unzip -qo "$TMP/vendors.zip" -d "$TMP/vendors"
  rm -rf addons/godotopenxrvendors
  mkdir -p addons
  cp -r "$TMP/vendors/asset/addons/godotopenxrvendors" addons/
  echo "$VENDORS_VERSION" > $MARK
fi

# List the plugin before Godot first starts. If Godot finds it during the first
# import instead, Godot 4.8 crashes while closing.
mkdir -p .godot
[ -f .godot/extension_list.cfg ] || echo "res://addons/godotopenxrvendors/plugin.gdextension" > .godot/extension_list.cfg
mkdir -p progress && touch progress/.gdignore

for arg in "$@"; do case "$arg" in
  --blender)
    python3 -m pip install -q "bpy==$BPY_VERSION" ;;
  --pictures)
    # Software Vulkan. Without it Godot falls back to OpenGL and pictures get the wrong colours.
    dpkg -s mesa-vulkan-drivers >/dev/null 2>&1 || { apt-get update -q && apt-get install -yq mesa-vulkan-drivers xvfb; } ;;
  --android-templates)
    T="$HOME/.local/share/godot/export_templates/$GODOT_TEMPLATE_DIR"
    if [ ! -f "$T/android_source.zip" ]; then
      get "$GH/godotengine/godot/releases/download/$GODOT_VERSION/Godot_v${GODOT_VERSION}_export_templates.tpz" "$TMP/t.tpz"
      echo "$GODOT_TEMPLATES_SHA512  $TMP/t.tpz" | sha512sum -c -
      mkdir -p "$T"
      unzip -qjo "$TMP/t.tpz" 'templates/android*' templates/version.txt -d "$T"
    fi ;;
  *) echo "unknown option $arg"; exit 1 ;;
esac; done
echo "Ready: $("$GODOT_DIR/godot" --version), OpenXR Vendors $VENDORS_VERSION"
