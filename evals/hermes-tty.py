#!/usr/bin/env python3
"""Hermes와 실제 대화창으로 한 마디 주고받는다. converse.sh가 부른다(tmux 필요).

왜 필요한가: `hermes chat -Q`나 터미널이 아닌 곳에서 부른 `-q`는 "한 번 묻고 끝나는 실행"이라, Hermes가 스킬 안내를
"모르는 지식이 있을 때만 읽어라"로 바꿔 넣는다. 사람이 쓰는 대화창에서는 "조금이라도 관련 있으면 반드시 읽어라"이다.
그래서 사람이 쓰는 것과 같은 조건으로 보려면 진짜 터미널에서 돌려야 한다.

  hermes-tty.py <HERMES_HOME> <일할 폴더> <이어 갈 대화 번호 또는 ""> <사용자 말> [더 넘길 옵션...]
표준 출력에는 converse.sh가 읽는 모양(한 줄에 JSON 하나)으로 읽은 스킬·쓴 도구와 마지막 답을 적는다.
"""
import json, os, shlex, sqlite3, subprocess, sys, time

home, app, sid, msg, *extra = sys.argv[1:]
home, app = os.path.realpath(home), os.path.realpath(app)
limit = float(os.environ.get("HERMES_WAIT", "300"))
tools = os.environ.get("HERMES_TOOLSETS", "skills,file")
db = os.path.join(home, "state.db")
name = f"g{os.getpid()}"
tmux = ["tmux", "-L", "growit-eval"]


def query(sql, *args):
    if not os.path.exists(db):
        return []
    try:
        con = sqlite3.connect(f"file:{db}?mode=ro", uri=True, timeout=5)
        try:
            return con.execute(sql, args).fetchall()
        finally:
            con.close()
    except sqlite3.OperationalError:  # 처음 켤 때 표가 아직 없거나 쓰는 중
        return []


def emit(**o):
    print(json.dumps(o, ensure_ascii=False), flush=True)


before = (query("select coalesce(max(id),0) from messages") or [(0,)])[0][0]
cmd = ["env", f"HERMES_HOME={home}", "hermes", "chat", "--cli", "-t", tools, "--in", app]
if sid:
    cmd += ["--resume", sid]
cmd += extra + ["-q", msg]
subprocess.run(tmux + ["new-session", "-d", "-s", name, "-x", "160", "-y", "50", "-c", app,
                       shlex.join(cmd) + "; sleep 5"], check=True)
reply, end = None, time.time() + limit
try:
    while time.time() < end and reply is None:
        time.sleep(0.5)
        rows = query("select m.id, m.role, m.content, m.tool_calls, m.session_id from messages m join sessions s "
                     "on s.id = m.session_id where m.id > ? and s.cwd = ? order by m.id", before, app)
        if rows and rows[-1][1] == "assistant" and not rows[-1][3] and (rows[-1][2] or "").strip():
            reply, sid = rows[-1][2], rows[-1][4]
        elif subprocess.run(tmux + ["has-session", "-t", name], capture_output=True).returncode:
            break
    screen = subprocess.run(tmux + ["capture-pane", "-pt", name], capture_output=True, text=True).stdout
    for _, role, content, calls, _ in rows:
        for c in json.loads(calls) if calls else []:
            f = c.get("function", c)
            try:
                args = json.loads(f.get("arguments") or "{}")
            except ValueError:
                args = {}
            emit(type="tool_use", name=f.get("name"), input=args)
        if role == "assistant" and calls and (content or "").strip():
            emit(type="said", text=content)
finally:
    time.sleep(1)
    subprocess.run(tmux + ["kill-session", "-t", name], capture_output=True)
if reply is None:
    sys.stderr.write("답을 못 받음. 마지막 화면:\n" + screen)
    sys.exit(3)
emit(type="result", text=reply, session_id=sid)
