@echo off
rem Claude Code llama a este archivo con el enlace de inicio de sesion (se lo dice la variable BROWSER).
rem Lo abre en una ventana privada, para no entrar con la cuenta que ya haya abierta en el navegador.
rem Sesion.ps1 elige el navegador: MORECLAUDES_NAVEGADOR es su ruta y MORECLAUDES_PRIVADA su opcion.
rem Las comillas de "%~1" hacen falta: el enlace lleva varios signos &.
if not exist "%MORECLAUDES_NAVEGADOR%" exit /b 1
start "" "%MORECLAUDES_NAVEGADOR%" %MORECLAUDES_PRIVADA% "%~1"
