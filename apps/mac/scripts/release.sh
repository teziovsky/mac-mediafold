#!/usr/bin/env bash
# Builds, signs, notarizes and zips a copy other people can open: dist/Mediafold-<version>.zip
# and dist/appcast.xml, the file installed copies read to find new versions.
# It uploads the app to Apple's notary service and nowhere else.
#
# The version is MARKETING_VERSION in the Xcode project; it is also the build number, which
# Sparkle compares. What changed goes to release-notes/<version>.md first: the app shows it
# before updating. Publish the zip on GitHub as release v<version> before the appcast, which
# points to it, then put appcast.xml at UPDATE_FEED_URL and dist/mediafold.rb in the Homebrew tap.
#
# Needs, once:
#   1. A "Developer ID Application" certificate (Xcode › Settings › Accounts › Manage Certificates).
#   2. A stored notary login:
#      xcrun notarytool store-credentials mediafold-notary --apple-id <id> --team-id <team>
#   3. The key updates are signed with, in the login keychain:
#      build/Release/SourcePackages/artifacts/sparkle/Sparkle/bin/generate_keys --account mediafold
#      Paste the public key it prints into UPDATE_PUBLIC_KEY below. Installed copies accept only
#      updates signed with it, so keep a backup (generate_keys --account mediafold -x <file>).
#
# SIGN_IDENTITY   default "Developer ID Application"
# NOTARY_PROFILE  default "mediafold-notary"
# DOWNLOADS       where the zip is published, default this repository's GitHub release
# DRY_RUN         1: ad-hoc signature and no notary. Other people's Macs refuse what it makes,
#                 so never publish it.
set -euo pipefail
cd "$(dirname "$0")/.."

SIGN_IDENTITY="${SIGN_IDENTITY:-Developer ID Application}"
NOTARY_PROFILE="${NOTARY_PROFILE:-mediafold-notary}"
DERIVED="build/Release"
APP="$DERIVED/Build/Products/Release/Mediafold.app"
SPARKLE_BIN="$DERIVED/SourcePackages/artifacts/sparkle/Sparkle/bin"
SPARKLE_ACCOUNT="mediafold"
UPDATE_FEED_URL="https://mediafold.jakubsoboczynski.pl/appcast.xml"
UPDATE_PUBLIC_KEY=""
VERSION="$(sed -n 's/.*MARKETING_VERSION = \(.*\);/\1/p' Mediafold.xcodeproj/project.pbxproj | sort -u)"
NOTES="release-notes/$VERSION.md"
DOWNLOADS="${DOWNLOADS:-https://github.com/teziovsky/mac-mediafold/releases/download/v$VERSION/}"

fail() {
    echo "$1" >&2
    exit 1
}

[[ "$VERSION" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] \
    || fail "Debug and Release must share one MARKETING_VERSION like 1.2.0, not \"$VERSION\"."
[[ -s "$NOTES" ]] || fail "Write what changed in $NOTES first."
[[ -n "$UPDATE_PUBLIC_KEY" ]] || fail "UPDATE_PUBLIC_KEY is empty. See the top of scripts/release.sh."

if [[ "${DRY_RUN:-}" == "1" ]]; then
    SIGN_IDENTITY="-"
else
    [[ "$SIGN_IDENTITY" == "Developer ID Application"* ]] \
        || fail "SIGN_IDENTITY must be a Developer ID Application certificate: Apple does not notarize other signatures."
    security find-identity -v -p codesigning | grep -qF "\"$SIGN_IDENTITY" \
        || fail "No \"$SIGN_IDENTITY\" certificate in the keychain. See the top of scripts/release.sh."
    xcrun notarytool history --keychain-profile "$NOTARY_PROFILE" >/dev/null 2>&1 \
        || fail "No working notary login \"$NOTARY_PROFILE\". See the top of scripts/release.sh."
fi

xcodebuild -resolvePackageDependencies -project Mediafold.xcodeproj -derivedDataPath "$DERIVED" >/dev/null
[[ "$("$SPARKLE_BIN/generate_keys" --account "$SPARKLE_ACCOUNT" -p)" == "$UPDATE_PUBLIC_KEY" ]] \
    || fail "The keychain does not hold the key updates are signed with. See the top of scripts/release.sh."

swift test
rm -rf "$DERIVED/Build"
# Signed below, from the inside out, so Sparkle's helpers carry the same identity as the app.
xcodebuild -project Mediafold.xcodeproj -scheme Mediafold -configuration Release \
    -derivedDataPath "$DERIVED" build CODE_SIGNING_ALLOWED=NO \
    UPDATE_FEED_URL="$UPDATE_FEED_URL" UPDATE_PUBLIC_KEY="$UPDATE_PUBLIC_KEY"

# Sparkle's XPC services are only for sandboxed apps, which Mediafold is not.
SPARKLE="$APP/Contents/Frameworks/Sparkle.framework"
rm -rf "$SPARKLE/XPCServices" "$SPARKLE/Versions/B/XPCServices"

# The licences of the code the app is built on travel with every copy of it.
LICENSES="$APP/Contents/Resources/Licenses"
mkdir -p "$LICENSES"
cp ../../LICENSE "$LICENSES/Mediafold-MIT.txt"
cp "$DERIVED/SourcePackages/artifacts/sparkle/Sparkle/LICENSE" "$LICENSES/Sparkle.txt"

# Notarization wants a secure timestamp and the hardened runtime.
SIGN=(codesign --force --sign "$SIGN_IDENTITY")
[[ "$SIGN_IDENTITY" == "-" ]] && SIGN+=(--timestamp=none) || SIGN+=(--timestamp --options runtime)
"${SIGN[@]}" "$SPARKLE/Versions/B/Autoupdate"
"${SIGN[@]}" "$SPARKLE/Versions/B/Updater.app"
"${SIGN[@]}" "$SPARKLE"
"${SIGN[@]}" --entitlements Mediafold/Mediafold.entitlements "$APP"
codesign --verify --deep --strict --verbose=2 "$APP"

ZIP="dist/Mediafold-$VERSION.zip"
mkdir -p dist
rm -f "$ZIP"

UPLOAD_DIR="$(mktemp -d)"
trap 'rm -rf "$UPLOAD_DIR"' EXIT
if [[ "${DRY_RUN:-}" != "1" ]]; then
    UPLOAD="$UPLOAD_DIR/Mediafold-$VERSION.zip"
    ditto -c -k --sequesterRsrc --keepParent "$APP" "$UPLOAD"
    # notarytool also succeeds when the answer is "Rejected" or "Invalid", so the answer is read, not the exit code.
    RESULT="$(xcrun notarytool submit "$UPLOAD" --keychain-profile "$NOTARY_PROFILE" --wait --output-format json)"
    STATUS="$(plutil -extract status raw - <<<"$RESULT")"
    SUBMISSION="$(plutil -extract id raw - <<<"$RESULT")"
    if [[ "$STATUS" != "Accepted" ]]; then
        xcrun notarytool log "$SUBMISSION" --keychain-profile "$NOTARY_PROFILE" >&2 || true
        fail "Apple did not notarize it: $STATUS."
    fi
    xcrun stapler staple "$APP"
fi
# With the ticket stapled to the app, so it also opens offline.
ditto -c -k --sequesterRsrc --keepParent "$APP" "$ZIP"

# What Gatekeeper will say on someone else's Mac.
[[ "${DRY_RUN:-}" == "1" ]] || spctl --assess --type execute --verbose "$APP"
shasum -a 256 "$ZIP"

# Only the newest version: every copy updates straight to it.
FEED_DIR="$UPLOAD_DIR/feed"
mkdir "$FEED_DIR"
cp "$ZIP" "$FEED_DIR/"
cp "$NOTES" "$FEED_DIR/Mediafold-$VERSION.md"
"$SPARKLE_BIN/generate_appcast" --account "$SPARKLE_ACCOUNT" --embed-release-notes \
    --download-url-prefix "$DOWNLOADS" "$FEED_DIR"
cp "$FEED_DIR/appcast.xml" dist/appcast.xml
bash scripts/cask.sh "$VERSION" "$ZIP" >dist/mediafold.rb
echo "Ready: $ZIP, dist/appcast.xml and dist/mediafold.rb"
