@echo off
chcp 65001 >nul
setlocal EnableExtensions DisableDelayedExpansion
title Nettoyage du poste de formation

rem ====================================================================
rem  Nettoyage d'un poste de formation, en fin de session
rem  1. Supprime les DOSSIERS du Bureau de l'utilisateur connecté
rem     (les fichiers et raccourcis posés sur le Bureau sont conservés)
rem  2. Purge Firefox : historique, favoris, onglets récents, saisies
rem     de formulaires (mots de passe et cookies conservés)
rem  A lancer par double-clic, avec le compte de la session à nettoyer
rem  (pas en tant qu'administrateur).
rem  (c) 2026 Sébastien CLÉMENT - licence CC BY-NC-SA 4.0
rem ====================================================================

rem --- Emplacement réel du Bureau (gère la redirection vers OneDrive) ---
set "DESK="
for /f "skip=2 tokens=2,*" %%A in ('reg query "HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\User Shell Folders" /v Desktop 2^>nul') do call set "DESK=%%B"
if not defined DESK set "DESK=%USERPROFILE%\Desktop"

rem --- Garde-fou : on ne travaille que sur un dossier "Desktop" ou "Bureau" ---
for %%I in ("%DESK%") do set "DNAME=%%~nxI"
if /I not "%DNAME%"=="Desktop" if /I not "%DNAME%"=="Bureau" (
    echo.
    echo  ARRÊT : le dossier détecté n'est pas un Bureau :
    echo  %DESK%
    echo  Rien n'a été supprimé.
    echo.
    pause
    exit /b 2
)

echo.
echo  ================================================================
echo   NETTOYAGE DU POSTE DE FORMATION
echo  ================================================================
echo.
echo  Bureau : %DESK%
echo.
echo  Dossiers qui seront SUPPRIMÉS définitivement :
set /a NDIR=0
if exist "%DESK%\" for /d %%D in ("%DESK%\*") do (
    echo     - %%~nxD
    set /a NDIR+=1
)
if %NDIR%==0 echo     (aucun dossier)
echo.
echo  Firefox : historique, favoris, onglets récents et saisies de
echo  formulaires seront effacés. Mots de passe et cookies conservés.
echo  Firefox sera fermé s'il est ouvert.
echo.
choice /C ON /N /M " Confirmer le nettoyage ? [O]ui / [N]on : "
if errorlevel 2 goto :annule

rem --- 1. Dossiers du Bureau ---
echo.
echo  [1/2] Suppression des dossiers du Bureau...
set /a NOK=0
set /a NKO=0
if exist "%DESK%\" for /d %%D in ("%DESK%\*") do (
    rd /s /q "%%D" 2>nul
    if exist "%%D\" (
        echo     ÉCHEC : %%~nxD ^(un fichier est peut-être encore ouvert^)
        set /a NKO+=1
    ) else (
        echo     supprimé : %%~nxD
        set /a NOK+=1
    )
)
echo     %NOK% dossier(s) supprimé(s), %NKO% échec(s).

rem --- 2. Firefox ---
echo.
echo  [2/2] Purge de Firefox...
tasklist /FI "IMAGENAME eq firefox.exe" 2>nul | find /I "firefox.exe" >nul
if not errorlevel 1 (
    echo     Fermeture de Firefox...
    taskkill /IM firefox.exe /F >nul 2>&1
    timeout /t 3 /nobreak >nul
)
set /a NPROF=0
call :purge_root "%APPDATA%\Mozilla\Firefox\Profiles"
rem Version de Firefox installée depuis le Microsoft Store
for /d %%S in ("%LOCALAPPDATA%\Packages\Mozilla.Firefox_*") do call :purge_root "%%S\LocalCache\Roaming\Mozilla\Firefox\Profiles"
if %NPROF%==0 (echo     Aucun profil Firefox trouvé.) else (echo     %NPROF% profil^(s^) Firefox nettoyé^(s^).)

echo.
echo  Nettoyage terminé.
echo.
pause
exit /b 0

:annule
echo.
echo  Nettoyage annulé : rien n'a été supprimé.
echo.
pause
exit /b 1

rem ------------------------------------------------------------------
:purge_root
if not exist "%~1\" exit /b
for /d %%P in ("%~1\*") do call :purge_profile "%%~P"
exit /b

:purge_profile
rem Historique et favoris (places), icônes, saisies, onglets récents
for %%F in (places.sqlite places.sqlite-wal places.sqlite-shm favicons.sqlite favicons.sqlite-wal favicons.sqlite-shm formhistory.sqlite sessionstore.jsonlz4) do (
    if exist "%~1\%%F" del /f /q "%~1\%%F" 2>nul
)
rem Sans cela, Firefox restaurerait les favoris depuis ses sauvegardes
for %%G in (bookmarkbackups sessionstore-backups) do (
    if exist "%~1\%%G\" rd /s /q "%~1\%%G" 2>nul
)
if exist "%~1\places.sqlite" (
    echo     ÉCHEC : %~nx1 ^(Firefox encore ouvert ?^)
) else (
    echo     nettoyé : %~nx1
    set /a NPROF+=1
)
exit /b
