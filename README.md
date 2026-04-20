# cli-theme-kit

Windows Terminal + Claude Code를 한 테마로 동시에 꾸미기 위한 설치 키트.
팔레트, ASCII 배너, 인사말, slash command, output style을 테마 하나에 모아
`install.sh --theme=<name>` 한 줄로 적용·해제·교체한다.

샘플 테마 2개(`default-dark`, `neon-sakura`) 포함. 직접 테마를 만들고 싶으면
[`docs/THEMING.md`](docs/THEMING.md)의 튜토리얼 참고.

## 요구사항

- Windows 11 + [Windows Terminal](https://aka.ms/terminal)
- Git Bash (Git for Windows 포함)
- [`jq`](https://jqlang.github.io/jq/) — `choco install jq` / `scoop install jq` / `winget install jqlang.jq`
- PowerShell (Windows 기본 포함)
- [Claude Code CLI](https://docs.claude.com/en/docs/claude-code) (설치 후 1회 이상 실행해 `~/.claude/`가 생성된 상태)

## 설치

```bash
git clone https://github.com/<your-account>/cli-theme-kit.git
cd cli-theme-kit
bash install.sh --theme=default-dark
```

`--theme` 생략 시 대화형 메뉴에서 선택.

```bash
bash install.sh            # 번호로 테마 선택
bash install.sh --list     # 테마 목록만 출력
bash install.sh --help     # 사용법
```

설치 후:

- Windows Terminal 재시작
- Claude Code 새 세션 (`/config` → Output style → `<slug>`로 전환 가능)
- `/`<slug>` 슬래시 커맨드 사용 가능

## 적용 범위

`install.sh --theme=<slug>`는 다음을 갱신한다:

| 대상 | 위치 | 동작 |
|---|---|---|
| Windows Terminal 컬러 스킴 | `%LOCALAPPDATA%\Packages\Microsoft.WindowsTerminal_8wekyb3d8bbwe\LocalState\settings.json` | schemes 배열에 머지 (이름 충돌 시 덮어쓰기) |
| Terminal profiles.defaults | 위 동일 파일 | `colorScheme`, 폰트, acrylic, 배경 이미지 설정 |
| Claude output style | `~/.claude/output-styles/<slug>.md` | 복사 |
| Claude slash command | `~/.claude/commands/<slug>.md` | 템플릿 치환 후 복사 |
| Claude statusline | `~/.claude/settings.json`의 `statusLine.command` | 테마별 statusline.sh를 `~/.claude/cli-theme-kit/<slug>/`에 복사 후 절대 경로 주입 |

모든 파괴적 쓰기는 `.bak.<YYYYMMDD-HHMM>` 백업 선행. 멱등 — 재실행 시 중복 누적 없음.

## 내 테마 만들기

`themes/my-theme/` 디렉터리에 아래 6개 파일을 넣으면 끝:

```
themes/my-theme/
├── theme.json            # 매니페스트 (slug, palette, statusline 설정 등)
├── scheme.json           # Windows Terminal 컬러 스킴
├── banner.txt            # ASCII 배너 (ANSI 색 삽입 가능)
├── greetings.txt         # 줄 단위 인사 후보
├── slash-command.md      # /<slug> 슬래시 커맨드 템플릿
├── output-style.md       # Claude output style 본문
└── background.placeholder.md   # 배경 이미지 사용법 안내
```

치환 변수(`{{BANNER_PATH}}`, `{{GREETINGS_PATH}}`, `{{THEME_SLUG}}`, `{{THEME_NAME}}`)와
필드 스키마, 10분 튜토리얼, 검증 체크리스트는 [`docs/THEMING.md`](docs/THEMING.md) 참고.

샘플 테마 2개(`themes/default-dark`, `themes/neon-sakura`)를 가장 가까운 참조로 복사해
시작하면 빠르다.

## 테마 전환 / 제거

전환: 새 테마로 `install.sh --theme=<other-slug>` 재실행. Windows Terminal은
양쪽 스킴이 모두 남고, Claude statusline은 최신 테마로 교체된다. 기존 slash
command / output style 파일은 그대로 유지되므로 `/config`에서 자유롭게 전환
가능.

제거: 수동이다. `~/.claude/commands/<slug>.md`, `~/.claude/output-styles/<slug>.md`,
`~/.claude/cli-theme-kit/<slug>/` 삭제 + `~/.claude/settings.json`의
`statusLine` 키 제거 + Windows Terminal settings.json의 해당 스킴 엔트리
제거. 향후 `uninstall.sh` 추가 예정.

## 라이선스

- 코드 및 구조: MIT (`LICENSE` 참조)
- 테마 에셋(배너, 팔레트, 텍스트): 각 테마 저자 책임. 자세한 내용은
  [`THEME_LICENSE_NOTES.md`](THEME_LICENSE_NOTES.md) 참조.

## 향후 과제

- `curl | bash` 원격 설치 원라이너 (v2)
- `uninstall.sh` — 깔끔한 테마 제거
- `bash validate-theme.sh themes/<slug>` — 테마 구조 검증 CLI
- macOS Terminal / iTerm2 대응
