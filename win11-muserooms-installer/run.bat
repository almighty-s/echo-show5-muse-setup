@echo off
chcp 65001 > nul
title Echo Show 5 (1st Gen) MuseRooms Setup Wizard
echo Starting MuseRooms Setup Wizard for Windows 11...
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0setup-muserooms.ps1" %*
echo.
pause
