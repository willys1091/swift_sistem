#!/bin/bash
HERE="$(cd "$(dirname "$0")" && pwd)"
while read -r spec; do
  [ -z "$spec" ] && continue
  set -- $spec
  name=$1; shift
  "$HERE/capture.sh" "$name" "$@" >/dev/null
  echo "$name"
done < "${1:-$HERE/routes.txt}"
