#!/bin/bash
# 把社长秘书覆盖层同步进 CowAgent 工作区(默认 ~/cow)。
# 已存在的同名文件会先备份为 *.bak.<时间戳>,不会直接覆盖。
set -e

WORKSPACE="${COW_WORKSPACE:-$HOME/cow}"
SRC="$(cd "$(dirname "$0")/workspace" && pwd)"
TS="$(date +%Y%m%d%H%M%S)"

echo "🐄 同步社长秘书覆盖层 → ${WORKSPACE}"
mkdir -p "${WORKSPACE}/skills"

backup_then_copy() {
  local src="$1" dst="$2"
  if [ -e "$dst" ]; then
    cp -r "$dst" "${dst}.bak.${TS}"
    echo "  备份已有文件: ${dst} → ${dst}.bak.${TS}"
  fi
  cp -r "$src" "$dst"
  echo "  ✅ ${dst}"
}

# 人设 / 规则 / 档案
for f in AGENT.md USER.md RULE.md; do
  backup_then_copy "${SRC}/${f}" "${WORKSPACE}/${f}"
done

# 技能
for d in "${SRC}"/skills/*/; do
  name="$(basename "$d")"
  backup_then_copy "$d" "${WORKSPACE}/skills/${name}"
done

# mcp 示例(不直接覆盖真实 mcp.json)
if [ ! -f "${WORKSPACE}/mcp.json" ]; then
  cp "${SRC}/mcp.json.example" "${WORKSPACE}/mcp.json.example"
  echo "  ℹ️  已放置 ${WORKSPACE}/mcp.json.example,按需改名为 mcp.json 并填写"
else
  echo "  ℹ️  已存在 ${WORKSPACE}/mcp.json,跳过(参考 ${SRC}/mcp.json.example)"
fi

echo "✅ 完成。下一步:填写 ${WORKSPACE}/USER.md,并在 CowAgent 根目录用 config.json 启动。"
