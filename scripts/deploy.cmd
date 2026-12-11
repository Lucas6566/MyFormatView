@echo off
rem ----------------------------------------------------------------------------
rem MyFormatView - copia a DLL para a pasta de plugins do Notepad++.
rem Exige terminal como ADMINISTRADOR e o Notepad++ fechado.
rem ----------------------------------------------------------------------------
setlocal

set "ROOT=%~dp0.."
set "DLL=%ROOT%\bin\MyFormatView.dll"
set "DEST=%ProgramFiles%\Notepad++\plugins\MyFormatView"

if not exist "%DLL%" goto :nodll

net session >nul 2>&1
if errorlevel 1 goto :noadmin

tasklist /fi "imagename eq notepad++.exe" 2>nul | find /i "notepad++.exe" >nul
if not errorlevel 1 goto :running

if not exist "%DEST%" mkdir "%DEST%"
copy /y "%DLL%" "%DEST%\MyFormatView.dll" >nul
if errorlevel 1 goto :copyfail

echo Instalado em %DEST%
exit /b 0

:nodll
echo ERRO: %DLL% nao existe. Rode scripts\build.cmd plugin antes.
exit /b 1

:noadmin
echo ERRO: abra o terminal como Administrador.
exit /b 1

:running
echo ERRO: feche o Notepad++ antes de instalar.
exit /b 1

:copyfail
echo ERRO: nao foi possivel copiar a DLL.
exit /b 1
