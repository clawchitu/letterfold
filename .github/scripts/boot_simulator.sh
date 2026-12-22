#!/bin/bash
# CI only: boots the iPhone 18 Pro (iOS 27.0) simulator and exports its id as UDID for the next steps.
# On the xcode-27 image a booted simulator holds the runner at load 300+ until tests crawl or the runner drops out
# (https://github.com/actions/runner-images/issues/15553), so background services that Letterfold never uses are
# switched off, on the runner and in the simulator. Speech, audio and accessibility stay on. Drop all this when that issue is fixed.
set -euo pipefail
HERE=$(cd "$(dirname "$0")" && pwd)

# The runner itself: Spotlight indexes every file of the build and the simulator, and spindump and ReportCrash pile up.
sudo mdutil -a -i off >/dev/null 2>&1 || true
for d in com.apple.metadata.mds com.apple.spindump com.apple.ReportCrash.Root; do sudo launchctl bootout "system/$d" || true; done
launchctl bootout "gui/$(id -u)/com.apple.ReportCrash" || true
echo "before the boot: $(sysctl -n vm.loadavg)"

UDID=$(xcrun simctl list devices "iOS 27.0" -j | jq -r '[.devices[][] | select(.name == "iPhone 18 Pro")][0].udid')
echo "UDID=$UDID" >> "$GITHUB_ENV"
xcrun simctl bootstatus "$UDID" -b | tail -1
echo "booted: $(sysctl -n vm.loadavg)"

# A call now and then hangs, hence the 30-second limit; a service that is not running is no error.
printf 'com.apple.%s\n' \
  appstored assistant_cdmd assistantd biomed biomesyncd chronod cloudd contactsd diagnosticextensionsd \
  findmy.findmylocated gamed generativeexperiencesd geod healthd homed intelligenceplatformd itunescloudd itunesstored \
  modelcatalogd parsec-fbf parsecd passd photoanalysisd remindd searchd siri.context.service siriactionsd \
  siriinferenced siriknowledged suggestd triald weatherd |
  xargs -P 4 -I{} "$HERE/limit.sh" 30 xcrun simctl spawn "$UDID" launchctl bootout "system/{}"
echo "services off: $(sysctl -n vm.loadavg)"

for _ in $(seq 20); do           # up to five minutes for the boot burst to pass
  load=$(sysctl -n vm.loadavg | awk '{print int($2)}')
  echo "load $load"
  [ "$load" -lt 40 ] && break
  sleep 15
done
