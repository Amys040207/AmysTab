#!/usr/bin/env bash
# Signs a universal Release build of AmysTab, packs the .dmg and writes the appcast its updater reads.
# usage: scripts/release_mac.sh <AmysTab.app> <output folder> [notes.html]
# The certificate and the update key live in this Mac's keychains. Keep them: with others, macOS would ask
# everyone for the permissions again, and installed apps would refuse the update.
set -euo pipefail
cd "$(dirname "$0")/.."
source_app=$1 out=$2 notes=${3:-}
keychain="$HOME/Library/Keychains/AmysTab-signing.keychain-db"
security unlock-keychain -p "$(security find-generic-password -a AmysTab -s 'AmysTab signing keychain' -w)" "$keychain"
work=$(mktemp -d); trap 'rm -rf "$work"' EXIT
app="$work/AmysTab.app"; ditto "$source_app" "$app"
sign() { codesign --force --sign AmysTab --keychain "$keychain" --options runtime --timestamp=none "$@"; }
sparkle="$app/Contents/Frameworks/Sparkle.framework"
sign "$sparkle/Versions/A/Autoupdate"
sign "$sparkle/Versions/A/Updater.app"
sign "$sparkle"
sign --entitlements alt_tab_macos.entitlements "$app"
codesign --verify --deep --strict "$app"
version=$(plutil -extract CFBundleVersion raw "$app/Contents/Info.plist")
minimum=$(plutil -extract LSMinimumSystemVersion raw "$app/Contents/Info.plist")
mkdir -p "$out"; dmg="$out/AmysTab-Mac.dmg"; rm -f "$dmg"
"${DMGBUILD:-dmgbuild}" -s scripts/dmg/settings.py -D app="$app" AmysTab "$dmg" >/dev/null
signature=$(security find-generic-password -a AmysTab -s 'AmysTab update key' -w | vendor/Sparkle/bin/sign_update --ed-key-file - "$dmg")
cat > "$out/appcast.xml" <<XML
<?xml version="1.0" encoding="utf-8"?>
<rss version="2.0" xmlns:sparkle="http://www.andymatuschak.org/xml-namespaces/sparkle">
  <channel>
    <title>AmysTab</title>
    <item>
      <title>AmysTab $version</title>
      <pubDate>$(LC_ALL=C date +'%a, %d %b %Y %H:%M:%S %z')</pubDate>
      <sparkle:version>$version</sparkle:version>
      <sparkle:shortVersionString>$version</sparkle:shortVersionString>
      <sparkle:minimumSystemVersion>$minimum</sparkle:minimumSystemVersion>
      <description><![CDATA[$([ -n "$notes" ] && cat "$notes")]]></description>
      <enclosure url="${DOWNLOAD:-https://github.com/Amys040207/AmysTab/releases/download/amystab-$version}/AmysTab-Mac.dmg" $signature type="application/octet-stream"/>
    </item>
  </channel>
</rss>
XML
echo "$version $dmg"
