@echo off
:: Sesame en mode texte (terminal). Options : -Simulation, -Nettoyer
net session >nul 2>&1
if %errorlevel% neq 0 (
  powershell -NoProfile -Command "Start-Process -FilePath '%~f0' -Verb RunAs"
  exit /b
)
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0sesame.ps1" %*
