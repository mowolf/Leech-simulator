#!/bin/bash
set -euo pipefail
: "${GODOT:?}"
# Values contain identifiers, not credentials. Private keys never enter Godot's preset.
export LEECH_EXPORT_TEAM="${APPLE_TEAM_ID:-UNSIGNED00}"
export LEECH_EXPORT_BUNDLE="${BUNDLE_ID:-com.mowolf.leech-simulator}"
python3 - <<'PY'
import os, pathlib, re
p=pathlib.Path('game/export_presets.cfg')
s=p.read_text()
for key,value in [('application/app_store_team_id',os.environ['LEECH_EXPORT_TEAM']),('application/bundle_identifier',os.environ['LEECH_EXPORT_BUNDLE']),('application/version',os.environ.get('BUILD_NUMBER','1'))]:
    if not re.fullmatch(r'[A-Za-z0-9.-]+',value): raise SystemExit('Invalid export identifier: '+key)
    s=re.sub(r'^'+re.escape(key)+r'=.*$',key+'="'+value+'"',s,flags=re.M)
p.write_text(s)
PY
"$GODOT" --headless --path game --editor --import --quit
mkdir -p build/ios
"$GODOT" --headless --verbose --path game --export-release iOS "$(pwd)/build/ios/LeechSimulator.xcodeproj" 2>&1 | tee "${RUNNER_TEMP:-/tmp}/godot-export.log"
test -f build/ios/LeechSimulator.xcodeproj/project.pbxproj
