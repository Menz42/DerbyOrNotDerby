@echo off
rem Builds the game on the player's machine, from the player's own disc.
rem Usage: tools\build_game.cmd "D:\path\Destruction Derby (Europe).cue"
rem Prints "progress 0.5 text" lines for launchers; the details go to build-log.txt.
setlocal
cd /d "%~dp0.."
set "LOG=%CD%\build-log.txt"
set "DISC=%~1"
set "WANT="
set "HAVE="
set /p WANT=<VERSION
if exist build-release\version.txt set /p HAVE=<build-release\version.txt
if exist build-release\DerbyOrNotDerby_Game.exe if "%HAVE%"=="%WANT%" (
  echo progress 1 Already built
  exit /b 0
)
if exist build-release\version.txt del build-release\version.txt
echo Starting> "%LOG%"
if defined RECOMPLAUNCHER_DATA set "RETCOMM_DATA_HOME=%RECOMPLAUNCHER_DATA%\cache\retcomm"
set "PY="
if defined PSXRECOMP_PYTHON set "PY="%PSXRECOMP_PYTHON%""
if not defined PY py -3 -c "import sys; sys.exit(sys.version_info < (3, 11))" >nul 2>&1 && set "PY=py -3"
if not defined PY python -c "import sys; sys.exit(sys.version_info < (3, 11))" >nul 2>&1 && set "PY=python"
for %%V in (311 312 313 314) do if not defined PY if exist "%LOCALAPPDATA%\Programs\Python\Python%%V\python.exe" set "PY="%LOCALAPPDATA%\Programs\Python\Python%%V\python.exe""
if not defined PY (
  echo Python 3.11 or newer is needed. Install it, then try again: https://www.python.org/downloads/ >> "%LOG%"
  goto stop
)
set "PATH=%PATH%;C:\Program Files\Git\cmd;C:\Program Files\Git\bin;C:\Program Files\Git\usr\bin"
set "CXXFLAGS=-DFMT_CONSTEVAL="
rem From a source checkout: the two tools of framework_pins.txt. The download for players already holds them.
if not exist psxrecomp\psxrecomp_cli.py call :get psxrecomp c6d850a17e7e6365840cdf50a30df12861cb8d24 || goto stop
if not exist recomp-ui\CMakeLists.txt call :get recomp-ui bb58416aed75197ece845ad2049ba0eaf37a96ba || goto stop
findstr /c:"g_spu_host_mute" psxrecomp\runtime\include\spu.h >nul || git -C psxrecomp apply "%CD%\tools\psxrecomp.patch" >> "%LOG%" 2>&1 || goto stop
echo progress 0.05 Reading the disc
echo Step 1 of 2: reading the disc>> "%LOG%"
%PY% psxrecomp\psxrecomp_cli.py generate --config game.toml --project-root . --disc "%DISC%" >> "%LOG%" 2>&1 || goto stop
echo progress 0.3 Compiling, 5 to 20 minutes
echo Step 2 of 2: compiling>> "%LOG%"
%PY% psxrecomp\psxrecomp_cli.py rebuild --config game.toml --project-root . --build-dir build-release --exe-basename DerbyOrNotDerby_Game --no-pgo >> "%LOG%" 2>&1 || goto stop
if not exist build-release\DerbyOrNotDerby_Game.exe goto stop
copy /y VERSION build-release\version.txt >nul
echo Done>> "%LOG%"
echo progress 1 Done
exit /b 0
:get
echo Downloading %1>> "%LOG%"
if exist %1 rmdir /s /q %1
git clone -q "https://github.com/RetroPortingToolKit/%1" %1 >> "%LOG%" 2>&1 || exit /b 1
git -C %1 checkout -q %2 >> "%LOG%" 2>&1 || exit /b 1
git -C %1 submodule update -q --init --recursive >> "%LOG%" 2>&1
exit /b %ERRORLEVEL%
:stop
powershell -NoProfile -Command "Get-Content -LiteralPath $env:LOG -Tail 8"
exit /b 1
