#!/usr/bin/env bash
# Builds the browser version of Crown's Standard, separate from the desktop project.
#   bash tools/web/make_web.sh [map_size]
# 1. Copies the project to builds/web_project (the desktop project is never touched).
# 2. Leaves out what the web version doesn't use: benched units (Druid, wolves, Fighter),
#    portrait-only base-character files, tests, tools and docs.
# 3. Shrinks the baked gear's hidden maps (normal, roughness/metal, team mask) to map_size
#    (default 1024); colour maps stay at full 2048. This keeps the data under itch.io's
#    200 MB-per-file limit for browser games.
# 4. Exports to builds/web/ (index.html + .pck + .wasm), ready to zip for itch.io.
set -euo pipefail
cd "$(dirname "$0")/../.."
ROOT="$(pwd)"
SIZE="${1:-1024}"
GODOT="${GODOT:-/d/Godot_v4.7.2-stable_win64.exe/Godot_v4.7.2-stable_win64_console.exe}"
BLENDER="${BLENDER:-/d/SteamLibrary/steamapps/common/Blender/blender.exe}"
WEB="$ROOT/builds/web_project"
OUT="$ROOT/builds/web"

rm -rf "$WEB" "$OUT"
mkdir -p "$WEB" "$OUT"
tar --exclude=./.git --exclude=./builds -cf - . | tar -xf - -C "$WEB"
cd "$WEB"

# --- Leave out what the browser build doesn't need ---------------------------------------
rm -rf tests tools docs PLAYTEST.md assets/models/druid assets/models/wolf
rm -f assets/ui/commanders/fighter.png*
H=assets/models/heroes
rm -f $H/Hair_* $H/Eyebrows_* $H/Female_Peasant* $H/T_Ranger_3* $H/T_Peasant_2* $H/T_Peasant_3*  # hair and dark-skin textures stay: the base bodies refer to them

# --- Shrink the baked gear's hidden maps ---------------------------------------------------
if [ "$SIZE" != "2048" ]; then
  cat > "$WEB/shrink.py" <<EOF
import bpy, glob
import re
for f in glob.glob(r"$(cygpath -m "$WEB")/assets/models/*/*.png"):
    if not re.search(r"_(normal|orm|mask)\.png$", f):
        continue
    img = bpy.data.images.load(f)
    if img.size[0] > $SIZE:
        img.scale($SIZE, $SIZE)
        img.save()
    print("shrunk", f, img.size[:])
EOF
  "$BLENDER" --background --python "$(cygpath -m "$WEB/shrink.py")" | grep -c shrunk || true
  rm "$WEB/shrink.py"
fi

# --- Ground roughness/shading maps: lossy WebP (quality 0.9) instead of lossless -----------
for f in assets/textures/ground/*_arm.jpg.import; do
  sed -i 's/^compress\/mode=0$/compress\/mode=1/; s/^compress\/lossy_quality=.*$/compress\/lossy_quality=0.9/' "$f"
done

# --- WebGL allows 16 textures per shader: the ground's layers share one normal map ---------
G=assets/shaders/ground.gdshader
for n in rough forest rock char road; do
  sed -i "s/^uniform sampler2D nrm_$n : .*$/#define nrm_$n nrm_base/" "$G"
done

# --- The browser renderer, and the export preset -----------------------------------------
grep -q 'renderer/rendering_method=' project.godot || \
  sed -i 's/^\[rendering\]$/[rendering]\n\nrenderer\/rendering_method="gl_compatibility"\nrenderer\/rendering_method.mobile="gl_compatibility"/' project.godot
cat > export_presets.cfg <<'EOF'
[preset.0]

name="Web"
platform="Web"
runnable=true
dedicated_server=false
custom_features=""
export_filter="all_resources"
include_filter=""
exclude_filter="*.md"
export_path="../web/index.html"
encryption_include_filters=""
encryption_exclude_filters=""
encrypt_pck=false
encrypt_directory=false

[preset.0.options]

custom_template/debug=""
custom_template/release=""
variant/extensions_support=false
variant/thread_support=false
vram_texture_compression/for_desktop=true
vram_texture_compression/for_mobile=false
html/export_icon=true
html/custom_html_shell=""
html/head_include=""
html/canvas_resize_policy=2
html/focus_canvas_on_start=true
html/experimental_virtual_keyboard=false
progressive_web_app/enabled=false
EOF

"$GODOT" --headless --path . --import > "$WEB/import.log" 2>&1 || true
"$GODOT" --headless --path . --export-release "Web" "$OUT/index.html" > "$WEB/export.log" 2>&1
ls -la "$OUT"
du -sh "$OUT"
