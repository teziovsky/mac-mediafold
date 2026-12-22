#!/usr/bin/env bash
# Fails when syncing the String Catalog would change it: a string in the code that was never synced or translated,
# or a key from deleted code that is still in the catalog. Run through `pnpm strings:check`.
#
# It removes the Debug build first so no `.stringsdata` from deleted code is left over, syncs, and compares the
# result with the catalog as it was before (so it also works while the catalog change is not committed yet).
# It always puts the catalog back as it was, so a failed check leaves the tree untouched and a second run fails again.
# On a difference run `pnpm strings:sync`, translate the new keys, and commit.
set -euo pipefail

APP="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
ROOT="$(cd "$APP/../.." && pwd)"
CATALOG="$APP/Mediafold/Localization/Localizable.xcstrings"

BEFORE="$(mktemp)"
cp "$CATALOG" "$BEFORE"
# Whatever happens after the copy, restore the catalog and remove the copy.
trap 'cp "$BEFORE" "$CATALOG"; rm -f "$BEFORE"' EXIT

cd "$ROOT"
rm -rf "$APP/build/DerivedData"
pnpm run strings:sync

if ! diff -u "$BEFORE" "$CATALOG"; then
	echo >&2
	echo "The String Catalog was out of date. Run pnpm strings:sync, translate the new keys, and commit." >&2
	exit 1
fi
echo "The String Catalog is in sync with the code."
