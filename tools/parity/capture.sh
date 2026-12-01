#!/bin/bash
HERE="$(cd "$(dirname "$0")" && pwd)"
OUT=${OUT:-/private/tmp/aglift-parity}
mkdir -p "$OUT/shots"
SWIFT_SIM=${SWIFT_SIM:-3F069A36-B1DE-4E00-9601-34B36867CF90}
FLUTTER_SIM=${FLUTTER_SIM:?isi FLUTTER_SIM dengan UDID simulator Flutter}
NAME=$1; shift
WAIT=${WAIT:-20}
ENTITY=${ENTITY:-'{"id":1,"companyId":1,"userName":"Eki Pratama","userEmail":"eki@aglift.app","department":null,"companyName":"PT Aglift Indonesia","appName":"AGLIFT"}'}
TOKEN=${TOKEN:-$(curl -s -X POST http://127.0.0.1:8000/api/login -H "Content-Type: application/json" -d '{"email":"eki@aglift.app","password":"password123"}' | python3 -c "import sys,json; print(json.load(sys.stdin)['token'])")}
pairs=(AGLIFT_BASE_URL=http://127.0.0.1:8000/api AGLIFT_THEME=light AGLIFT_LOCALE=id AGLIFT_TOKEN="$TOKEN" AGLIFT_ENTITY="$ENTITY" AGLIFT_USER_NAME="Eki Pratama" AGLIFT_USER_EMAIL="eki@aglift.app" "$@")
envs=()
for kv in "${pairs[@]}"; do envs+=("SIMCTL_CHILD_$kv"); done
DOC="$(xcrun simctl get_app_container $FLUTTER_SIM com.aglift.sistemAglift data)/Documents"
mkdir -p "$DOC"
python3 - "$DOC/aglift_debug.json" "${pairs[@]}" <<'PY'
import sys, json
out = {}
for kv in sys.argv[2:]:
    k, _, v = kv.partition("=")
    out[k] = v
open(sys.argv[1], "w").write(json.dumps(out))
PY
xcrun simctl terminate $SWIFT_SIM app.aglift.sistem >/dev/null 2>&1
xcrun simctl terminate $FLUTTER_SIM com.aglift.sistemAglift >/dev/null 2>&1
env "${envs[@]}" xcrun simctl launch $SWIFT_SIM app.aglift.sistem >/dev/null &
xcrun simctl launch $FLUTTER_SIM com.aglift.sistemAglift >/dev/null &
wait
sleep $WAIT
xcrun simctl io $SWIFT_SIM screenshot "$OUT/shots/${NAME}_swift.png" >/dev/null 2>&1
xcrun simctl io $FLUTTER_SIM screenshot "$OUT/shots/${NAME}_flutter.png" >/dev/null 2>&1
echo "$OUT/shots/${NAME}"
