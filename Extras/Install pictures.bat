@echo off
rem Puts the pictures of this folder into the game's own folder Interface, or takes them out again.
setlocal DisableDelayedExpansion
title TonalUI pictures
set "from=%~dp0"
set "game="

rem Inside the addon the folder Interface is three up.
for %%I in ("%from%..\..\..") do set "game=%%~fI"
for %%I in ("%from%..\..") do if /i not "%%~nxI"=="AddOns" set "game="
if defined game goto menu

echo This folder is not inside the game's AddOns folder.
echo Type or paste the path of the folder _forever_, for example
echo   C:\World of Warcraft\_forever_
echo.
set /p "game=Folder: " || goto end
if not defined game goto end
set "game=%game:"=%"
if not exist "%game%\Interface\" goto nogame
set "game=%game%\Interface"

:menu
for %%I in ("%game%\..") do if /i not "%%~nxI"=="_forever_" goto nogame
echo.
echo TonalUI pictures for:
echo   "%game%"
echo.
echo   1  Tooltips and speech bubbles
echo   2  Login and character screens
echo   3  Both
echo   4  Take them all out again
echo   5  Quit
echo.
echo 1 to 3 replace, and 4 deletes, pictures with the same names in that folder,
echo also those of other picture packs.
echo.
choice /c 12345 /n /m "Your choice: "
if errorlevel 5 goto end
if errorlevel 4 goto remove
if errorlevel 3 goto both
if errorlevel 2 goto login

call :put "%from%Interface" || goto failed
goto done

:login
call :put "%from%Login\Interface" || goto failed
goto done

:both
call :put "%from%Interface" || goto failed
call :put "%from%Login\Interface" || goto failed
goto done

:remove
call :take "%from%Interface" || goto failed
call :take "%from%Login\Interface" || goto failed
goto done

:put
if not exist "%~1\" exit /b 1
xcopy "%~1" "%game%" /e /i /y /q
exit /b %errorlevel%

:take
if not exist "%~1\" exit /b 1
set "failed="
pushd "%~1"
for /f "delims=" %%F in ('dir /s /b /a-d') do call :one "%%F" "%~1"
rem Only folders that are empty now go, the deepest first.
for /f "delims=" %%F in ('dir /s /b /ad ^| "%SystemRoot%\System32\sort.exe" /r') do call :empty "%%F" "%~1"
popd
if defined failed exit /b 1
exit /b 0

:one
call :target %1 %2
if not exist "%target%" exit /b 0
del /f "%target%"
if exist "%target%" set "failed=1"
exit /b 0

:empty
call :target %1 %2
rd "%target%" 2>nul
exit /b 0

:target
set "file=%~1"
call set "file=%%file:%~2\=%%"
set "target=%game%\%file%"
exit /b 0

:nogame
echo.
echo This is not the folder _forever_ of the game. Nothing was changed.
goto end

:failed
echo.
echo That did not work for every picture. Close the game and try again.
echo If the game is in Program Files, right-click this file and choose "Run as administrator".
goto end

:done
echo.
echo Done. Close the game completely and start it again to see the change.

:end
echo.
pause
