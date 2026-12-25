#!/bin/bash
# Films the real Athevia app in the iPhone Simulator, with a made-up athlete. Meant for GitHub's Macs.
set -x
cd "$(dirname "$0")/.."; OUT=$PWD/demo/out/${1:-local}; mkdir -p "$OUT"
X=$(ls -d /Applications/Xcode_26*.app 2>/dev/null | grep -vi beta | sort -V | tail -1); [ -n "$X" ] && export DEVELOPER_DIR=$X/Contents/Developer
xcodebuild -version
ID=$(xcrun simctl list devices available -j | python3 -c "
import json,sys
d=json.load(sys.stdin)['devices'];c=[(r,x['name'],x['udid']) for r in sorted(d) if 'iOS' in r for x in d[r]]
for n in('iPhone 17','iPhone 17 Pro','iPhone 16','iPhone 16 Pro'):
    m=[x for x in c if x[1]==n]
    if m: print(m[-1][2]); break")
xcrun simctl list devices available | grep "$ID"
xcrun simctl boot "$ID"
build() { xcodebuild build-for-testing -project Athevia.xcodeproj -scheme Athevia -destination "id=$ID" -derivedDataPath build -skipMacroValidation -skipPackagePluginValidation ONLY_ACTIVE_ARCH=YES COMPILER_INDEX_STORE_ENABLE=NO "$@" > "$OUT/build.log" 2>&1; }
date +%T; build || build CODE_SIGNING_ALLOWED=NO; B=$?; date +%T
grep -E "error:|BUILD" "$OUT/build.log" | sort -u | head -30; tail -c 30000 "$OUT/build.log" > "$OUT/b" && mv "$OUT/b" "$OUT/build.log"; [ $B = 0 ] || exit 0
xcrun simctl bootstatus "$ID" -b | tail -1
xcrun simctl status_bar "$ID" override --time 9:41 --batteryState charged --batteryLevel 100 --cellularBars 4 --wifiBars 3
xcrun simctl ui "$ID" appearance light
xcrun simctl io "$ID" recordVideo --codec h264 --force "$OUT/raw.mov" 2> /tmp/rec.txt & R=$!
until grep -q "Recording started" /tmp/rec.txt; do sleep 0.05; kill -0 $R || break; done; python3 -c "import time;print('DEMO START',time.time())"
TEST_RUNNER_DEMO_TOUR=1 xcodebuild test-without-building -project Athevia.xcodeproj -scheme Athevia -destination "id=$ID" -derivedDataPath build -parallel-testing-enabled NO -only-testing:AtheviaUITests/DemoTourUITests > "$OUT/test.log" 2>&1
kill -INT $R; wait $R
grep -E "DEMO|error:|Test Case|\*\* TEST" "$OUT/test.log"; tail -c 30000 "$OUT/test.log" > "$OUT/b" && mv "$OUT/b" "$OUT/test.log"
xcrun simctl io "$ID" screenshot "$OUT/last.png"; ls -la "$OUT"
exit 0
