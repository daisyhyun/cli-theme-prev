# Background image (optional)

배경 이미지를 쓰고 싶다면 이 디렉터리(`themes/{{THEME_SLUG}}/`)에 아래 확장자
중 하나로 파일을 저장하세요:

- `background.png`
- `background.jpg` / `background.jpeg`
- `background.webp`
- `background.gif`
- `background.bmp`
- `background.tif` / `background.tiff`

파일명은 **반드시 `background.<ext>`** 여야 installer가 탐지합니다. 저장 후
`bash install.sh --theme={{THEME_SLUG}}`를 재실행하면 Windows Terminal
`profiles.defaults.backgroundImage`에 절대 경로가 주입됩니다.

`*.png` 등 바이너리는 `.gitignore`로 커밋 제외되므로 개인 기기에만 남습니다.
