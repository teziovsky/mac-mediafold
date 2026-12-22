#!/usr/bin/env bash
# Adds the strings the last Debug build found in the code to the String Catalog and marks
# the ones the code no longer uses as stale. Run through `pnpm strings:sync`, which builds first.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

CATALOG="Mediafold/Localization/Localizable.xcstrings"
OBJECTS="build/DerivedData/Build/Intermediates.noindex/Mediafold.build/Debug/Mediafold.build/Objects-normal"

STRINGSDATA=()
while IFS= read -r -d '' file; do
	STRINGSDATA+=("$file")
done < <(find "$OBJECTS" -name '*.stringsdata' -print0 2>/dev/null)

if [[ ${#STRINGSDATA[@]} -eq 0 ]]; then
	echo "No .stringsdata under $OBJECTS. Run \`pnpm run build\` first." >&2
	exit 1
fi

xcrun xcstringstool sync "$CATALOG" --stringsdata "${STRINGSDATA[@]}"
# `xcstringstool` writes ` : ` between key and value. Rewrite the catalog in the one style the repository keeps
# (2-space indent, `"key": value`, non-ASCII as is, keys in the order the tool wrote them, no final newline),
# so a sync that adds nothing leaves `git diff` empty.
python3 - "$CATALOG" <<'PY'
import json
import sys

path = sys.argv[1]
with open(path, encoding="utf-8") as handle:
    catalog = json.load(handle)
with open(path, "w", encoding="utf-8") as handle:
    json.dump(catalog, handle, indent=2, ensure_ascii=False, separators=(",", ": "))
PY

echo "Synced $CATALOG from ${#STRINGSDATA[@]} .stringsdata files."
