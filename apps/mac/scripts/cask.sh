#!/usr/bin/env bash
# Prints the Homebrew cask of a released zip: scripts/cask.sh <version> <zip>
# release.sh writes it to dist/mediafold.rb. It goes to Casks/ in https://github.com/teziovsky/homebrew-tap
# once the zip can be downloaded; from then on this works: brew install --cask teziovsky/tap/mediafold
set -euo pipefail

VERSION="${1:?Usage: scripts/cask.sh <version> <zip>}"
SHA256="$(shasum -a 256 "${2:?Usage: scripts/cask.sh <version> <zip>}" | cut -d ' ' -f 1)"

cat <<CASK
cask "mediafold" do
  version "$VERSION"
  sha256 "$SHA256"

  url "https://github.com/teziovsky/mac-mediafold/releases/download/v#{version}/Mediafold-#{version}.zip"
  name "Mediafold"
  desc "Exports photos and videos, fixes their dates, sorts them into year folders"
  homepage "https://github.com/teziovsky/mac-mediafold"

  auto_updates true
  depends_on macos: :tahoe

  app "Mediafold.app"

  uninstall quit: "com.teziovsky.mediafold"
end
CASK
