# _template

`install.sh --scaffold=<slug>` 서브커맨드가 새 테마를 생성할 때 복사하는 원본 파일들.
직접 설치 대상이 아니며 (`_` prefix 덕에 `--list`에서 제외됨), 필드 참조나
프리셋 확장 시 구조 확인용으로 쓴다.

치환되는 플레이스홀더:
- `{{THEME_SLUG}}` — kebab-case 슬러그 (ex: `my-char`)
- `{{THEME_NAME}}` — 사람이 읽는 표시 이름 (ex: `My Char`)
- `{{BANNER_PATH}}`, `{{GREETINGS_PATH}}` — 설치 시 `render-claude-assets.sh`가 치환
