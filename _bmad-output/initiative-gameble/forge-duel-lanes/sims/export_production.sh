#!/bin/sh
# Runs catalogue_export.rb inside the production container, read-only, and writes production_pairs.json next to this file.
# From anywhere: _bmad-output/initiative-gameble/forge-duel-lanes/sims/export_production.sh [destination, production by default]
set -eu
here=$(cd "$(dirname "$0")" && pwd)
cd "$here/../../../.."
code=$(base64 -w0 < "$here/catalogue_export.rb")
bin/kamal app exec -d "${1:-production}" --roles web --reuse "bin/rails runner 'CATALOGUE_TO_STDOUT = true; eval(%($code).unpack1(%(m)))'" > "$here/production_export.log"
sed -n '/^CATALOGUE_JSON_BEGIN$/,/^CATALOGUE_JSON_END$/p' "$here/production_export.log" | sed '1d;$d' > "$here/production_pairs.json"
test -s "$here/production_pairs.json" || { echo "no export in the answer: see $here/production_export.log" >&2; exit 1; }
rm "$here/production_export.log"
echo "written: $here/production_pairs.json ($(wc -c < "$here/production_pairs.json") bytes)"
