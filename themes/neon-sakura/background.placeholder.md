# Background image (optional)

배경 이미지를 쓰고 싶다면 이 디렉터리(`themes/neon-sakura/`)에 아래 확장자
중 하나로 파일을 저장하세요:

- `background.png`
- `background.jpg` / `background.jpeg`
- `background.webp`
- `background.gif`
- `background.bmp`
- `background.tif` / `background.tiff`

파일명은 **반드시 `background.<ext>`** 여야 installer가 탐지합니다. 저장 후
`bash install.sh --theme=neon-sakura`를 재실행하면 Windows Terminal
`profiles.defaults.backgroundImage`에 절대 경로가 주입됩니다.

추천: 벚꽃, 네온 사인, 밤하늘 톤의 고해상도 이미지. 본인 저작 또는 라이선스
확인된 이미지만 사용할 것.

`*.png` 등 바이너리는 `.gitignore`로 커밋 제외되므로 개인 기기에만 남습니다.
