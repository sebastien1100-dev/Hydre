@echo off
rem Double-clic : découpe les captures prises en jeu par /hydre captures (puis /reload) et prépare les images du site.
chcp 65001 >nul
cd /d "%~dp0.."
python tools\export_shots.py
echo.
pause
