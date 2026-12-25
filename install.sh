#!/usr/bin/env bash
# 그로잇 아이디어(growit-idea) 설치
#   ./install.sh <claude|codex|antigravity|hermes|all> [--project] [--no-rules]
#   ./install.sh --version [--project]    이 폴더의 버전과 설치된 버전 비교
#   ./install.sh uninstall <도구|all> [--project]
# --project: 지금 폴더(프로젝트)에만 설치. 없으면 내 컴퓨터 전체에 설치.
# all      : 이 컴퓨터에 깔려 있는 도구에만 설치한다(--project면 프로젝트 폴더 두 곳 모두).
# --no-rules: Codex 규칙 파일에 안내를 넣지 않는다(이미 넣었으면 뺀다). 이름($growit-idea)으로만 부르게 된다.
# 하는 일: SKILL.md, references/, LICENSE를 도구의 스킬 폴더에 복사한다.
# Codex만 한 가지를 더 한다. Codex는 대화를 시작할 때 스킬의 이름만 받고 설명은 받지 않아서, 말로 부르면 언제 써야
# 하는지 모른다. 그래서 Codex가 늘 읽는 규칙 파일(AGENTS.md) 끝에 rules/codex.md를 넣는다. 원래 내용은 그대로 두고 먼저 백업한다.
# 다른 도구의 규칙 파일이나 git 설정은 고치지 않는다. 이미 설치된 것이 지금 것과 다르면 덮어쓰기 전에 백업한다.
# 링크가 아니라 복사로 설치한다(Antigravity는 링크로 연결한 스킬 폴더를 못 찾는 경우가 있다).
set -euo pipefail
ROOT="$(cd "$(dirname "$0")" && pwd)"
NAME="growit-idea"
TOOLS="claude codex antigravity hermes"
VERSION="$(sed -n 's/^  version: "\(.*\)"$/\1/p' "$ROOT/SKILL.md" | head -1)"

RULES_SRC="$ROOT/rules/codex.md"; RULES_BEGIN="<!-- growit-idea:start"; RULES_END="<!-- growit-idea:end -->"

CMD=""; ARG=""; SCOPE=""; RULES=1
for a in "$@"; do
  case "$a" in
    --project) SCOPE="--project" ;;
    --no-rules) RULES="" ;;
    -*) case "$a" in --version) CMD="$a" ;; *) echo "모르는 옵션: $a"; exit 1 ;; esac ;;
    *) if [ -z "$CMD" ]; then CMD="$a"; else ARG="$a"; fi ;;
  esac
done

dest() {  # 도구별 스킬 폴더 (각 도구의 공식 문서 기준, 2026-12-25 확인)
  if [ "$SCOPE" = "--project" ]; then
    case "$1" in
      claude) echo ".claude/skills" ;;
      codex|antigravity|hermes) echo ".agents/skills" ;;
    esac
  else
    case "$1" in
      claude) echo "$HOME/.claude/skills" ;;
      codex) echo "$HOME/.agents/skills" ;;
      antigravity) echo "$HOME/.gemini/config/skills" ;;
      hermes) echo "${HERMES_HOME:-$HOME/.hermes}/skills" ;;
    esac
  fi
}

has_tool() {  # 이 컴퓨터에 그 도구가 깔려 있나 (all에서만 쓴다)
  case "$1" in
    claude) [ -d "$HOME/.claude" ] ;;
    codex) [ -d "${CODEX_HOME:-$HOME/.codex}" ] ;;
    antigravity) [ -d "$HOME/.gemini/config" ] || [ -d "$HOME/.gemini/antigravity" ] ;;
    hermes) [ -d "${HERMES_HOME:-$HOME/.hermes}" ] ;;
  esac
}

call_hint() {  # 도구별로 이름으로 부르는 법
  case "$1" in
    codex) echo "\$$NAME" ;;
    *) echo "/$NAME" ;;
  esac
}

installed_version() {  # $1 = 설치된 스킬 폴더
  [ -f "$1/SKILL.md" ] && sed -n 's/^  version: "\(.*\)"$/\1/p' "$1/SKILL.md" | head -1 || true
}

stage() {  # 설치할 파일만 임시 폴더에 모은다
  local t; t="$(mktemp -d)"
  cp "$ROOT/SKILL.md" "$ROOT/LICENSE" "$t/"
  cp -R "$ROOT/references" "$t/references"
  find "$t" -name .DS_Store -delete
  echo "$t"
}

rules_dir() { if [ "$SCOPE" = "--project" ]; then echo "."; else echo "${CODEX_HOME:-$HOME/.codex}"; fi; }

rules_file() {  # Codex가 읽는 규칙 파일. AGENTS.override.md에 내용이 있으면 Codex는 AGENTS.md 대신 그것만 읽는다
  local dir; dir="$(rules_dir)"
  if grep -q '[^[:space:]]' "$dir/AGENTS.override.md" 2>/dev/null; then echo "$dir/AGENTS.override.md"; else echo "$dir/AGENTS.md"; fi
}

strip_rules() {  # 표준 입력에서 우리 안내와 바로 앞 빈 줄 하나를 뺀다
  awk -v b="$RULES_BEGIN" -v e="$RULES_END" '
    index($0,b)==1 { skip=1; held=0 }
    skip { if (index($0,e)==1) skip=0; next }
    { if (held) print ""; held=0; if ($0=="") held=1; else print }
    END { if (held) print "" }'
}

drop_rules() { local n; for n in AGENTS.md AGENTS.override.md; do write_rules off "$(rules_dir)/$n"; done; }

write_rules() {  # $1 = on이면 안내를 넣거나 새것으로 바꾸고, off면 뺀다. $2 = 규칙 파일
  local f="$2" tmp had="" b
  if [ -f "$f" ] && grep -qF "$RULES_BEGIN" "$f"; then had=1; fi
  if [ "$1" = off ] && [ -z "$had" ]; then return 0; fi
  if [ -n "$had" ] && ! grep -qF "$RULES_END" "$f"; then
    echo "  · $f 안의 growit-idea 안내에 끝 표시(growit-idea:end)가 없어서 건드리지 않았어요. 그 부분을 직접 지운 뒤 다시 설치해 주세요."; return 0
  fi
  tmp="$(mktemp)"
  if [ -f "$f" ]; then strip_rules < "$f" > "$tmp"; fi
  if [ "$1" = on ]; then
    if [ -s "$tmp" ]; then echo >> "$tmp"; fi
    cat "$RULES_SRC" >> "$tmp"
  fi
  if [ -f "$f" ]; then
    if cmp -s "$tmp" "$f"; then rm -f "$tmp"; return 0; fi
    b="$HOME/.growit-idea-backup/rules-$(date +%Y%m%d-%H%M%S)-$$"; mkdir -p "$b"; cp "$f" "$b/"
    echo "  · 고치기 전 규칙 파일을 백업했어요 → $b/$(basename "$f")"
  fi
  mkdir -p "$(dirname "$f")"
  if [ -s "$tmp" ]; then cat "$tmp" > "$f"; else rm -f "$f"; fi  # cat으로 써야 링크로 연결된 규칙 파일이 끊어지지 않는다
  rm -f "$tmp"
  if [ "$1" = on ]; then echo "  · 말로 불러도 시작되도록 Codex 규칙 파일에 안내를 넣었어요: $f (빼려면 --no-rules)"
  else echo "  · Codex 규칙 파일에서 안내를 뺐어요: $f"; fi
}

install_one() {
  copy_skill "$1"
  if [ "$1" = codex ]; then
    if [ -n "$RULES" ]; then write_rules on "$(rules_file)"; else drop_rules; fi
  fi
}

copy_skill() {  # $1 = 도구
  local tool="$1" d t
  d="$(dest "$tool")/$NAME"
  t="$(stage)"
  if [ -e "$d" ] || [ -L "$d" ]; then
    if [ ! -L "$d" ] && diff -rq "$t" "$d" >/dev/null 2>&1; then
      rm -rf "$t"; echo "- $tool: 이미 같은 내용이 설치돼 있어요 ($d)"; return 0
    fi
    local b; b="$HOME/.growit-idea-backup/$(date +%Y%m%d-%H%M%S)-$$/$tool"
    mkdir -p "$b"; cp -RL "$d" "$b/$NAME"
    echo "  · 전에 설치된 것이 지금 것과 달라 백업했어요 → $b"
    rm -rf "$d"
  fi
  mkdir -p "$(dirname "$d")"
  mv "$t" "$d"; chmod -R u+rwX,go+rX "$d"
  echo "- $tool: $d 에 v$VERSION 설치. 이름으로 부를 때: $(call_hint "$tool")"
  if [ "$tool" = hermes ]; then
    echo "  · Hermes가 뒤에서 계속 켜져 있으면(텔레그램 연결 등) 창만 껐다 켜서는 새 스킬을 모를 수 있어요. 하던 일이 없을 때 'hermes gateway restart'를 한 번 실행해 주세요."
  fi
  if [ "$SCOPE" = "--project" ] && [ "$tool" != "claude" ]; then
    echo "  · 이 폴더는 Codex·Antigravity·Hermes가 함께 읽어요."
    echo "  · Hermes는 프로젝트 폴더의 스킬을 바로 읽지 않아요. 쓰려면 이 폴더에서 'hermes skills trust'를 한 번 실행해 주세요."
  fi
}

uninstall_one() {
  local d; d="$(dest "$1")/$NAME"
  if [ -e "$d" ] || [ -L "$d" ]; then rm -rf "$d"; echo "- $1: 지웠어요 ($d)"; else echo "- $1: 설치돼 있지 않아요"; fi
  if [ "$1" = codex ]; then drop_rules; fi
}

each_tool() {  # $1 = 할 일, $2 = 도구 또는 all
  local fn="$1" which="$2" t seen="" d
  case "$which" in
    all)
      for t in $TOOLS; do
        if [ "$SCOPE" != "--project" ] && ! has_tool "$t"; then echo "- $t: 이 컴퓨터에 없어서 건너뜀"; continue; fi
        d="$(dest "$t")"
        case " $seen " in *" $d "*) continue ;; esac  # 프로젝트 설치는 세 도구가 같은 폴더를 쓴다
        seen="$seen $d"; "$fn" "$t"
      done ;;
    claude|codex|antigravity|hermes) "$fn" "$which" ;;
    *) usage ;;
  esac
}

show_version() {
  echo "이 폴더: v$VERSION"
  local t d v
  for t in $TOOLS; do
    d="$(dest "$t")/$NAME"; v="$(installed_version "$d")"
    [ -n "$v" ] && echo "- $t: v$v ($d)$([ "$v" != "$VERSION" ] && echo ' → 다시 설치 필요')" || echo "- $t: 설치 안 됨"
  done
  d="$(rules_file)"
  if grep -qF "$RULES_BEGIN" "$d" 2>/dev/null; then echo "- Codex 규칙 파일의 안내: 있음 ($d)"; else echo "- Codex 규칙 파일의 안내: 없음 (말로 부르면 시작되지 않을 수 있어요)"; fi
}

usage() { sed -n '2,7p' "$0" | sed 's/^# \{0,1\}//'; exit 1; }

case "$CMD" in
  claude|codex|antigravity|hermes|all) each_tool install_one "$CMD" ;;
  uninstall) [ -n "$ARG" ] || usage; each_tool uninstall_one "$ARG"; exit 0 ;;
  --version|version) show_version; exit 0 ;;
  *) usage ;;
esac
echo "끝났어요(v$VERSION). 쓰던 도구를 껐다가 다시 켜면 스킬이 보여요."
