#!/bin/bash
for pair in ${SWIFT_SIM:-3F069A36-B1DE-4E00-9601-34B36867CF90}:app.aglift.sistem ${FLUTTER_SIM:+$FLUTTER_SIM:com.aglift.sistemAglift}; do
  u=${pair%%:*}; b=${pair#*:}
  xcrun simctl terminate $u $b >/dev/null 2>&1
  D=$(xcrun simctl get_app_container $u $b data)/Library/Preferences/$b
  for k in flutter.permission_cache flutter.permission_fetched_at flutter.permission_user_id flutter.permission_company_id; do
    xcrun simctl spawn $u defaults delete "$D" $k >/dev/null 2>&1
  done
done
