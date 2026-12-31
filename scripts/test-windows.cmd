@echo off
setlocal
cd /d "%~dp0run" || exit /b 1
set "LOCALAPPDATA=%TEMP%\Bloodbound-test-%RANDOM%-%RANDOM%"
mkdir "%LOCALAPPDATA%" || exit /b 1
echo Isolated profile and test output in "%LOCALAPPDATA%"
set BLOODBOUND_PROFILE_TEST=1
BloodProfile.exe || goto failed
set BLOODBOUND_PROFILE_TEST=
echo Passed profile, source and cache tests.
set BLOODBOUND_TEST=1
BloodRoom.exe --headless-render "%LOCALAPPDATA%\room.png" --frames 3 || goto failed
if not exist "%LOCALAPPDATA%\room.png" goto failed
BloodCheck.exe --headless-render "%LOCALAPPDATA%\check.png" --frames 3 || goto failed
if not exist "%LOCALAPPDATA%\check.png" goto failed
echo Passed both graphics and interaction tests.
if /i "%~1"=="--online" (
  set BLOODBOUND_TEST=
  set BLOODBOUND_WARM=0
  BloodPrefetch.exe || goto failed
  set BLOODBOUND_WARM=1
  BloodPrefetch.exe || goto failed
  echo Passed cold and warm network tests.
)
echo All requested tests passed.
exit /b 0
:failed
echo A test failed. Check the preceding output.
exit /b 1
