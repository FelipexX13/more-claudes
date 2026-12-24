@echo off
rem Abre la ventana de More Claudes. Se escribe solo con ASCII, sin tildes.
rem Lo que hace la ventana esta en app\Interfaz.ps1 y su aspecto, en app\Interfaz.xaml.
title More Claudes
if not exist "%~dp0app\Interfaz.ps1" goto falta
echo Abriendo More Claudes...
"%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%~dp0app\Interfaz.ps1" -Lanzar
if errorlevel 1 pause
exit /b 0

:falta
echo.
echo Falta la carpeta "app", que va junto a este archivo.
echo Si lo has abierto desde dentro del zip, descomprime antes la carpeta entera.
echo.
pause
exit /b 0
