# cli-theme-kit

Windows Terminal + Claude Code를 한 테마로 동시에 꾸미기 위한 설치 키트.
팔레트, ASCII 배너, 인사말, slash command, output style을 테마 하나에 모아
`install.sh --theme=<slug>` 한 줄로 적용·해제·교체한다.

## 3단계로 시작

1. 이 저장소를 로컬에 준비한다 — GitHub에서 **"Code → Download ZIP"** 후 압축 해제, 또는 `git clone https://github.com/daisyhyun/cli-theme-prev.git`.
2. 워크스페이스 루트의 **`apply.bat`을 더블클릭** (또는 Git Bash에서 `bash install.sh`).
3. 메뉴에서 `n) Create new theme` 선택 → 이미지 경로 붙여넣기 → 끝.

끝나면 Windows Terminal을 완전히 재시작하고, Claude Code 새 세션에서 `/config`
→ Output styles에서 새로 만든 slug 선택 → `/<slug>` 입력으로 확인.

## 대안: 이미지 하나만 들고 가는 법

scaffold 메뉴를 거치지 않고 폴더만 만들어 넣어도 된다.

```bash
mkdir themes/my-char
cp ~/Pictures/my-char.png themes/my-char/background.png
bash install.sh --theme=my-char
```

테마에 필요한 나머지 파일(theme.json, scheme.json, 배너 등)은 install.sh가
기본값으로 자동 생성한다. 생성 로그에 `auto-generated: ...` 줄이 뜬다.
이미 만들어둔 파일은 절대 덮어쓰지 않는다.

## 요구사항

- **[Git for Windows](https://git-scm.com/)** — `apply.bat`이 Git Bash를 자동
  탐색한다. Git Bash에서 직접 `bash install.sh`를 돌려도 된다.
- Windows 11 + [Windows Terminal](https://aka.ms/terminal)
- [`jq`](https://jqlang.github.io/jq/) — `choco install jq` / `scoop install jq` / `winget install jqlang.jq`
- PowerShell (Windows 기본 포함)
- [Claude Code CLI](https://docs.claude.com/en/docs/claude-code) (설치 후 1회 이상 실행해 `~/.claude/`가 생성된 상태)
- (선택) [`figlet`](http://www.figlet.org/) — 없으면 박스 배너로 자동 폴백

## 샘플 테마 바로 써보기

scaffold 없이 그냥 내장 샘플을 깔아보고 싶다면:

```bash
bash install.sh --theme=default-dark     # 차분한 slate/teal
bash install.sh --theme=neon-sakura      # 핑크 네온 데모
bash install.sh --list                   # 사용 가능한 테마 목록
bash install.sh                          # 대화형 선택
bash install.sh --help                   # 사용법
```

## 팔레트 프리셋 카탈로그

`--scaffold=<slug> --palette=<preset>`에 쓸 수 있는 내장 팔레트 5종:

| 프리셋 | 분위기 | `accentPrimary` |
|---|---|---|
| `teal-cyber` | 사이버펑크 틸/시안 | `#39C5BB` |
| `pink-neon` | 분홍 네온, 따뜻한 팝 | `#FF5DA2` |
| `green-matrix` | 매트릭스 그린, 클래식 터미널 | `#33FF66` |
| `purple-synth` | 신스웨이브 퍼플, 레트로 80s | `#A57BFF` |
| `mono-classic` | 저채도 회색 모노, 색약 친화 | `#A0A4A8` |

원본 JSON: `themes/_presets/<preset>.json`. 새 프리셋을 추가하고 싶으면 파일을
하나 더 떨어뜨리기만 하면 `install.sh --help`의 목록에도 자동 등장한다.

## 고급: CLI 플래그로 한 방에

인터랙티브 메뉴 대신 4줄로 끝내고 싶다면:

```bash
git clone https://github.com/daisyhyun/cli-theme-prev.git cli-theme-kit
cd cli-theme-kit
bash install.sh --scaffold=my-char --name="My Char" --palette=teal-cyber
bash install.sh --theme=my-char
```

이미지까지 걸려면 `--image=~/Pictures/my-char.png`, 인사말은
`--greetings="안녕;또 왔네"` 또는 파일 경로를 추가.

## `--scaffold` 플래그 레퍼런스

```
bash install.sh --scaffold=<slug>               # slug: kebab-case 필수
                [--name="Display Name"]         # 생략 시 slug에서 Title Case 추론
                [--palette=<preset>]            # 기본 teal-cyber
                [--image=<path>]                # jpg/jpeg/png/webp/gif/bmp/tif/tiff
                [--greetings=<file|inline>]     # 파일 경로 또는 ";" 구분 인라인
                [--force]                       # 기존 themes/<slug>/ 덮어쓰기
```

생성 결과 (`themes/<slug>/`):

```
theme.json    scheme.json    banner.txt
greetings.txt slash-command.md  output-style.md
background.placeholder.md  (+ 선택적으로 background.<ext>)
```

- 슬러그는 `^[a-z0-9][a-z0-9-]*$` 검증.
- 동일 슬러그 폴더가 이미 존재하고 `--force`가 없으면 에러 종료.
- 배너는 `figlet`이 PATH에 있으면 ASCII 아트, 없으면 박스형 폴백 + 프리셋의
  `accentPrimary` 24bit ANSI 색을 씌운다.
- 내부 리소스 디렉터리(`themes/_presets/`, `themes/_template/`)는 `--list`
  출력에서 자동 제외된다.

## 설치 후 활성화 (3단계)

설치 스크립트가 파일은 배치했지만, 실제로 테마를 "켜는" 것은 사용자 쪽에서
다음 3단계를 밟아야 한다:

1. **Windows Terminal을 완전히 종료하고 재시작** — WT는 실행 중 `settings.json`
   변경을 일부만 반영한다. 새 컬러 스킴과 배경 이미지를 확실히 보려면 모든
   탭을 닫고 다시 열어야 한다.
2. **Claude Code 새 세션 시작** → 프롬프트에서 `/config` 실행 → **Output
   styles** 메뉴에서 `<slug>` 선택.
3. **슬래시 커맨드 동작 확인** — 같은 Claude 세션에서 `/<slug>` 입력.
   배너 ASCII와 인사말 한 줄이 뜨면 정상.

**팁**: statusline은 재설치 없이도 `themes/<slug>/theme.json`의 `palette` /
`statusline` 블록만 고치면 즉시 반영된다 (런타임 로드). 다른 테마 자산(배너,
인사말, 커맨드 템플릿)을 바꾸려면 `bash install.sh --theme=<slug>` 재실행.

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

## 고급 커스터마이징

scaffold 결과를 기반으로 수작업 튜닝하는 경우, 또는 프리셋·템플릿을 새로
만드는 경우의 필드 스키마·치환 변수·10분 튜토리얼·검증 체크리스트는
[`docs/THEMING.md`](docs/THEMING.md) 참고.

## 이미지 저작권 주의

배경 이미지·캐릭터 리소스를 테마에 넣어 배포하려면 반드시
[`THEME_LICENSE_NOTES.md`](THEME_LICENSE_NOTES.md)를 먼저 읽을 것. 개인용 로컬
설정은 자유, 재배포는 주의.

## 테마 전환 / 제거

전환: 새 테마로 `install.sh --theme=<other-slug>` 재실행. Windows Terminal은
양쪽 스킴이 모두 남고, Claude statusline은 최신 테마로 교체된다. 기존 slash
command / output style 파일은 그대로 유지되므로 `/config`에서 자유롭게 전환
가능.

### Uninstall (수동)

`uninstall.sh`는 v1 범위 밖. 아래 단계를 수동으로 수행한다.

**1) 테마 파일 삭제**

```bash
slug="my-char"
rm -f "$HOME/.claude/commands/$slug.md"
rm -f "$HOME/.claude/output-styles/$slug.md"
rm -rf "$HOME/.claude/cli-theme-kit/$slug"
```

**2) `~/.claude/settings.json`의 `statusLine` 복원**

설치 시점에 매번 `~/.claude/settings.json.bak.<YYYYMMDD-HHMM>` 백업이 생성된다.
설치 전 상태로 되돌리려면 원하는 시점 백업으로 덮어쓴다.

```bash
# 가장 최근 백업 확인
ls -1t ~/.claude/settings.json.bak.* | head -5

# 원하는 백업으로 복원 (예: 가장 최근)
latest="$(ls -1t ~/.claude/settings.json.bak.* | head -1)"
cp "$latest" ~/.claude/settings.json
```

또는 단순히 `statusLine` 키만 제거:

```bash
jq 'del(.statusLine)' ~/.claude/settings.json > /tmp/s.json \
  && mv /tmp/s.json ~/.claude/settings.json
```

**3) Windows Terminal 스킴 제거 / settings.json 복원**

같은 패턴으로 WT settings.json 백업이 있다:

```
%LOCALAPPDATA%\Packages\Microsoft.WindowsTerminal_8wekyb3d8bbwe\LocalState\settings.json.bak.<YYYYMMDD-HHMM>
```

이전 상태로 돌리려면 해당 `.bak.*` 중 하나를 `settings.json`으로 복사. 스킴
엔트리만 지우고 싶다면 위 JSON에서 `schemes[]` 중 해당 이름 엔트리를 수동
삭제하면 된다. Windows Terminal 재시작으로 반영.

**참고**: `~/.claude/cli-theme-kit/` 디렉터리 전체를 지워도 설치된 다른 테마를
같이 잃을 뿐, Claude Code 자체는 영향 없음.

## 라이선스

- 코드 및 구조: MIT (`LICENSE` 참조)
- 테마 에셋(배너, 팔레트, 텍스트): 각 테마 저자 책임. 자세한 내용은
  [`THEME_LICENSE_NOTES.md`](THEME_LICENSE_NOTES.md) 참조.

## 공개 배포 체크리스트 (fork/자작 배포 시)

이 키트를 본인 저장소로 배포할 때 한 번만 손대면 되는 자리들:

1. 이 저장소를 GitHub에 **fork** 하거나 새 repo로 push.
   - 예: `git remote add origin <YOUR-FORK-URL> && git push -u origin main`
2. `README.md` 내 모든 `<YOUR-FORK-URL>` 플레이스홀더를 실제 clone URL로 치환 — `grep -n '<YOUR-FORK-URL>' README.md` 결과 전부 교체.
   - 예: `git clone <YOUR-FORK-URL>`
3. [`LICENSE`](LICENSE)의 `Copyright (c) 2026 hyeon` 줄을 본인 이름/조직으로 교체하고, [`THEME_LICENSE_NOTES.md`](THEME_LICENSE_NOTES.md)의 라이선스 주의사항을 본인 배포 맥락에 맞게 검토.
4. (선택) 프로젝트 이름/스크린샷을 본인 스타일로 수정.

fork 없이 "GitHub Releases" 또는 "Code → Download ZIP"만으로도 모든 기능(메뉴 scaffold, permissive, apply.bat)이 동작한다.

## 향후 과제

- `curl | bash` 원격 설치 원라이너 (v2)
- `uninstall.sh` — 깔끔한 테마 제거
- `bash validate-theme.sh themes/<slug>` — 테마 구조 검증 CLI
- macOS Terminal / iTerm2 대응
