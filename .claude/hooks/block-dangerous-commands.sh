#!/usr/bin/env bash
# PreToolUse(Bash) フック: 危険なコマンドを検出したら exit 2 で実行をブロックする ああああ
# 対象: rm -rf / git push --force / sudo

# stdin の JSON から tool_input.command を取り出す (jq 非依存)
COMMAND=$(python3 -c 'import json,sys; print(json.load(sys.stdin).get("tool_input",{}).get("command",""))')

block() {
  echo "ブロックしました: $1 は禁止されています (コマンド: $COMMAND)" >&2
  exit 2
}

# rm -rf (-fr, -Rf, -r -f, --recursive --force などの書き方も含む)
if echo "$COMMAND" | grep -qE '(^|[;&|[:space:]])rm[[:space:]]' ; then
  RM_ARGS=$(echo "$COMMAND" | grep -oE '(^|[;&|[:space:]])rm[[:space:]][^;&|]*')
  if echo "$RM_ARGS" | grep -qE '[[:space:]](-[a-zA-Z]*[rR][a-zA-Z]*[fF]|-[a-zA-Z]*[fF][a-zA-Z]*[rR])([[:space:]]|$)' \
    || { echo "$RM_ARGS" | grep -qE '[[:space:]](-[a-zA-Z]*[rR]|--recursive)([[:space:]]|$)' \
      && echo "$RM_ARGS" | grep -qE '[[:space:]](-[a-zA-Z]*[fF]|--force)([[:space:]]|$)'; }; then
    block "rm -rf"
  fi
fi

# git push --force (-f, --force-with-lease も含む)
if echo "$COMMAND" | grep -qE '(^|[;&|[:space:]])git[[:space:]]+push([[:space:]][^;&|]*)?[[:space:]](--force|-f)([[:space:]=]|-with-lease|$)'; then
  block "git push --force"
fi

# sudo
if echo "$COMMAND" | grep -qE '(^|[;&|[:space:]])sudo([[:space:]]|$)'; then
  block "sudo"
fi

exit 0
