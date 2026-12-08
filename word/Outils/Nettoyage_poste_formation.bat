@echo off
chcp 65001 >nul
setlocal EnableExtensions DisableDelayedExpansion
title Nettoyage du poste de formation

rem ====================================================================
rem  Nettoyage d'un poste de formation, en fin de session
rem  1. Supprime les DOSSIERS du Bureau (fichiers et raccourcis conservés)
rem  2. Vide le dossier Téléchargements
rem  3. Vide le dossier Documents
rem  4. Vide la Corbeille
rem  5. Navigateurs Firefox, Edge et Chrome : efface l'historique, les
rem     favoris, les onglets récents, les saisies de formulaires et les
rem     cookies (mots de passe conservés)
rem  6. Efface les documents récents de Word, Excel et PowerPoint
rem  7. Réinitialise l'Accès rapide et les éléments récents de l'explorateur,
rem     puis redémarre l'explorateur
rem  8. Si le script a été lancé depuis Téléchargements, il se supprime
rem     lui-même à la fin
rem  A lancer par double-clic, avec le compte de la session à nettoyer
rem  (pas en tant qu'administrateur).
rem  (c) 2026 Sébastien CLÉMENT - licence CC BY-NC-SA 4.0
rem ====================================================================

set "SHF=HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\User Shell Folders"

rem --- Emplacements réels (gère la redirection vers OneDrive) ---
set "DESK="
for /f "skip=2 tokens=2,*" %%A in ('reg query "%SHF%" /v Desktop 2^>nul') do call set "DESK=%%B"
if not defined DESK set "DESK=%USERPROFILE%\Desktop"
set "DL="
for /f "skip=2 tokens=2,*" %%A in ('reg query "%SHF%" /v {374DE290-123F-4565-9164-39C4925E467B} 2^>nul') do call set "DL=%%B"
if not defined DL set "DL=%USERPROFILE%\Downloads"
set "DOCS="
for /f "skip=2 tokens=2,*" %%A in ('reg query "%SHF%" /v Personal 2^>nul') do call set "DOCS=%%B"
if not defined DOCS set "DOCS=%USERPROFILE%\Documents"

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

rem --- Garde-fous : Téléchargements et Documents ignorés si leur nom est inattendu ---
set "DLOK=1"
for %%I in ("%DL%") do set "LNAME=%%~nxI"
if /I not "%LNAME%"=="Downloads" if /I not "%LNAME%"=="Téléchargements" set "DLOK="
if not exist "%DL%\" set "DLOK="
set "DOCOK=1"
for %%I in ("%DOCS%") do set "ONAME=%%~nxI"
if /I not "%ONAME%"=="Documents" if /I not "%ONAME%"=="Mes documents" set "DOCOK="
if not exist "%DOCS%\" set "DOCOK="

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
if defined DLOK (call :lister "Téléchargements" "%DL%") else (echo  Téléchargements : dossier introuvable ou inattendu, non traité.)
if defined SELFDEL echo     + ce script lui-même, une fois le nettoyage terminé
echo.
if defined DOCOK (call :lister "Documents" "%DOCS%") else (echo  Documents : dossier introuvable ou inattendu, non traité.)
echo.
echo  Corbeille : elle sera vidée.
echo.
echo  Navigateurs Firefox, Edge et Chrome : historique, favoris, onglets
echo  récents, saisies de formulaires et cookies seront effacés (les sites
echo  demanderont de se reconnecter). Mots de passe conservés.
echo  Les navigateurs ouverts seront fermés.
echo.
echo  Word, Excel et PowerPoint : listes des documents récents effacées
echo  (épinglés compris). Ces logiciels seront fermés SANS enregistrer.
echo.
echo  Accès rapide et éléments récents : réinitialisés (les dossiers
echo  épinglés reviennent aux valeurs par défaut). L'explorateur de
echo  fichiers sera redémarré : la barre des tâches disparaît un instant.
echo.
choice /C ON /N /M " Confirmer le nettoyage ? [O]ui / [N]on : "
if errorlevel 2 goto :annule

rem --- 1. Dossiers du Bureau ---
echo.
echo  [1/7] Suppression des dossiers du Bureau...
set /a NOK=0
set /a NKO=0
if exist "%DESK%\" for /d %%D in ("%DESK%\*") do call :suppr "%%D"
echo     %NOK% dossier(s) supprimé(s), %NKO% échec(s).

rem --- 2. Téléchargements ---
echo.
echo  [2/7] Nettoyage du dossier Téléchargements...
if defined DLOK (call :vider "%DL%") else (echo     Ignoré.)

rem --- 3. Documents ---
echo.
echo  [3/7] Nettoyage du dossier Documents...
if defined DOCOK (call :vider "%DOCS%") else (echo     Ignoré.)

rem --- 4. Corbeille ---
echo.
echo  [4/7] Vidage de la Corbeille...
powershell -NoProfile -ExecutionPolicy Bypass -Command "Clear-RecycleBin -Force -ErrorAction SilentlyContinue" >nul 2>&1
echo     Corbeille vidée.

rem --- 5. Navigateurs ---
echo.
echo  [5/7] Purge des navigateurs...
for %%X in (firefox.exe msedge.exe chrome.exe) do (
    tasklist /FI "IMAGENAME eq %%X" 2>nul | find /I "%%X" >nul && taskkill /IM %%X /F >nul 2>&1
)
timeout /t 3 /nobreak >nul
set /a NPROF=0
rem Firefox (installation classique, puis version du Microsoft Store)
call :ff_root "%APPDATA%\Mozilla\Firefox\Profiles"
for /d %%S in ("%LOCALAPPDATA%\Packages\Mozilla.Firefox_*") do call :ff_root "%%S\LocalCache\Roaming\Mozilla\Firefox\Profiles"
rem Edge et Chrome
call :chromium_root "Edge" "%LOCALAPPDATA%\Microsoft\Edge\User Data"
call :chromium_root "Chrome" "%LOCALAPPDATA%\Google\Chrome\User Data"
if %NPROF%==0 (echo     Aucun profil de navigateur trouvé.) else (echo     %NPROF% profil^(s^) de navigateur nettoyé^(s^).)

rem --- 6. Documents récents de Word, Excel et PowerPoint ---
echo.
echo  [6/7] Documents récents de Word, Excel et PowerPoint...
rem Les logiciels sont fermés d'abord : sinon ils réécriraient leur liste en se fermant
for %%X in (WINWORD.EXE EXCEL.EXE POWERPNT.EXE) do taskkill /IM %%X /F >nul 2>&1
timeout /t 2 /nobreak >nul
for %%V in (15.0 16.0) do for %%A in (Word Excel PowerPoint) do for %%K in ("User MRU" "File MRU" "Place MRU") do reg delete "HKCU\Software\Microsoft\Office\%%V\%%A\%%~K" /f >nul 2>&1
if exist "%APPDATA%\Microsoft\Office\Recent\" del /f /q "%APPDATA%\Microsoft\Office\Recent\*" 2>nul
echo     Listes des documents récents effacées.

rem --- 7. Accès rapide et éléments récents ---
echo.
echo  [7/7] Accès rapide et éléments récents...
set "REC=%APPDATA%\Microsoft\Windows\Recent"
rem L'explorateur est fermé d'abord : sinon il réécrirait sa liste en se fermant
taskkill /IM explorer.exe /F >nul 2>&1
timeout /t 2 /nobreak >nul
if exist "%REC%\" del /f /q "%REC%\*.lnk" 2>nul
if exist "%REC%\AutomaticDestinations\" del /f /q "%REC%\AutomaticDestinations\*" 2>nul
if exist "%REC%\CustomDestinations\" del /f /q "%REC%\CustomDestinations\*" 2>nul
start "" explorer.exe
echo     Accès rapide réinitialisé, explorateur redémarré.

rem Fin : la fenêtre se ferme d'elle-même, sans attendre d'appui sur une touche
if not defined SELFDEL exit /b 0
rem Auto-suppression : uniquement si le script se trouve dans Téléchargements.
rem "(goto)" termine le script avant que "del" ne supprime son fichier.
(goto) 2>nul & del /f /q "%~f0"

:annule
echo.
echo  Nettoyage annulé : rien n'a été supprimé.
echo  Cette fenêtre se ferme dans 3 secondes.
timeout /t 3 /nobreak >nul
exit /b 1

rem ==================================================================
rem  Sous-programmes
rem ==================================================================

:lister
rem %1 = nom affiché, %2 = dossier ; liste son contenu (sauf desktop.ini et ce script)
echo  %~1 : %~2
echo  Contenu qui sera SUPPRIMÉ définitivement :
set /a NL=0
for /f "eol=| delims=" %%F in ('dir /b /a "%~2" 2^>nul') do (
    if /I not "%%F"=="desktop.ini" if /I not "%~2\%%F"=="%~f0" (
        echo     - %%F
        set /a NL+=1
    )
)
if %NL%==0 echo     (rien à supprimer)
exit /b

:vider
rem Vide un dossier, sauf desktop.ini et ce script
set /a NOK=0
set /a NKO=0
for /f "eol=| delims=" %%F in ('dir /b /a "%~1" 2^>nul') do (
    if /I not "%%F"=="desktop.ini" if /I not "%~1\%%F"=="%~f0" call :suppr "%~1\%%F"
)
echo     %NOK% élément(s) supprimé(s), %NKO% échec(s).
exit /b

:suppr
rem Le nom est affiché via !NOM! : parenthèses, & ou ^ dans un nom ne perturbent plus le script
set "NOM=%~nx1"
if exist "%~1\" (rd /s /q "%~1" 2>nul) else (del /f /q /a "%~1" 2>nul)
if exist "%~1" goto :suppr_ko
set /a NOK+=1
setlocal EnableDelayedExpansion
echo     supprimé : !NOM!
endlocal
exit /b
:suppr_ko
set /a NKO+=1
setlocal EnableDelayedExpansion
echo     ÉCHEC : !NOM! ^(fichier peut-être encore ouvert^)
endlocal
exit /b

:ff_root
if not exist "%~1\" exit /b
for /d %%P in ("%~1\*") do call :ff_profile "%%~P"
exit /b

:ff_profile
rem Historique et favoris (places), icônes, saisies, onglets récents, cookies
for %%F in (places.sqlite places.sqlite-wal places.sqlite-shm favicons.sqlite favicons.sqlite-wal favicons.sqlite-shm formhistory.sqlite sessionstore.jsonlz4 cookies.sqlite cookies.sqlite-wal cookies.sqlite-shm) do (
    if exist "%~1\%%F" del /f /q "%~1\%%F" 2>nul
)
rem Sans cela, Firefox restaurerait les favoris depuis ses sauvegardes
for %%G in (bookmarkbackups sessionstore-backups) do (
    if exist "%~1\%%G\" rd /s /q "%~1\%%G" 2>nul
)
set "NOM=%~nx1"
if exist "%~1\places.sqlite" goto :ff_ko
set /a NPROF+=1
setlocal EnableDelayedExpansion
echo     Firefox nettoyé : !NOM!
endlocal
exit /b
:ff_ko
setlocal EnableDelayedExpansion
echo     ÉCHEC Firefox : !NOM! ^(navigateur encore ouvert ?^)
endlocal
exit /b

:chromium_root
rem %1 = nom du navigateur, %2 = dossier "User Data" ; un profil contient un fichier Preferences
if not exist "%~2\" exit /b
for /d %%P in ("%~2\*") do if exist "%%~P\Preferences" call :chromium_profile "%~1" "%%~P"
exit /b

:chromium_profile
rem Historique, téléchargements, sites visités, favoris et leurs sauvegardes,
rem icônes, onglets récents, saisies de formulaires (Web Data), cookies
for %%F in ("Network\Cookies" "Network\Cookies-journal" "Cookies" "Cookies-journal" "History" "History-journal" "Visited Links" "Top Sites" "Top Sites-journal" "Shortcuts" "Shortcuts-journal" "Favicons" "Favicons-journal" "Bookmarks" "Bookmarks.bak" "Bookmarks.msbak" "Web Data" "Web Data-journal" "Network Action Predictor" "Network Action Predictor-journal" "Current Session" "Current Tabs" "Last Session" "Last Tabs") do (
    if exist "%~2\%%~F" del /f /q "%~2\%%~F" 2>nul
)
if exist "%~2\Sessions\" rd /s /q "%~2\Sessions" 2>nul
set "NOM=%~nx2"
if exist "%~2\History" goto :chromium_ko
set /a NPROF+=1
setlocal EnableDelayedExpansion
echo     %~1 nettoyé : !NOM!
endlocal
exit /b
:chromium_ko
setlocal EnableDelayedExpansion
echo     ÉCHEC %~1 : !NOM! ^(navigateur encore ouvert ?^)
endlocal
exit /b
