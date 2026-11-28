#!/usr/bin/env bash
set -euo pipefail

GODOT_VERSION="${GODOT_VERSION:-4.7.2}"
GODOT_DOWNLOAD="https://github.com/godotengine/godot-builds/releases/download/${GODOT_VERSION}-stable"
WORK_DIR="${RUNNER_TEMP:-/tmp}/neon-hunters-godot-${GODOT_VERSION}"
TEMPLATE_DIR="$HOME/.local/share/godot/export_templates/${GODOT_VERSION}.stable"
PROJECT_ROOT="${GITHUB_WORKSPACE:-$(pwd)}"

mkdir -p "$WORK_DIR" "$TEMPLATE_DIR" "$HOME/.config/godot"
curl --fail --location --retry 3 --silent --show-error \
  "$GODOT_DOWNLOAD/Godot_v${GODOT_VERSION}-stable_linux.x86_64.zip" \
  --output "$WORK_DIR/godot.zip"
curl --fail --location --retry 3 --silent --show-error \
  "$GODOT_DOWNLOAD/Godot_v${GODOT_VERSION}-stable_export_templates.tpz" \
  --output "$WORK_DIR/export_templates.tpz"

mkdir -p "$WORK_DIR/godot" "$WORK_DIR/templates"
unzip -q -o "$WORK_DIR/godot.zip" -d "$WORK_DIR/godot"
unzip -q -o "$WORK_DIR/export_templates.tpz" -d "$WORK_DIR/templates"
sudo install -m 0755 "$WORK_DIR/godot/Godot_v${GODOT_VERSION}-stable_linux.x86_64" /usr/local/bin/godot
cp -a "$WORK_DIR/templates/templates/." "$TEMPLATE_DIR/"
if [[ ! -f "$TEMPLATE_DIR/android_source.zip" ]]; then
  echo "Godot Android Gradle template is missing from the installed export templates." >&2
  exit 1
fi
mkdir -p "$PROJECT_ROOT/android/build"
unzip -q -o "$TEMPLATE_DIR/android_source.zip" -d "$PROJECT_ROOT/android/build"

cat > "$HOME/.config/godot/editor_settings-${GODOT_VERSION%.*}.tres" <<EOF
[gd_resource type="EditorSettings" format=3]

[resource]
export/android/java_sdk_path = "$JAVA_HOME"
export/android/android_sdk_path = "$ANDROID_HOME"
export/android/force_system_user = false
EOF

godot --version

