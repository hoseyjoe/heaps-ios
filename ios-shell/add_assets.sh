#!/bin/sh
# add_assets.sh <icon.png or ""> <launch colour or ""> <work dir> <app bundle> <SDK name or path> <minimum iOS>
# Compiles the app's icon (a 1024 px PNG) and its launch screen's colour (RRGGBB) into the bundle. An
# asset catalog with the two is built in <work dir> and compiled by actool into Assets.car, which a
# bundle has one of: so both go through here, at once. For the icon actool makes every size the home
# screen, Settings and Spotlight ask for (and loose PNGs for the oldest callers) and says which
# Info.plist keys name them; those are merged into the bundle's Info.plist. The colour's key is in
# Info.plist already (info_plist.cmake). CMakeLists.txt runs this after each link.
set -eu
icon=$1 color=$2 work=$3 app=$4 min=$6
# CMake hands over the SDK as it resolved it: a name or the SDK's path.
case $5 in *[Ss]imulator*) platform=iphonesimulator ;; *) platform=iphoneos ;; esac
buddy=${PLIST_BUDDY:-/usr/libexec/PlistBuddy}   # the tests' stand-in

catalog=$work/Assets.xcassets
rm -rf "$catalog"
mkdir -p "$catalog"
cat > "$catalog/Contents.json" <<'JSON'
{ "info" : { "author" : "xcode", "version" : 1 } }
JSON

if [ -n "$icon" ]; then
    set_dir=$catalog/AppIcon.appiconset
    mkdir "$set_dir"
    cp "$icon" "$set_dir/AppIcon.png"
    cat > "$set_dir/Contents.json" <<'JSON'
{
  "images" : [ { "filename" : "AppIcon.png", "idiom" : "universal", "platform" : "ios", "size" : "1024x1024" } ],
  "info" : { "author" : "xcode", "version" : 1 }
}
JSON
fi

if [ -n "$color" ]; then
    set_dir=$catalog/LaunchBackground.colorset
    mkdir "$set_dir"
    blue=${color#????} green=${color#??} red=${color%????}
    green=${green%??}
    # One colour and no dark variant: Dark Mode gets the same.
    cat > "$set_dir/Contents.json" <<JSON
{
  "colors" : [ { "idiom" : "universal", "color" : { "color-space" : "srgb",
    "components" : { "red" : "0x$red", "green" : "0x$green", "blue" : "0x$blue", "alpha" : "1.000" } } } ],
  "info" : { "author" : "xcode", "version" : 1 }
}
JSON
fi

partial=$work/icon-partial.plist
xcrun actool "$catalog" --compile "$app" --platform "$platform" \
    --minimum-deployment-target "$min" --target-device iphone --target-device ipad \
    ${icon:+--app-icon AppIcon} --output-partial-info-plist "$partial" \
    --output-format human-readable-text --errors --warnings > "$work/actool.log" 2>&1 \
    || { cat "$work/actool.log" >&2; exit 1; }
[ -n "$icon" ] || exit 0

plist=$app/Info.plist
# A second build finds the keys already there: Merge skips what exists, so drop them first.
"$buddy" -c "Delete :CFBundleIcons" "$plist" >/dev/null 2>&1 || true
"$buddy" -c "Delete :CFBundleIcons~ipad" "$plist" >/dev/null 2>&1 || true
"$buddy" -c "Merge $partial" "$plist" >/dev/null
