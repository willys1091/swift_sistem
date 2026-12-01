#!/bin/bash
OUT=${OUT:-/private/tmp/aglift-parity}
mkdir -p "$OUT/vid"
FLUTTER_SIM=${FLUTTER_SIM:?isi FLUTTER_SIM dengan UDID simulator Flutter}
SWIFT_SIM=${SWIFT_SIM:-3F069A36-B1DE-4E00-9601-34B36867CF90}
WHICH=$1; NAME=$2; shift 2
SECS=${SECS:-16}
ENTITY='{"id":1,"companyId":1,"userName":"Eki Pratama","userEmail":"eki@aglift.app","department":null,"companyName":"PT Aglift Indonesia","appName":"AGLIFT"}'
TOKEN=$(curl -s -X POST http://127.0.0.1:8000/api/login -H "Content-Type: application/json" -d '{"email":"eki@aglift.app","password":"password123"}' | python3 -c "import sys,json; print(json.load(sys.stdin)['token'])")
pairs=(AGLIFT_BASE_URL=http://127.0.0.1:8000/api AGLIFT_THEME=light AGLIFT_LOCALE=id AGLIFT_TOKEN="$TOKEN" AGLIFT_ENTITY="$ENTITY" AGLIFT_USER_NAME="Eki Pratama" AGLIFT_USER_EMAIL="eki@aglift.app" "$@")
if [ "$WHICH" = swift ]; then UDID=$SWIFT_SIM; BUNDLE=app.aglift.sistem; else UDID=$FLUTTER_SIM; BUNDLE=com.aglift.sistemAglift; fi
DOC="$(xcrun simctl get_app_container $FLUTTER_SIM com.aglift.sistemAglift data)/Documents"
python3 - "$DOC/aglift_debug.json" "${pairs[@]}" <<'PY'
import sys, json
out = {}
for kv in sys.argv[2:]:
    k, _, v = kv.partition("=")
    out[k] = v
open(sys.argv[1], "w").write(json.dumps(out))
PY
envs=(); for kv in "${pairs[@]}"; do envs+=("SIMCTL_CHILD_$kv"); done
xcrun simctl terminate $UDID $BUNDLE >/dev/null 2>&1
rm -f "$OUT/vid/$NAME.mp4"
xcrun simctl io $UDID recordVideo --codec=h264 --force "$OUT/vid/$NAME.mp4" >/dev/null 2>&1 &
REC=$!
sleep 2
env "${envs[@]}" xcrun simctl launch $UDID $BUNDLE >/dev/null
sleep $SECS
kill -INT $REC; wait $REC 2>/dev/null
ls -la "$OUT/vid/$NAME.mp4"
