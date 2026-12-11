@echo off
rem ----------------------------------------------------------------------------
rem MyFormatView - compila a DLL (Win64) e/ou os testes com o dcc64 do Delphi 11.
rem Uso:  scripts\build.cmd [all|plugin|tests]     (padrao: all)
rem Saida: bin\MyFormatView.dll, bin\MyFormatView.Tests.exe, log em bin\build_log.txt
rem ----------------------------------------------------------------------------
setlocal

set "WHAT=%~1"
if "%WHAT%"=="" set "WHAT=all"

set "ROOT=%~dp0.."
set "RSVARS=C:\Program Files (x86)\Embarcadero\Studio\22.0\bin\rsvars.bat"
if not exist "%RSVARS%" goto :norsvars
call "%RSVARS%"

set "OUT=%ROOT%\bin"
set "LOG=%OUT%\build_log.txt"
set "VENDOR=%ROOT%\vendor\delphiplugintemplate\Source"
set "LIBS=%BDS%\lib\win64\release"
set "NS=System;Xml;Data;Datasnap;Web;Soap;Winapi;Vcl;Vcl.Imaging;Vcl.Touch;Vcl.Samples;Vcl.Shell;System.Win;Data.Win;Datasnap.Win;Web.Win;Soap.Win;Xml.Win"
set "SRC=%ROOT%\src\Core;%ROOT%\src\Plugin;%ROOT%\src\UI;%VENDOR%\Units\Common;%VENDOR%\Forms\Common"
set "INC=%SRC%;%VENDOR%\Include"

if not exist "%OUT%" mkdir "%OUT%"
if not exist "%OUT%\dcu" mkdir "%OUT%\dcu"
if exist "%LOG%" del "%LOG%"

set "FAIL=0"
if /i "%WHAT%"=="plugin" call :plugin
if /i "%WHAT%"=="tests" call :tests
if /i "%WHAT%"=="all" call :plugin
if /i "%WHAT%"=="all" call :tests

type "%LOG%"
if "%FAIL%"=="0" (
  echo === BUILD OK ===
  exit /b 0
)
echo === BUILD FALHOU - ver %LOG% ===
exit /b 1

:plugin
echo === Compilando a DLL (Win64) === >> "%LOG%"
if not exist "%OUT%\dcu\plugin" mkdir "%OUT%\dcu\plugin"
dcc64 -Q -B -GD -E"%OUT%" -N0"%OUT%\dcu\plugin" -NS"%NS%" -U"%LIBS%;%SRC%" -I"%INC%" -R"%SRC%" "%ROOT%\src\MyFormatView.dpr" >> "%LOG%" 2>&1
if errorlevel 1 set "FAIL=1"
exit /b 0

:tests
echo === Compilando os testes (Win64) === >> "%LOG%"
if not exist "%OUT%\dcu\tests" mkdir "%OUT%\dcu\tests"
dcc64 -Q -B -E"%OUT%" -N0"%OUT%\dcu\tests" -NS"%NS%" -U"%LIBS%;%BDS%\source\DUnitX;%ROOT%\src\Core;%ROOT%\src\Plugin;%ROOT%\src\UI;%ROOT%\tests" -I"%BDS%\source\DUnitX;%ROOT%\src\Core" "%ROOT%\tests\MyFormatView.Tests.dpr" >> "%LOG%" 2>&1
if errorlevel 1 (
  set "FAIL=1"
  exit /b 0
)
echo === Executando os testes === >> "%LOG%"
"%OUT%\MyFormatView.Tests.exe" >> "%LOG%" 2>&1
if errorlevel 1 set "FAIL=1"
exit /b 0

:norsvars
echo ERRO: rsvars.bat nao encontrado em "%RSVARS%"
exit /b 2
