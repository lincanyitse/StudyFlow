#!/usr/bin/env bash
set -euo pipefail

usage() {
  cat >&2 <<'EOF'
用法：./scripts/package_plan.sh <计划目录> [-s YYYY-MM-DD] [-r HH:mm] [-t 标题] [-o 输出.zip] [-f]
EOF
  exit 2
}

[[ $# -ge 1 ]] || usage
source_dir="$1"
shift
start_date=""
reminder_time=""
title=""
output=""
force=0

while [[ $# -gt 0 ]]; do
  case "$1" in
    -s|--start-date) start_date="${2:-}"; shift 2 ;;
    -r|--reminder-time) reminder_time="${2:-}"; shift 2 ;;
    -t|--title) title="${2:-}"; shift 2 ;;
    -o|--output) output="${2:-}"; shift 2 ;;
    -f|--force) force=1; shift ;;
    *) usage ;;
  esac
done

[[ -d "$source_dir" ]] || { echo "源目录不存在：$source_dir" >&2; exit 1; }

python_bin=""
if command -v python3 >/dev/null 2>&1; then
  python_bin="python3"
elif command -v python >/dev/null 2>&1; then
  python_bin="python"
else
  echo "需要 python3 或 python 来校验并打包计划目录" >&2
  exit 1
fi

"$python_bin" - "$source_dir" "$start_date" "$reminder_time" "$title" "$output" "$force" <<'PY'
import csv
import io
import os
import re
import sys
import zipfile
from datetime import datetime

source_dir, start_date, reminder_time, title, output, force = sys.argv[1:7]
source_dir = os.path.abspath(source_dir)
folder_name = os.path.basename(source_dir.rstrip(os.sep))
title = title.strip() or folder_name
output = os.path.abspath(output or os.path.join(os.path.dirname(source_dir), folder_name + '.zip'))

if start_date:
    if not re.fullmatch(r'\d{4}-\d{2}-\d{2}', start_date):
        sys.exit(f'StartDate 必须是 YYYY-MM-DD：{start_date}')
    try:
        datetime.strptime(start_date, '%Y-%m-%d')
    except ValueError:
        sys.exit(f'不存在的日期：{start_date}')
if reminder_time and not re.fullmatch(r'([01]\d|2[0-3]):[0-5]\d', reminder_time):
    sys.exit(f'ReminderTime 必须是 HH:mm（24 小时制）：{reminder_time}')
if os.path.exists(output) and force != '1':
    sys.exit(f'输出文件已存在：{output}（如需覆盖请加 -f）')

entries = {}
for root, dirs, files in os.walk(source_dir):
    dirs[:] = [d for d in dirs if d not in ('__MACOSX', '.git')]
    for name in files:
        if name in ('.DS_Store', 'Thumbs.db') or name.startswith('._'):
            continue
        full = os.path.join(root, name)
        if os.path.islink(full):
            sys.exit(f'不允许包含符号链接：{full}')
        rel = os.path.relpath(full, source_dir).replace(os.sep, '/')
        if rel.lower().endswith('.zip'):
            sys.exit(f'不允许嵌套 zip：{rel}')
        size = os.path.getsize(full)
        if size > 256 * 1024:
            sys.exit(f'单个文件不能超过 256 KB：{rel}')
        entries[rel] = full

if not entries:
    sys.exit('源目录为空')
if len(entries) > 50:
    sys.exit('目录内文件不能超过 50 个')
if sum(os.path.getsize(p) for p in entries.values()) > 2 * 1024 * 1024:
    sys.exit('目录总大小不能超过 2 MB')

def read_text(path):
    raw = open(path, 'rb').read()
    if raw.startswith(b'\xef\xbb\xbf'):
        raw = raw[3:]
    try:
        return raw.decode('utf-8').replace('\r\n', '\n')
    except UnicodeDecodeError:
        sys.exit(f'文件不是有效的 UTF-8：{path}')

lower_map = {k.lower(): k for k in entries}
has_root_plan = 'plan.md' in lower_map or 'plan.csv' in lower_map
generated_plan = None

if not has_root_plan and (start_date or reminder_time):
    csv_candidates = [
        k for k in entries
        if k.lower().endswith('.csv')
        and re.match(r'^(Day|day|date|日期),', read_text(entries[k]).split('\n')[0])
    ]
    if len(csv_candidates) == 1:
        rows = list(csv.DictReader(io.StringIO(read_text(entries[csv_candidates[0]]))))
        lines = ['---', f'title: {title}']
        if start_date:
            lines.append(f'startDate: {start_date}')
        if reminder_time:
            lines.append(f'reminderTime: "{reminder_time}"')
        lines += ['---', '']
        for idx, row in enumerate(rows, 1):
            day = (row.get('Day') or row.get('day') or row.get('天数') or str(idx)).strip()
            topic = (row.get('主题') or row.get('topic') or '').strip()
            task = (row.get('核心任务') or row.get('title') or row.get('任务') or '').strip()
            name = f'{topic}：{task}' if topic and task and topic != task else (task or topic)
            if not name:
                sys.exit(f'CSV 第 {idx + 1} 行缺少任务标题')
            item = f'- [ ] Day {day} · {name}'
            minutes = (row.get('minutes') or row.get('时长') or '').strip()
            if minutes:
                item += f'｜时长：{minutes}'
            deliver = (row.get('成果') or row.get('deliverable') or row.get('产出') or '').strip()
            if deliver:
                item += f'｜产出：{deliver}'
            lines.append(item)
        generated_plan = '\n'.join(lines) + '\n'

if not has_root_plan and not generated_plan:
    md_tasks = [
        k for k in entries
        if k.lower().endswith(('.md', '.markdown'))
        and re.search(r'(?m)^- \[ \]\s+\S', read_text(entries[k]))
    ]
    csv_plans = [
        k for k in entries
        if k.lower().endswith('.csv')
        and re.match(r'^(Day|day|date|日期),', read_text(entries[k]).split('\n')[0])
    ]
    if not md_tasks and len(csv_plans) != 1:
        sys.exit('找不到唯一主计划；请添加 plan.md / plan.csv，或传入 -s 从打卡 CSV 生成')

os.makedirs(os.path.dirname(output), exist_ok=True)
with zipfile.ZipFile(output, 'x' if force != '1' else 'w', zipfile.ZIP_DEFLATED) as zf:
    for rel in sorted(entries):
        zf.write(entries[rel], rel)
    if generated_plan:
        zf.writestr('plan.md', generated_plan.encode('utf-8'))

count = len(entries) + (1 if generated_plan else 0)
print(f'已生成计划包：{output}（{os.path.getsize(output) / 1024:.1f} KB，含 {count} 个文件）')
PY
