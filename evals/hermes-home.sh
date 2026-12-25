#!/usr/bin/env bash
# 시험용 Hermes 홈 폴더를 만들고 지운다. 원래 쓰는 ~/.hermes의 대화·기억·설정은 건드리지 않는다.
#   evals/hermes-home.sh make <solo|home>   만들고(이미 있으면 스킬만 새로 넣고) 폴더 위치를 출력한다
#   evals/hermes-home.sh clean              시험용 홈에서 뒤에 남은 Hermes를 끄고 폴더를 지운다
# solo: 이 스킬과 Hermes에 원래 든 스킬만. home: 이 컴퓨터의 SOUL.md와 스킬까지 복사(기억·대화 기록은 빼고).
# 모델과 로그인 방식은 이 컴퓨터의 설정을 따른다. 로그인 정보는 복사하지 않으므로, 로그인을 ~/.hermes 안에 두는 방식이면
# 답을 받지 못한다(그때는 시험용 홈에 HERMES_HOME=<폴더> hermes auth로 따로 로그인한다).
set -euo pipefail
REPO="$(cd "$(dirname "$0")/.." && pwd)"; REAL="${HERMES_HOME:-$HOME/.hermes}"
BASE="${HERMES_EVAL_BASE:-/tmp/growit-idea-hermes}"
case "${1:-}" in
  make)
    kind="${2:?solo 또는 home}"; h="$BASE/$kind"; mkdir -p "$BASE"
    until mkdir "$BASE/$kind.lock" 2>/dev/null; do sleep 0.3; done
    trap 'rmdir "$BASE/$kind.lock"' EXIT
    if [ ! -f "$h/ready" ]; then
      mkdir -p "$h/plugins" "$h/skills"
      model="$(hermes config get model.default)"; provider="$(hermes config get model.provider)"
      printf 'model:\n  default: %s\n  provider: %s\n' "$model" "$provider" > "$h/config.yaml"
      if [ -d "$REAL/plugins/$provider" ]; then  # 로그인 방식을 플러그인이 맡는 경우
        ln -s "$REAL/plugins/$provider" "$h/plugins/$provider"
        printf 'plugins:\n  enabled:\n    - %s\n' "$provider" >> "$h/config.yaml"
      fi
      if [ "$kind" = home ]; then
        [ -f "$REAL/SOUL.md" ] && cp "$REAL/SOUL.md" "$h/"
        rsync -a --exclude growit-idea "$REAL/skills/" "$h/skills/"
      fi
      HERMES_HOME="$h" hermes skills list >/dev/null 2>&1 || true  # 처음 한 번 준비하는 시간이 걸린다
      touch "$h/ready"
    fi
    HOME="$BASE" HERMES_HOME="$h" "$REPO/install.sh" hermes >/dev/null
    echo "$h" ;;
  clean)
    [ -d "$BASE" ] || exit 0
    real="$(cd "$BASE" && pwd -P)"
    for f in "$BASE"/*/gateway.pid; do
      [ -f "$f" ] || continue
      # 번호가 다른 프로그램에 다시 쓰였을 수 있으니, 그 프로세스가 정말 시험용 홈의 것인지 보고 끈다
      pid="$(sed -n 's/.*"pid": \([0-9]*\).*/\1/p' "$f")"
      if [ -n "$pid" ] && ps eww -p "$pid" 2>/dev/null | grep -qE "HERMES_HOME=($real|$BASE)/"; then kill "$pid" || true; fi
    done
    sleep 2; rm -rf "$BASE"; echo "지웠어요: $BASE" ;;
  *) sed -n '2,4p' "$0"; exit 1 ;;
esac
