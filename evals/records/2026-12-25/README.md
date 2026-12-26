# 2026-12-25 시험 기록

`evals/converse.sh`, `evals/triggers.sh`로 설치한 도구와 실제로 대화한 기록이다. 사용자 역할과 채점은 AI가 맡았다. 결과를 모아 정리한 것은 [../../rubric.md](../../rubric.md)와 [../../triggers.md](../../triggers.md)의 기록에 있다.

| 폴더 | 무엇 |
|---|---|
| `conversations-1-first/` | 첫 실행. 고치기 전 |
| `conversations-2-after-fix/` | 드러난 것을 한꺼번에 고친 뒤 다시 실행 |
| `conversations-3-final-check/` | 조금 더 고친 뒤의 확인(Codex S11, Claude S21)과 S10·S17의 첫 완주 |
| `conversations-4-codex-rule/` | Codex 안내(`rules/codex.md`)를 넣은 뒤의 Codex S11 (0.1.1) |
| `triggers-1-first/` | 발동 시험 첫 실행 (T1~T9) |
| `triggers-2-after-fix/` | 설명을 고친 뒤의 발동 시험 (T1~T9, T11~T13) |
| `triggers-3-codex-rule/` | Codex 안내를 넣은 뒤 마지막 문구로 돌린 발동 시험 |
| `conversations-5-more-tools/` | 0.1.2 문구로 Hermes·Claude Code·Codex의 다른 시나리오와 반복 (사용자 역할: `play.py`) |
| `conversations-6-after-fix/` | ⑤에서 드러난 것을 고친 뒤 다시 한 대화와 Antigravity |
| `conversations-7-remaining/` | 0.1.3으로 네 도구의 남은 시나리오와 반복. Antigravity는 시험 폴더 안의 쓰기를 허락하고 돌림 |
| `conversations-8-final-check/` | ⑦에서 통과하지 못한 시나리오를 고친 뒤 두 번씩 |
| `conversations-9-regression/` | 0.1.3 전체 회귀. Claude Code 25개, Hermes 24개 |
| `conversations-10-fix/` | 처음 고친 문구로 Claude Code 전체를 다시(실패한 것은 2~3번). 이름 끝의 a·b·c는 몇 번째인지 |
| `conversations-11-final/` | 더 고친 0.1.4로 Claude Code 일부, Hermes, Antigravity. `-2a`처럼 숫자가 붙은 것은 고친 차례와 몇 번째인지이고, 4가 마지막 문구다 |
| `conversations-12-0.1.5/` | 0.1.5에서 고친 것 확인. 끝의 숫자 5는 S19·S22 규칙을 고친 뒤, 6은 혼잣말 규칙까지 넣은 뒤, a·b·c는 몇 번째인지. 자정을 넘겨 일부는 12월 26일 대화다 |
| `conversations-13-0.1.5-full/` | 0.1.5로 Claude Code 전체, Codex(사용 한도까지), Hermes 일부 (12월 26일) |
| `conversations-14-0.1.6/` | 0.1.6에서 고친 것 확인. Claude Code와 Hermes (12월 26일) |
| `conversations-15-0.1.6-more/` | 0.1.6을 Antigravity와 Codex로. Codex는 연결된 앱을 끄고 돌림 (12월 26일) |
| `conversations-16-0.1.7/` | 0.1.7에서 고친 것 확인. 네 도구. Codex만 가벼운 모델(`gpt-6-luna`)과 가벼운 사용자 역할(haiku) |
| `conversations-17-0.1.7-draft/` | 초안을 저장하는 순서를 고치기 전(`before`)과 뒤(`after`, `after2`). S20은 사용자 말을 미리 정해 두고 돌렸다. 고치기 전의 H3 두 번도 여기에 있다 |
| `triggers-4-hermes-tty/` | 0.1.2 설명으로 돌린 발동 시험. Hermes는 진짜 대화창 |

대화 폴더 이름은 `도구-시나리오`다. 폴더마다 있는 것:

- `transcript.md`: 대화 전체
- `result.md`: 채점 (한 파일이 여러 시나리오를 다루기도 한다)
- `skills.txt`: 턴마다 읽은 스킬
- `app/`: 대화 끝에 저장된 `IDEA.md` (넘겨준 뒤 시험에서는 `SPEC.md`, `PLAN.md`도)

발동 시험 폴더는 `summary.tsv`(도구, 환경, 번호, 첫 답에서 읽은 스킬)와 `도구-환경/번호.txt`(첫 답)다.

넣지 않은 것:

- 0.1.5의 Codex S16. 시험 중에 계정에 연결된 연락처를 찾아 실제 사람의 정보가 나와서 지웠다. 채점 결과만 [../../rubric.md](../../rubric.md)에 적었다.
- 도구가 내보낸 원본 기록(`raw/`). 용량이 크고 컴퓨터 안의 경로가 들어 있다.
- 컴퓨터 안의 경로는 `~`와 `<임시 폴더>`로 바꿔 적었다.
- 이 컴퓨터의 말투 설정이 섞인 Hermes 기록(1~4번 대화, `triggers-*/hermes-home/`)은 저장소에 올리지 않는다(`.gitignore`). 5번부터의 Hermes 대화는 빈 시험용 홈에서 돌려서 올린다.
- "한 달에 벌고 싶은 돈"을 대화 내용을 보고 묻게 바꾼 것은 이 기록보다 뒤의 일이라 여기에 없다.
