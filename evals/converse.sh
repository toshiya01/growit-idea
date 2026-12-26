#!/usr/bin/env bash
# 실제 도구와 한 마디씩 주고받는 시험 도구. 스킬을 설치한 도구에 사용자 말을 보내고 답을 받아 적는다.
#   evals/converse.sh <claude|codex|antigravity|hermes> <결과 폴더> "<사용자 말>"
# 같은 결과 폴더로 다시 부르면 같은 대화를 이어 간다. 사용자 역할(사람이나 다른 AI)은 답을 읽고 다음 말을 정해 다시 부른다.
# 환경 변수 (첫 호출 때만 본다):
#   WITH=solo  (기본) 결과 폴더 안의 프로젝트에만 growit-idea를 넣고, 이 컴퓨터의 다른 스킬·설정이 섞이지 않게 돌린다. claude, codex, hermes만 된다.
#   WITH=vibe  solo에 Growit Vibe Skills(VIBE_REPO, 기본 ~/projects/growit-vibe-skills)와 그쪽 규칙 "새 앱은 질문부터"를 함께 넣는다.
#   WITH=home  이 컴퓨터에 설치된 그대로 돌린다. antigravity는 늘 이렇게 돈다(따로 떼어 돌릴 방법을 확인하지 못함).
#              hermes는 이 컴퓨터의 말투 설정(SOUL.md)과 스킬을 시험용 홈에 복사해서 돌린다(hermes-home.sh).
#   SEED=<파일>   이 파일을 IDEA.md로 넣고 시작한다(다시 온 시나리오).
#   PLANNED=1     빈 PLAN.md를 넣고 시작한다(T5).
#   SEARCH=1      인터넷 검색을 허락하고 돌린다(claude, hermes, antigravity). 없으면 이 도구들에서는 검색이 막힌다. 부를 때마다 본다.
#   MODEL=<이름>  도구에 넘길 모델. 없으면 사용량이 적은 모델(claude: haiku, codex: gpt-6-luna, hermes: claude-haiku-5-5,
#                 antigravity: gemini-helium-low). MODEL=default면 모든 도구가 자기 기본값을 쓴다.
# 남는 것: <결과 폴더>/transcript.md(대화), raw/(도구가 낸 기록), skills.txt(턴마다 읽은 스킬), app/(도구가 일한 폴더)
# 주의: home으로 돌리면 그 도구의 대화 목록에 시험 대화가 남는다. hermes는 시험용 홈에서 돌므로 남지 않는다.
# hermes는 사람이 쓰는 것과 같은 조건이 되도록 tmux 안의 진짜 대화창으로 돌린다(까닭은 hermes-tty.py).
set -euo pipefail
TOOL="${1:?도구}"; OUT="${2:?결과 폴더}"; MSG="${3:?사용자 말}"
REPO="$(cd "$(dirname "$0")/.." && pwd)"
VIBE_REPO="${VIBE_REPO:-$HOME/projects/growit-vibe-skills}"
WITH="${WITH:-solo}"
case "$TOOL" in antigravity) WITH=home ;; hermes) [ "$WITH" = home ] || WITH=solo ;; claude|codex) ;; *) echo "모르는 도구: $TOOL"; exit 1 ;; esac
REAL_HOME="$HOME"

mkdir -p "$OUT"; OUT="$(cd "$OUT" && pwd)"; APP="$OUT/app"; T="$OUT/transcript.md"
if [ ! -d "$APP" ]; then  # 첫 호출: 일할 폴더를 만든다
  mkdir -p "$APP" "$OUT/raw"; : > "$T"; : > "$OUT/skills.txt"; echo "$WITH" > "$OUT/with"
  [ -n "${SEED:-}" ] && cp "$SEED" "$APP/IDEA.md"
  [ -n "${PLANNED:-}" ] && printf '# 작업 목록\n\n- [ ] 1. 첫 화면 만들기\n' > "$APP/PLAN.md"
  (cd "$APP" && git init -q 2>/dev/null || true)
  # home에 Codex 안내(rules/codex.md)가 아직 설치돼 있지 않으면 시험 폴더의 AGENTS.md에 넣어 같은 조건을 만든다
  if [ "$WITH" = "home" ] && [ "$TOOL" = "codex" ] && ! grep -qs "growit-idea:start" "${CODEX_HOME:-$REAL_HOME/.codex}/AGENTS.md"; then
    cp "$REPO/rules/codex.md" "$APP/AGENTS.md"
  fi
  # 설치된 것이 이 저장소의 것과 다르면 시험 폴더에 지금 것을 넣는다(옛 버전을 시험하지 않도록)
  if [ "$TOOL" = "antigravity" ] && ! cmp -s "$REPO/SKILL.md" "$REAL_HOME/.gemini/config/skills/growit-idea/SKILL.md"; then
    (cd "$APP" && "$REPO/install.sh" antigravity --project >/dev/null)
  fi
  if [ "$TOOL" = "hermes" ]; then "$REPO/evals/hermes-home.sh" make "$WITH" > "$OUT/hermes-home"
  elif [ "$WITH" != "home" ]; then
    (cd "$APP" && "$REPO/install.sh" "$TOOL" --project >/dev/null)
    sk=".agents/skills"; [ "$TOOL" = "claude" ] && sk=".claude/skills"
    if [ "$WITH" = "vibe" ]; then
      for s in "$VIBE_REPO"/skills/*/; do cp -R "$s" "$APP/$sk/$(basename "$s")"; done
    fi
    if [ "$TOOL" = "codex" ]; then  # 로그인 정보만 든 빈 홈 폴더
      mkdir -p "$OUT/home/.codex"; cp "$REAL_HOME/.codex/auth.json" "$OUT/home/.codex/"
      printf '[user]\n\tname = 시험\n\temail = test@example.com\n' > "$OUT/home/.gitconfig"
      [ "$WITH" = "vibe" ] && cp "$VIBE_REPO/rules/new-app-ask-first.md" "$OUT/home/.codex/AGENTS.md"
    else
      [ "$WITH" = "vibe" ] && cp "$VIBE_REPO/rules/new-app-ask-first.md" "$OUT/CLAUDE.md"
    fi
  fi
fi
WITH="$(cat "$OUT/with")"
N="$(( $(grep -c '^## 사용자' "$T" || true) + 1 ))"; RAW="$OUT/raw/$(printf '%02d' "$N").jsonl"
SID="$(cat "$OUT/session" 2>/dev/null || true)"
if [ -z "${MODEL:-}" ]; then case "$TOOL" in claude) MODEL=haiku ;; codex) MODEL=gpt-6-luna ;; hermes) MODEL=claude-haiku-5-5 ;; antigravity) MODEL=gemini-helium-low ;; esac; fi
MODEL_ARG=(); [ "$MODEL" = default ] || MODEL_ARG=(--model "$MODEL")
echo "$MODEL" > "$OUT/model"
cd "$APP"

case "$TOOL" in
  claude)
    iso=(); [ "$WITH" != "home" ] && iso=(--setting-sources project,local --strict-mcp-config --no-chrome)
    res=(); [ -n "$SID" ] && res=(--resume "$SID")
    # 한 번 묻고 끝나는 실행 방식에서는 고르기 창을 띄울 수 없어 그 도구를 끈다(스킬은 번호 목록으로 묻게 된다)
    command claude -p "$MSG" --output-format stream-json --verbose --permission-mode acceptEdits \
      --disallowedTools AskUserQuestion ${SEARCH:+--allowedTools WebSearch WebFetch} ${iso[@]+"${iso[@]}"} ${res[@]+"${res[@]}"} ${MODEL_ARG[@]+"${MODEL_ARG[@]}"} \
      < /dev/null > "$RAW" 2> "$RAW.err" || true ;;
  codex)
    # 로그인한 계정에 연결된 앱(메일, 연락처 등)을 쓰지 못하게 막는다. 홈 폴더를 비워도 계정을 따라 연결되어, 시험 대화가 실제 연락처를 찾은 적이 있다
    h="$REAL_HOME"; [ "$WITH" != "home" ] && h="$OUT/home"
    if [ -z "$SID" ]; then
      env -u CODEX_HOME HOME="$h" command codex exec --json --disable apps --disable plugins -s workspace-write ${MODEL_ARG[@]+"${MODEL_ARG[@]}"} \
        -o "$OUT/last.txt" "$MSG" < /dev/null > "$RAW" 2> "$RAW.err" || true
    else
      env -u CODEX_HOME HOME="$h" command codex exec resume --json --disable apps --disable plugins -c sandbox_mode='"workspace-write"' ${MODEL_ARG[@]+"${MODEL_ARG[@]}"} \
        -o "$OUT/last.txt" "$SID" "$MSG" < /dev/null > "$RAW" 2> "$RAW.err" || true
    fi ;;
  antigravity)
    agy="$(command -v agy || echo "$REAL_HOME/.gemini/bin/agy")"
    res=(); [ -n "$SID" ] && res=(--conversation "$SID")
    # 이 실행에만, 시험 폴더 안의 읽기·쓰기와 목록 보기를 허락한다(허락 창을 띄울 수 없어서). 다른 설정은 바뀌지 않는다
    real="$(pwd -P)"; allow="\"write_file($real)\",\"read_file($real)\",\"command(ls)\""
    [ -n "${SEARCH:-}" ] && allow="$allow,\"search_web(*)\",\"read_url(*)\""
    "$agy" -p "$MSG" --settings "{\"permissions\":{\"allow\":[$allow]}}" --output-format stream-json --print-timeout 300s \
      ${res[@]+"${res[@]}"} ${MODEL_ARG[@]+"${MODEL_ARG[@]}"} < /dev/null > "$RAW" 2> "$RAW.err" || true ;;
  hermes)
    HERMES_TOOLSETS="skills,file${SEARCH:+,web}" python3 "$REPO/evals/hermes-tty.py" "$(cat "$OUT/hermes-home")" "$APP" "$SID" "$MSG" \
      ${MODEL_ARG[@]+"${MODEL_ARG[@]}"} > "$RAW" 2> "$RAW.err" || true ;;
esac

python3 - "$TOOL" "$RAW" "$OUT" "$N" <<'PY'
import json, re, sys
tool, raw, out, n = sys.argv[1:5]
reply, sid, skills = "", "", []
def add(s):
    if s and s not in skills: skills.append(s)
def scan(text):  # 스킬 글을 읽은 흔적
    for m in re.finditer(r"skills/(?:[\w.-]+/)*?([\w-]+)/SKILL\.md", text): add(m.group(1))
said = []
failed = ""  # 도구가 답을 못 낸 까닭(사용 한도 등). "스킬을 안 읽음"과 섞이면 안 된다
for line in open(raw, encoding="utf-8", errors="replace"):
    line = line.strip()
    if not line.startswith("{"): continue
    try: o = json.loads(line)
    except ValueError: continue
    if tool == "claude":
        sid = o.get("session_id") or sid
        if o.get("type") == "assistant":
            for c in o["message"].get("content", []):
                if c.get("type") == "tool_use":
                    if c["name"] == "Skill": add(c["input"].get("skill", ""))
                    else: scan(json.dumps(c["input"], ensure_ascii=False))
        if o.get("type") == "result": reply = o.get("result") or reply
    elif tool == "codex":
        if o.get("type") == "thread.started": sid = o["thread_id"]
        if o.get("type") == "turn.failed": failed = (o.get("error") or {}).get("message", "까닭 모름")
        it = o.get("item") or {}
        if it.get("type") == "command_execution": scan(it.get("command", ""))
        if o.get("type") == "item.completed" and it.get("type") == "agent_message" and it.get("text"): said.append(it["text"])
    elif tool == "antigravity":
        sid = o.get("conversation_id") or (o.get("result") or {}).get("conversation_id") or sid
        su = o.get("step_update") or {}
        if su.get("step_type") == "tool": scan(json.dumps(su.get("tool_info", {}), ensure_ascii=False))
        if o.get("event") == "result": reply = o["result"].get("response", reply)
    elif tool == "hermes":
        if o.get("type") == "tool_use" and o.get("name") == "skill_view": add(o["input"].get("name", ""))
        if o.get("type") == "said": said.append(o["text"])
        if o.get("type") == "result": said.append(o.get("text", "")); sid = o.get("session_id") or sid
if tool == "hermes" and said:
    reply = "\n\n".join([f"(중간에 한 말 {i})\n{x.strip()}" for i, x in enumerate(said[:-1], 1)] + (["(마지막 말)"] if len(said) > 1 else []) + [said[-1].strip()])
if tool == "codex":
    # Codex는 한 턴에 여러 번 말한다. 사용자는 전부 보므로 기록에도 전부 남긴다.
    try: last = open(out + "/last.txt", encoding="utf-8").read().strip()
    except OSError: last = ""
    if last and last not in [x.strip() for x in said]: said.append(last)
    if len(said) > 1:
        reply = "\n\n".join(f"(중간에 한 말 {i})\n{x.strip()}" for i, x in enumerate(said[:-1], 1)) + "\n\n(마지막 말)\n" + said[-1].strip()
    elif said: reply = said[0]
if not reply.strip() and not failed: failed = "답이 없음"
if failed:
    with open(out + "/skills.txt", "a", encoding="utf-8") as f: f.write(f"{n}\t실패: {failed[:80]}\n")
    print(f"(실패: {failed} — raw 폴더의 기록을 확인. 대화에는 적지 않았으니 같은 말로 다시 부르면 된다)")
    sys.exit(3)
if sid: open(out + "/session", "w").write(sid)
names = ", ".join(skills) if skills else "없음"
with open(out + "/skills.txt", "a", encoding="utf-8") as f: f.write(f"{n}\t{names}\n")
with open(out + "/reply.txt", "w", encoding="utf-8") as f: f.write(reply)
print(reply.strip())
print(f"\n[이번 턴에 읽은 스킬: {names}]")
PY
{ printf '\n## 사용자\n%s\n\n## AI\n' "$MSG"; cat "$OUT/reply.txt"; printf '\n'; } >> "$T"
files="$(find "$APP" -type f -not -path '*/.git/*' -not -path '*/.agents/*' -not -path '*/.claude/*' | sed "s|^$APP/||" | sort | tr '\n' ' ')"
echo "[폴더에 있는 파일: ${files:-없음}]"
