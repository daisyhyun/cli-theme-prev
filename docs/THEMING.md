# 테마 작성 가이드

## Scaffold로 시작하기 (권장)

밑바닥부터 6개 파일을 손으로 쓸 필요 없이, `install.sh --scaffold`로 프리셋
기반 스켈레톤을 한 번에 뽑을 수 있다.

```bash
bash install.sh --scaffold=my-char --name="My Char" --palette=teal-cyber
```

결과:

```
themes/my-char/
├── theme.json                # 프리셋 팔레트 + slug/name 주입됨
├── scheme.json               # 프리셋 ANSI 16색 + name 주입됨
├── banner.txt                # figlet ASCII 또는 ANSI 색 박스 폴백
├── greetings.txt             # "Hello from My Char!" 또는 --greetings로 지정한 내용
├── slash-command.md          # _template 복사 ({{PATH}} 치환은 install 시점)
├── output-style.md           # _template 복사 ({{THEME_SLUG}}/{{THEME_NAME}} 치환은 install 시점)
└── background.placeholder.md # slug/이름 즉시 sed 치환됨
```

옵션:

| 플래그 | 설명 | 기본값 |
|---|---|---|
| `--scaffold=<slug>` | 테마 슬러그 (`^[a-z0-9][a-z0-9-]*$`) | 필수 |
| `--name="..."` | 표시 이름 | slug에서 Title Case 추론 |
| `--palette=<preset>` | `themes/_presets/*.json` 중 하나 | `teal-cyber` |
| `--image=<path>` | 배경 이미지 원본 경로 (jpg/jpeg/png/webp/gif/bmp/tif/tiff) | (없음) |
| `--greetings=<file\|inline>` | 파일 경로 또는 `;`-구분 인라인 | `"Hello from <NAME>!"` |
| `--force` | 기존 `themes/<slug>/` 덮어쓰기 | off |

생성 후 바로 설치:

```bash
bash install.sh --theme=my-char
```

프리셋 카탈로그는 README 참조, 또는 `ls themes/_presets/`.

## Scaffolded 테마 수동 편집

scaffold는 "출발점"일 뿐. 각 파일을 취향대로 수정한 뒤 `bash install.sh
--theme=<slug>`를 다시 돌리면 Claude Code 쪽 자산이 재생성된다. statusline은
`theme.json`을 런타임에 읽으므로 `palette`/`statusline` 블록만 고치면 재설치
없이 즉시 반영.

- `theme.json`의 `palette` 6색과 `statusline.leftLabel` → statusline 톤/라벨
- `scheme.json`의 21색 → Windows Terminal 컬러 스킴. `name`이 `theme.json.name`과
  다르면 WT는 `scheme.json.name`을 쓴다
- `banner.txt` → 맨 앞/뒤에 `\033[38;2;R;G;Bm` 및 `\033[0m`를 넣어 임의 색
  삽입 가능. `figlet -f <font>` 결과를 복사해서 넣어도 됨
- `greetings.txt` → 줄 하나가 인사 후보 하나. slash command가 랜덤 1줄 선택
- `output-style.md` → 프런트매터의 `name`은 슬러그, 본문은 Claude가 사용자와
  말할 때의 톤. `{{THEME_SLUG}}`/`{{THEME_NAME}}`/`{{BANNER_PATH}}`/`{{GREETINGS_PATH}}`
  플레이스홀더는 install 시 `claude/render-claude-assets.sh`가 치환한다

## 새 프리셋 기여하기

`themes/_presets/<name>.json` 파일 하나 떨어뜨리면 자동 감지된다. 기존
`teal-cyber.json`을 복사해서 hex만 바꾸는 게 가장 빠름. 구조:

```json
{
  "presetName": "Display Name",
  "tone": "한 줄 설명",
  "theme": { "palette": {...6키}, "statusline": {...}, "terminal": {...} },
  "scheme": { "background": ..., "foreground": ..., "cursorColor": ..., "selectionBackground": ...,
              "black": ..., "red": ..., ..., "brightWhite": ... }
}
```

- `scheme`는 `name` 키를 넣지 말 것 — scaffold 시점에 `SCAFFOLD_NAME`으로 주입된다.
- `theme.statusline.leftLabel`도 생략 가능 — scaffold가 `> <slug>` 기본값을 주입한다.

---

## 전체 스키마 레퍼런스

한 테마는 `themes/<slug>/` 디렉터리에 **6개 필수 파일 + 1개 placeholder**로
구성된다. `slug`는 소문자 + 하이픈(`-`)만 허용. 디렉터리명과 `theme.json.slug`
필드는 반드시 일치해야 한다.

```
themes/<slug>/
├── theme.json                  # 매니페스트 (필수)
├── scheme.json                 # Windows Terminal 컬러 스킴 (필수)
├── banner.txt                  # ASCII 배너 (필수)
├── greetings.txt               # 줄 단위 인사 후보 (필수)
├── slash-command.md            # /<slug> 커맨드 템플릿 (필수)
├── output-style.md             # Claude output style 본문 (필수)
├── background.placeholder.md   # 배경 이미지 안내 (권장)
└── background.<ext>            # 사용자 로컬 — gitignore됨
```

## 1. `theme.json` — 매니페스트

단일 JSON 파일. 다른 파일이 팔레트·폰트·레이블을 참조한다. **statusline은
런타임에 이 파일을 읽으므로 재설치 없이 팔레트·레이블 변경이 즉시 반영된다.**

```json
{
  "slug": "my-theme",
  "name": "My Theme",
  "description": "한 줄 설명.",
  "version": "1.0.0",
  "author": "Your Name <you@example.com>",
  "palette": {
    "background": "#0E1E2B",
    "foreground": "#CFF6F4",
    "accentPrimary": "#39C5BB",
    "accentSecondary": "#FF6BA8",
    "accentTertiary": "#F3E96B",
    "accentDim": "#66E0D6"
  },
  "statusline": {
    "leftLabel": "▸ my-theme",
    "separator": "  ",
    "rightSuffix": " ♪"
  },
  "terminal": {
    "font": { "face": "Cascadia Code", "size": 11 },
    "useAcrylic": false,
    "backgroundImageOpacity": 0.35,
    "backgroundImageStretchMode": "uniformToFill",
    "backgroundImageAlignment": "center"
  }
}
```

### 필드 설명

| 필드 | 타입 | 필수 | 비고 |
|---|---|---|---|
| `slug` | string | yes | `[a-z0-9-]+`. 디렉터리명과 일치해야 함 |
| `name` | string | yes | 사람이 읽는 이름. Windows Terminal 스킴 이름으로도 사용 |
| `description` | string | no | 메뉴에 표시 |
| `version` | string | no | SemVer 권장 |
| `author` | string | no | 표시용 |
| `palette.background` | `#RRGGBB` | yes | statusline 내부에서는 현재 미사용, 향후 대비 |
| `palette.foreground` | `#RRGGBB` | yes | statusline의 중립 텍스트 색 |
| `palette.accentPrimary` | `#RRGGBB` | yes | `leftLabel`/`branch` 색 |
| `palette.accentSecondary` | `#RRGGBB` | yes | 디렉터리명 색 |
| `palette.accentTertiary` | `#RRGGBB` | yes | 모델명 색 |
| `palette.accentDim` | `#RRGGBB` | yes | 보조 강조색 (예: git 브랜치) |
| `statusline.leftLabel` | string | yes | 맨 왼쪽 라벨 (유니코드 OK) |
| `statusline.separator` | string | no | 세그먼트 구분자. 기본 `"  "` |
| `statusline.rightSuffix` | string | no | 맨 끝 꾸밈 (예: ` ♪`). 기본 `""` |
| `terminal.font.face` | string | no | 기본 `Cascadia Code` |
| `terminal.font.size` | number | no | 기본 `11` |
| `terminal.useAcrylic` | bool | no | 기본 `false` |
| `terminal.backgroundImageOpacity` | number | no | 0.0–1.0, 기본 `0.35` |
| `terminal.backgroundImageStretchMode` | enum | no | `none`/`fill`/`uniform`/`uniformToFill` (기본 마지막) |
| `terminal.backgroundImageAlignment` | enum | no | `center`/`left`/`right`/`top`/`bottom`/... (기본 `center`) |

## 2. `scheme.json` — Windows Terminal 컬러 스킴

Windows Terminal 공식 [scheme 포맷](https://learn.microsoft.com/en-us/windows/terminal/customize-settings/color-schemes) 그대로. `name` 필드는 `theme.json.name`과 **반드시 일치**시켜라 (installer가 스킴을 name으로 dedupe하고 `profiles.defaults.colorScheme`에 `theme.json.name`을 주입하기 때문).

필수 키: `name`, `background`, `foreground`, `cursorColor`, `selectionBackground`,
`black`, `red`, `green`, `yellow`, `blue`, `purple`, `cyan`, `white`,
`brightBlack`, `brightRed`, `brightGreen`, `brightYellow`, `brightBlue`,
`brightPurple`, `brightCyan`, `brightWhite` (총 20개 + name).

## 3. `banner.txt` — ASCII 배너

Claude slash command가 통째로 출력한다. ANSI 이스케이프 시퀀스(`\033[38;2;R;G;Bm`)를 직접 포함해도 되고, 색 없이 흑백 아트여도 된다.

팁:
- `figlet "MY THEME"` → 텍스트 → 원하는 ANSI 색 prefix/suffix 수동 추가
- 24bit 색: `\033[38;2;R;G;Bm텍스트\033[0m`
- 파일 끝에 리셋(`\033[0m`) 넣어 터미널 오염 방지

## 4. `greetings.txt` — 인사말 후보

한 줄에 한 인사. 공백·따옴표·유니코드 OK. slash command가 랜덤 1줄 선택해 출력.

## 5. `slash-command.md` — `/<slug>` 커맨드

Claude Code slash command 파일. 프론트매터 + 본문. installer가 아래
치환 변수를 실제 값으로 바꿔 `~/.claude/commands/<slug>.md`에 저장한다.

```markdown
---
description: {{THEME_NAME}} ASCII 배너 + 랜덤 인사 출력.
argument-hint: (없음)
---

아래 배너를 그대로 출력하고, 인사 후보 중 한 줄을 랜덤으로 골라 끝에 붙여.

배너:
@{{BANNER_PATH}}

인사 후보(파일 내용, 랜덤 1줄 선택):
@{{GREETINGS_PATH}}

출력 뒤에 다른 설명은 붙이지 말 것.
```

### 치환 변수

| 변수 | 치환값 | 비고 |
|---|---|---|
| `{{THEME_SLUG}}` | `theme.json.slug` | 예: `my-theme` |
| `{{THEME_NAME}}` | `theme.json.name` | 예: `My Theme` |
| `{{BANNER_PATH}}` | `~/.claude/cli-theme-kit/<slug>/banner.txt` (절대 경로) | installer가 영구 복사본을 만들어 그 경로를 주입 |
| `{{GREETINGS_PATH}}` | `~/.claude/cli-theme-kit/<slug>/greetings.txt` | 동일 |

워크스페이스를 옮기거나 지워도 `~/.claude/cli-theme-kit/<slug>/` 복사본이
살아있어 slash command가 깨지지 않는다.

## 6. `output-style.md` — Claude output style

Claude Code output style 파일. 프론트매터 + 본문.

```markdown
---
name: {{THEME_SLUG}}
description: {{THEME_NAME}} 톤.
keep-coding-instructions: true
---

(본문: 이 output style이 활성화되었을 때 어떻게 말할지 서술)
```

`name:` 필드는 installer가 `{{THEME_SLUG}}`로 치환한다. `/config` → Output style
목록에서 이 이름으로 검색된다.

## 7. `background.placeholder.md` — 배경 이미지 안내

배경 이미지는 저작권/용량 이슈로 `.gitignore`된다. 사용자는 이 디렉터리에
`background.png` (또는 `.jpg`/`.webp` 등)을 저장하면 installer가 자동 탐지.
placeholder는 그 관례를 설명하는 마크다운 한 장.

## 튜토리얼: 내 테마 만들기 (10분)

1. **디렉터리 생성**

   ```bash
   cd cli-theme-kit
   mkdir -p themes/my-char
   ```

2. **`theme.json` 작성** — 위 스키마 복붙 후 팔레트/이름만 수정.

3. **`scheme.json` 작성** — 기존 샘플 (`themes/default-dark/scheme.json`) 복사 후
   `name`을 `theme.json.name`과 맞추고 색만 교체.

4. **`banner.txt` 만들기** — `figlet -f slant "MY CHAR"` 결과를 저장. 필요하면
   ANSI 색 prefix 추가.

5. **`greetings.txt` 작성** — 5~10줄 인사. 한국어/영어/이모지 혼용 OK.

6. **`slash-command.md`, `output-style.md` 작성** — 위 템플릿 복붙, 본문만
   캐릭터에 맞게.

7. **(선택) 배경 이미지 저장** — `themes/my-char/background.png`.

8. **설치**

   ```bash
   bash install.sh --theme=my-char
   ```

   Windows Terminal 재시작, Claude Code 새 세션 후 `/my-char`로 배너 출력 확인.

9. **팔레트 교체 (런타임)** — `themes/my-char/theme.json`의 팔레트만 수정하면
   Claude statusline에 즉시 반영. Windows Terminal 스킴은 재설치 필요
   (`bash install.sh --theme=my-char`).

## 검증 체크리스트

설치 전 아래 항목을 로컬에서 확인:

- `jq empty themes/<slug>/theme.json` → 에러 없음
- `jq empty themes/<slug>/scheme.json` → 에러 없음
- `jq -r '.slug' themes/<slug>/theme.json` == `<slug>` (디렉터리명)
- `jq -r '.name' themes/<slug>/scheme.json` == `jq -r '.name' themes/<slug>/theme.json`
- `banner.txt`가 비어있지 않음
- `greetings.txt`에 최소 1줄 존재
- `slash-command.md`, `output-style.md`가 프론트매터(`---` 블록) 포함

installer는 위 조건을 자동 검사하고 실패 시 중단한다.

## 문제 해결

**`/<slug>` 커맨드가 목록에 안 보임**
→ Claude Code 세션 새로 열기. `~/.claude/commands/<slug>.md` 존재 여부 확인.

**statusline이 색 없이 평문으로 나옴**
→ `jq` 미설치. `choco install jq` / `scoop install jq` 후 재설치.

**Windows Terminal 스킴이 적용되지 않음**
→ `%LOCALAPPDATA%\Packages\Microsoft.WindowsTerminal_8wekyb3d8bbwe\LocalState\settings.json`이
UTF-8(BOM 없음)인지 확인. 이전 수동 편집으로 한국어 프로필명이 깨진 경우 `.bak.*`
백업 중 정상본으로 복원 후 재실행.

**`~/.claude/settings.json`이 이상해졌거나 이전 statusLine으로 복원하고 싶음**
→ 설치 때마다 `~/.claude/settings.json.bak.<YYYYMMDD-HHMM>` 백업이 남는다.

```bash
# 가장 최근 5개 백업 확인
ls -1t ~/.claude/settings.json.bak.* | head -5
# 원하는 시점으로 복원
cp ~/.claude/settings.json.bak.20260420-2145 ~/.claude/settings.json
# 또는 statusLine 키만 제거
jq 'del(.statusLine)' ~/.claude/settings.json > /tmp/s.json && mv /tmp/s.json ~/.claude/settings.json
```

Windows Terminal settings.json도 동일하게 `settings.json.bak.*`로 복원 가능.
자세한 제거 절차는 [`README.md`의 "Uninstall" 섹션](../README.md#uninstall-수동) 참조.

**배경 이미지가 안 보임**
→ 파일명이 `background.<ext>`인지 확인. 대소문자 주의. 설치 후 Windows Terminal 재시작.

**팔레트만 바꾸고 싶은데 재설치하기 싫음**
→ `themes/<slug>/theme.json`의 `palette` 수정만으로 Claude statusline은 즉시 반영 (런타임 로드).
Windows Terminal 컬러 스킴은 재설치 필요 (`bash install.sh --theme=<slug>`).
