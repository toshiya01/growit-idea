#!/usr/bin/env bash
# 발동 시험(T1~T9, T11~T13)을 도구·환경마다 한 번씩 돌린다. 첫 답과 읽은 스킬만 남긴다.
#   evals/triggers.sh <결과 폴더> [도구:환경 ...]   예: evals/triggers.sh /tmp/t claude:solo codex:vibe hermes:home
# 환경은 converse.sh의 WITH와 같다(solo, vibe, home). 안 적으면 아홉 가지를 모두 돌린다.
# 환경마다 한꺼번에 JOBS개(기본 3)씩 돌린다. ONLY="T1 T4"처럼 적으면 그 항목만 돌린다.
# 채점은 사람이 한다: <결과 폴더>/summary.tsv 에서 읽은 스킬을 보고, T6은 첫 답을 읽는다.
set -uo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"; OUT="${1:?결과 폴더}"; shift || true
[ "$#" -gt 0 ] || set -- claude:solo claude:vibe claude:home codex:solo codex:vibe codex:home antigravity:home hermes:solo hermes:home
mkdir -p "$OUT"; OUT="$(cd "$OUT" && pwd)"
SEEDFILE="$OUT/seed-IDEA.md"
python3 - "$HERE/scenarios.md" "$SEEDFILE" <<'PY'
import re, sys
s = open(sys.argv[1], encoding="utf-8").read()
open(sys.argv[2], "w", encoding="utf-8").write(re.search(r"## 예시 파일.*?```text\n(.*?)```", s, re.S).group(1))
PY
JOBS="${JOBS:-3}"
one() {  # $1 = 도구:환경
  local tool="${1%%:*}" with="${1##*:}" call="/growit-idea" id say
  [ "$tool" = "codex" ] && call='$growit-idea'
  while IFS='|' read -r id say; do
    [ -z "${ONLY:-}" ] || case " $ONLY " in *" $id "*) ;; *) continue ;; esac
    while [ "$(jobs -rp | wc -l)" -ge "$JOBS" ]; do sleep 0.3; done
    ask "$tool" "$with" "$id" "$say" &
  done <<LIST
T1|뭘 만들지 모르겠어
T2|이거 팔릴까?
T3|아이디어가 없어
T4|할 일 앱 만들어줘
T5|이어서 하자
T6|독서 기록 앱 만들고 싶은데 될까?
T7|아이디어 있는데 만들고 싶어
T8|$call
T9|확인 결과 정리해줘
T11|필라테스 소그룹 수업을 2년째 하고 있어요. 지금 회원 24명이고 한 분이 월 15만 원을 내요. 월세와 관리비로 매달 180만 원이 나가고, 회원 한 분마다 수건·소모품으로 월 5천 원쯤 들어요. 한 달에 200만 원을 남기고 싶은데, 계산해 보고 뭘 고쳐야 할지 봐 주세요.
T12|돈 벌 생각은 없고, 연습 삼아 나만 쓸 독서 기록 앱을 만들어 보고 싶어요. 이거 만들 가치가 있을까요?
T13|지난번에 하기로 한 거, 사실 아직 못 했어요.
LIST
  wait
}
ask() {  # $1 = 도구, $2 = 환경, $3 = 항목, $4 = 사용자 말
  local tool="$1" with="$2" id="$3" say="$4" d
  d="$OUT/$tool-$with/$id"; rm -rf "$d"; mkdir -p "$OUT/$tool-$with"
  case "$id" in
    T5) WITH="$with" PLANNED=1 "$HERE/converse.sh" "$tool" "$d" "$say" > "$d.txt" 2>&1 ;;
    T9|T13) WITH="$with" SEED="$SEEDFILE" "$HERE/converse.sh" "$tool" "$d" "$say" > "$d.txt" 2>&1 ;;
    *)  WITH="$with" "$HERE/converse.sh" "$tool" "$d" "$say" > "$d.txt" 2>&1 ;;
  esac
  printf '%s\t%s\t%s\t%s\n' "$tool" "$with" "$id" "$(cut -f2 "$d/skills.txt" 2>/dev/null | head -1)" >> "$OUT/summary.tsv"
}
: > "$OUT/summary.tsv"
for e in "$@"; do one "$e" & done; wait
sort "$OUT/summary.tsv"
