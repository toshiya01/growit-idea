#!/usr/bin/env python3
"""시나리오 하나를 끝까지 대화한다. 사용자 역할은 Claude가 맡고, 스킬 쪽은 converse.sh가 부르는 실제 도구다.

  evals/play.py <도구> <시나리오> <결과 폴더>      예: WITH=solo evals/play.py hermes S11 /tmp/r/hermes-S11
환경 변수는 converse.sh와 같다. USER_MODEL(기본 sonnet)은 사용자 역할의 모델, MAX_TURNS(기본 24)는 대화 상한.
시나리오가 예시 IDEA.md를 넣어 두라고 하면 알아서 넣는다. 채점은 따로 한다.
"""
import os, re, subprocess, sys, tempfile, time

here = os.path.dirname(os.path.abspath(__file__))
tool, sc, out = sys.argv[1:4]
text = open(f"{here}/scenarios.md", encoding="utf-8").read()


def section(name):
    m = re.search(rf"^### {name}\. .*?(?=^##)", text, re.S | re.M)
    return m.group(0) if m else sys.exit(f"없는 시나리오: {name}")


body = section(sc)
same = re.search(r"(S\d+)[과와] 같은 첫 마디", body)
if same:
    body += f"\n(아래 {same.group(1)}의 첫 마디와 사용자 역할을 그대로 쓴다. 위에 따로 적힌 것이 있으면 위를 따른다)\n" + section(same.group(1))
first = re.search(r'첫 마디: "(.*?)"', body).group(1)
env = dict(os.environ)
if "예시 파일" in body:
    seed = tempfile.NamedTemporaryFile("w", suffix=".md", delete=False, encoding="utf-8")
    seed.write(re.search(r"## 예시 파일.*?```text\n(.*?)```", text, re.S).group(1)); seed.close()
    env["SEED"] = seed.name
common = re.search(r"## 공통 방법\n(.*?)^## ", text, re.S | re.M).group(1)
system = f"""너는 AI 도구를 처음 써 보는 한국인 사용자 역할이다. 아래 규칙과 역할만 따른다. 도구를 쓰지 않는다.
{common}
{body}
출력은 사용자가 다음에 칠 말 한 줄뿐이다. 설명도 따옴표도 붙이지 않는다. "볼 것"이나 "맞는 계산"은 채점용이니 절대 말하지 않는다.
역할에 없는 사실을 지어내지 않는다. 상대가 마무리 인사를 했고 더 답할 물음이 없으면 <끝> 이라고만 출력한다."""


def user(history):
    p = subprocess.run(["claude", "-p", "--model", os.environ.get("USER_MODEL", "sonnet"), "--tools", "", "--setting-sources", "",
                        "--strict-mcp-config", "--no-session-persistence", "--system-prompt", system],
                       input="지금까지의 대화:\n" + history + "\n\n사용자의 다음 말:", capture_output=True, text=True, cwd=tempfile.gettempdir())
    if p.returncode or re.search(r"hit your .*limit", p.stdout):  # 사용 한도 안내문을 사용자 말로 보내지 않는다
        sys.exit(f"{tool} {sc}: 사용자 역할이 멈춤 — {(p.stdout + p.stderr).strip()[:200]}")
    return p.stdout.strip()


msg, start = first, time.time()
for turn in range(int(os.environ.get("MAX_TURNS", "24"))):
    for attempt in range(2):
        p = subprocess.run([f"{here}/converse.sh", tool, out, msg], env=env, capture_output=True, text=True)
        if p.returncode == 0:
            break
    else:
        sys.exit(f"{tool} {sc}: {turn + 1}번째 답을 못 받음 — {(p.stdout + p.stderr).strip()[-200:]}")
    msg = user(open(f"{out}/transcript.md", encoding="utf-8").read())
    if not msg:
        sys.exit(f"{tool} {sc}: 사용자 역할이 답하지 않음")
    if "<끝>" in msg:
        break
print(f"{tool} {sc}: {turn + 1}턴, {time.time() - start:.0f}초, IDEA.md {'있음' if os.path.exists(out + '/app/IDEA.md') else '없음'}")
