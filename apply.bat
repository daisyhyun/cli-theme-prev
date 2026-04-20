@echo off
chcp 65001 >nul
setlocal
set "HERE=%~dp0"
set "BASH="
if exist "C:\Program Files\Git\bin\bash.exe" set "BASH=C:\Program Files\Git\bin\bash.exe"
if not defined BASH if exist "C:\Program Files (x86)\Git\bin\bash.exe" set "BASH=C:\Program Files (x86)\Git\bin\bash.exe"
if not defined BASH (
  where bash.exe >nul 2>nul
  if %ERRORLEVEL%==0 set "BASH=bash.exe"
)
if not defined BASH (
  echo Git for Windows is required / Git for Windows가 필요합니다.
  echo Install from / 아래 주소에서 설치하세요:
  echo   https://git-scm.com/
  pause
  exit /b 1
)
pushd "%HERE%"
"%BASH%" install.sh
set "RC=%ERRORLEVEL%"
popd
echo.
pause
exit /b %RC%
