#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
bash full-ui/safe-tests.sh gif
docker cp loom-linux-check:/build/ui-ffmpeg/test.mp4 log/ui-ffmpeg/test.mp4
ffprobe -v error -show_entries stream=codec_name,width,height:packet=pts_time,duration_time -of json log/ui-ffmpeg/test.mp4 | python3 -c '
import sys,json
v=json.load(sys.stdin)
assert v["streams"][0]["codec_name"]=="h264"
assert [(float(p["pts_time"]),float(p["duration_time"])) for p in v["packets"]]==[(0,.1),(.1,.2),(.3,.05)]
print("H.264 MP4: 3 frames, 100/200/50 ms")'
