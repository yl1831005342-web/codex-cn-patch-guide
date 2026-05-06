#!/usr/bin/env bash
# eagle-batch-save.sh — 批量保存图片 URL 到 Eagle
#
# 用法:
#   cat urls.txt | eagle-batch-save.sh "来源URL" "标签1,标签2"
#   或直接传入 JSON 文件:
#   eagle-batch-save.sh images.json
#
# JSON 格式:
#   [
#     {"url": "...", "name": "...", "tags": ["..."]},
#     ...
#   ]
#
# 环境变量:
#   EAGLE_API_TOKEN — Eagle API token（必需）
#   EAGLE_PORT       — Eagle API 端口（默认 41595）

set -euo pipefail

EAGLE_PORT="${EAGLE_PORT:-41595}"
API_BASE="http://localhost:${EAGLE_PORT}/api/item/addFromURL"

TOKEN="${EAGLE_API_TOKEN:-}"

if [ -z "$TOKEN" ]; then
  echo "错误: 请设置环境变量 EAGLE_API_TOKEN" >&2
  echo "获取方式: Eagle → 偏好设置 → 开发者选项 → API Token" >&2
  exit 1
fi

save_image() {
  local payload="$1"
  local resp
  resp=$(curl -s -w "\n%{http_code}" -X POST "${API_BASE}?token=${TOKEN}" \
    -H "Content-Type: application/json" \
    -d "$payload")
  local http_code
  http_code=$(echo "$resp" | tail -1)
  local body
  body=$(echo "$resp" | sed '$d')

  if [ "$http_code" = "200" ]; then
    local status
    status=$(echo "$body" | python3 -c "import sys,json; print(json.load(sys.stdin).get('status','error'))" 2>/dev/null || echo "parse_error")
    if [ "$status" = "success" ]; then
      echo "✓ 已保存" >&2
      return 0
    else
      echo "✗ API 返回错误: $body" >&2
      return 1
    fi
  else
    echo "✗ HTTP ${http_code}: ${body}" >&2
    return 1
  fi
}

# 检查 Eagle 是否运行
if ! curl -s --connect-timeout 2 "http://localhost:${EAGLE_PORT}/api/folder/list?token=${TOKEN}" > /dev/null 2>&1; then
  echo "错误: 无法连接到 Eagle API (${API_BASE})" >&2
  echo "请确认 Eagle 已启动，且偏好设置中启用了 API" >&2
  exit 1
fi

SUCCESS=0
FAIL=0
TOTAL=0

# 模式 1: 从 JS 提取的 JSON 数组
if [ -f "$1" ]; then
  while IFS= read -r item; do
    [ -z "$item" ] && continue
    TOTAL=$((TOTAL + 1))
    if save_image "$item"; then
      SUCCESS=$((SUCCESS + 1))
    else
      FAIL=$((FAIL + 1))
    fi
    sleep 0.3
  done < <(python3 -c "
import sys, json
data = json.load(open('$1'))
for item in data:
    print(json.dumps(item))
" 2>/dev/null)
else
  # 模式 2: stdin 流式（每行一个 URL）
  WEBSITE="${1:-}"
  TAGS_STR="${2:-}"
  IFS=',' read -r -a TAGS <<< "${TAGS_STR}"

  while IFS= read -r url; do
    [ -z "$url" ] && continue
    TOTAL=$((TOTAL + 1))
    name=$(basename "$url" | cut -d'?' -f1 | cut -d'#' -f1)
    payload=$(python3 -c "
import json
print(json.dumps({
    'url': '$url',
    'name': '$name',
    'website': '$WEBSITE',
    'tags': $(python3 -c "import json; print(json.dumps(list('${TAGS_STR}'.split(',')) if '${TAGS_STR}' else []))")
}))
" 2>/dev/null)
    if save_image "$payload"; then
      SUCCESS=$((SUCCESS + 1))
    else
      FAIL=$((FAIL + 1))
    fi
    sleep 0.3
  done
fi

echo ""
echo "完成: ${SUCCESS}/${TOTAL} 成功, ${FAIL} 失败"
[ "$FAIL" -gt 0 ] && exit 1
exit 0
