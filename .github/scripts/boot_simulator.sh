#!/bin/bash
# CI only: boots the iPhone 18 Pro (iOS 27.0) simulator and exports its id as UDID for the next steps.
# On the xcode-27 image a booted simulator holds the runner at load 300+ until tests crawl or the runner drops out
# (https://github.com/actions/runner-images/issues/15553), so the background services Letterfold never uses are
# switched off. Speech, audio and accessibility stay on. Drop the list when that issue is fixed.
set -euo pipefail
UDID=$(xcrun simctl list devices "iOS 27.0" -j | jq -r '[.devices[][] | select(.name == "iPhone 18 Pro")][0].udid')
echo "UDID=$UDID" >> "$GITHUB_ENV"
xcrun simctl bootstatus "$UDID" -b | tail -1
echo "booted: $(sysctl -n vm.loadavg)"

for s in appstored assistant_cdmd assistantd biomed biomesyncd chronod cloudd contactsd diagnosticextensionsd \
  findmy.findmylocated gamed generativeexperiencesd geod healthd homed intelligenceplatformd itunescloudd itunesstored \
  modelcatalogd parsec-fbf parsecd passd photoanalysisd remindd searchd siri.context.service siriactionsd \
  siriinferenced siriknowledged suggestd triald weatherd; do
  xcrun simctl spawn "$UDID" launchctl disable "system/com.apple.$s" || true
  xcrun simctl spawn "$UDID" launchctl bootout "system/com.apple.$s" 2>/dev/null || true
done

for _ in $(seq 20); do           # up to five minutes for the boot burst to pass
  load=$(sysctl -n vm.loadavg | awk '{print int($2)}')
  echo "load $load"
  [ "$load" -lt 40 ] && break
  sleep 15
done
