@echo off
chcp 65001 >nul
setlocal EnableExtensions DisableDelayedExpansion
title Nettoyage du poste de formation

rem ====================================================================
rem  Nettoyage d'un poste de formation, en fin de session
rem  1. Supprime les DOSSIERS du Bureau de l'utilisateur connecté
rem     (les fichiers et raccourcis posés sur le Bureau sont conservés)
rem  2. Vide le dossier Téléchargements
rem  3. Purge Firefox : historique, favoris, onglets récents, saisies
rem     de formulaires (mots de passe et cookies conservés)
rem  4. Si le script a été lancé depuis Téléchargements, il se supprime
rem     lui-même à la fin
rem  A lancer par double-clic, avec le compte de la session à nettoyer
rem  (pas en tant qu'administrateur).
rem  (c) 2026 Sébastien CLÉMENT - licence CC BY-NC-SA 4.0
rem ====================================================================

set "SHF=HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\User Shell Folders"

rem --- Emplacement réel du Bureau (gère la redirection vers OneDrive) ---
set "DESK="
for /f "skip=2 tokens=2,*" %%A in ('reg query "%SHF%" /v Desktop 2^>nul') do call set "DESK=%%B"
if not defined DESK set "DESK=%USERPROFILE%\Desktop"

rem --- Emplacement réel du dossier Téléchargements ---
set "DL="
for /f "skip=2 tokens=2,*" %%A in ('reg query "%SHF%" /v {374DE290-123F-4565-9164-39C4925E467B} 2^>nul') do call set "DL=%%B"
if not defined DL set "DL=%USERPROFILE%\Downloads"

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

rem --- Garde-fou : Téléchargements ignoré si son nom est inattendu ---
set "DLOK=1"
for %%I in ("%DL%") do set "LNAME=%%~nxI"
if /I not "%LNAME%"=="Downloads" if /I not "%LNAME%"=="Téléchargements" set "DLOK="
if not exist "%DL%\" set "DLOK="

rem --- Le script est-il dans Téléchargements ? (pour se supprimer à la fin) ---
set "SELFDEL="
if defined DLOK if /I "%~dp0"=="%DL%\" set "SELFDEL=1"

echo.
echo  ================================================================
echo   NETTOYAGE DU POSTE DE FORMATION
echo  ================================================================
echo.
echo  Bureau : %DESK%
echo  Dossiers qui seront SUPPRIMÉS définitivement :
set /a NDIR=0
if exist "%DESK%\" for /d %%D in ("%DESK%\*") do (
    echo     - %%~nxD
    set /a NDIR+=1
)
if %NDIR%==0 echo     (aucun dossier)
echo.
if defined DLOK (
    echo  Téléchargements : %DL%
    echo  Contenu qui sera SUPPRIMÉ définitivement :
) else (
    echo  Téléchargements : dossier introuvable ou inattendu, il ne sera pas touché.
)
set /a NDL=0
if defined DLOK for /f "delims=" %%F in ('dir /b /a "%DL%" 2^>nul') do (
    if /I not "%%F"=="desktop.ini" if /I not "%DL%\%%F"=="%~f0" (
        echo     - %%F
        set /a NDL+=1
    )
)
if defined DLOK if %NDL%==0 echo     (rien à supprimer)
if defined SELFDEL echo     + ce script lui-même, une fois le nettoyage terminé
echo.
echo  Firefox : historique, favoris, onglets récents et saisies de
echo  formulaires seront effacés. Mots de passe et cookies conservés.
echo  Firefox sera fermé s'il est ouvert.
echo.
choice /C ON /N /M " Confirmer le nettoyage ? [O]ui / [N]on : "
if errorlevel 2 goto :annule

rem --- 1. Dossiers du Bureau ---
echo.
echo  [1/3] Suppression des dossiers du Bureau...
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

rem --- 2. Téléchargements ---
echo.
echo  [2/3] Nettoyage du dossier Téléchargements...
set /a NOK=0
set /a NKO=0
if defined DLOK for /f "delims=" %%F in ('dir /b /a "%DL%" 2^>nul') do (
    if /I not "%%F"=="desktop.ini" if /I not "%DL%\%%F"=="%~f0" call :suppr "%DL%\%%F"
)
if defined DLOK (echo     %NOK% élément^(s^) supprimé^(s^), %NKO% échec^(s^).) else (echo     Ignoré.)

rem --- 3. Firefox ---
echo.
echo  [3/3] Purge de Firefox...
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
if defined SELFDEL echo  Ce script va maintenant se supprimer lui-même.
echo.
pause
if not defined SELFDEL exit /b 0
rem Auto-suppression : uniquement si le script se trouve dans Téléchargements.
rem "(goto)" termine le script avant que "del" ne supprime son fichier.
(goto) 2>nul & del /f /q "%~f0"

:annule
echo.
echo  Nettoyage annulé : rien n'a été supprimé.
echo.
pause
exit /b 1

rem ------------------------------------------------------------------
:suppr
if exist "%~1\" (
    rd /s /q "%~1" 2>nul
) else (
    del /f /q /a "%~1" 2>nul
)
if exist "%~1" (
    echo     ÉCHEC : %~nx1 ^(fichier peut-être encore ouvert^)
    set /a NKO+=1
) else (
    echo     supprimé : %~nx1
    set /a NOK+=1
)
exit /b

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
