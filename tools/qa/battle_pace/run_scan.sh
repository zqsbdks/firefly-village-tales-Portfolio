#!/bin/bash
# 斗虫节奏试跑的并行启动（2026-11-16 节奏会话）：把 tools/test/battle_species_sim.gd 分成几个进程同时跑。
# 用法（在项目根目录）：bash tools/qa/battle_pace/run_scan.sh <名字> <共几份> <隔几份跑一份> [场地参数=值 ...]
#   全量（4950 对各 1 局，12 个进程）：run_scan.sh 改前 12 1
#   十二分之一抽样、6 个进程：        run_scan.sh 试一 72 12 pace_open_for=10 pace_open=0.4
# 结果写到 .test_runs/battle_pace/<名字>_<第几份>.tsv，虫种资料 <名字>_0.meta.tsv；汇总用 summary.py。
# 口径同 2026-11-12：7 级野生个体、每对 1 局。一局模拟约两秒，全量 12 个进程约二十分钟。
set -u
name="$1"; parts="$2"; stride="$3"; shift 3
godot="${GODOT:-F:/gg_game_cloud/tools/godot/Godot_v4.6.3-stable_win64_console.exe}"
out="$(pwd -W)/.test_runs/battle_pace"
mkdir -p .test_runs/battle_pace
p=0
while [ "$p" -lt "$parts" ]; do
  "$godot" --headless --path . -s res://tools/test/battle_species_sim.gd -- 7 1 "$out/${name}_${p}.tsv" "$p/$parts" "$@" > ".test_runs/battle_pace/${name}_${p}.log" 2>&1 &
  p=$((p + stride))
done
wait
grep -h "SIM_DONE" .test_runs/battle_pace/${name}_*.log | wc -l
