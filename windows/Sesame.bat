
@echo off
title Sesame - Lancement

:: Vérifier la présence de l'interface graphique
if not exist "%~dp0Sesame-GUI.ps1" (
    echo ERREUR : Sesame-GUI.ps1 introuvable.
    pause
    exit /b 1
)

:: Lancer l'interface graphique
:: Sesame-GUI.ps1 gere lui-meme les droits administrateur.
start "" "%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoProfile -ExecutionPolicy Bypass -STA -File "%~dp0Sesame-GUI.ps1"

exit /b 0
