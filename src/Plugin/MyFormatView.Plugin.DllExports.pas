{
  Copyright 2008 Damjan Zobo Cvetko

  This program is free software; you can redistribute it and/or modify
  it under the terms of the GNU General Public License as published by
  the Free Software Foundation; either version 2 of the License, or
  (at your option) any later version.

  This program is distributed in the hope that it will be useful,
  but WITHOUT ANY WARRANTY; without even the implied warranty of
  MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
  GNU General Public License for more details.

  You should have received a copy of the GNU General Public License along
  with this program; if not, write to the Free Software Foundation, Inc.,
  51 Franklin Street, Fifth Floor, Boston, MA 02110-1301 USA.
}

{ Adaptado de DLLExports.pas do delphiplugintemplate (tag api-v5.5.6): as seis funções que o Notepad++ procura na
  DLL, agora apontando para TMyFormatViewPlugin e sem deixar nenhuma exceção atravessar a fronteira com o editor. }
unit MyFormatView.Plugin.DllExports;

interface

uses
  Winapi.Messages,
  Winapi.Windows,
  NppPlugin;

{ Os nomes exportados precisam ser exatamente estes: Pascal ignora maiúsculas, a DLL não. }
function isUnicode: BOOL; cdecl;
function getName: NppPChar; cdecl;
function getFuncsArray(var nFuncs: Integer): Pointer; cdecl;
function messageProc(Msg: Integer; _wParam: WPARAM; _lParam: LPARAM): LRESULT; cdecl;
procedure setInfo(NppData: TNppData); cdecl;
procedure beNotified(Msg: PSciNotification); cdecl;
procedure DLLEntryPoint(dwReason: DWORD);

implementation

uses
  System.SysUtils,
  MyFormatView.Plugin.Main;

procedure DLLEntryPoint(dwReason: DWORD);
begin
  case dwReason of
    DLL_PROCESS_ATTACH: TMyFormatViewPlugin.Attach;
    DLL_PROCESS_DETACH: TMyFormatViewPlugin.Detach;
  end;
end;

function isUnicode: BOOL;
begin
  Result := True;
end;

function getName: NppPChar;
begin
  Result := nil;
  try
    if TMyFormatViewPlugin.Current <> nil then
      Result := TMyFormatViewPlugin.Current.GetName;
  except
    on LError: Exception do
      TMyFormatViewPlugin.ReportFailure('getName', LError, False);
  end;
end;

function getFuncsArray(var nFuncs: Integer): Pointer;
begin
  Result := nil;
  nFuncs := 0;
  try
    if TMyFormatViewPlugin.Current <> nil then
      Result := TMyFormatViewPlugin.Current.GetFuncsArray(nFuncs);
  except
    on LError: Exception do
      TMyFormatViewPlugin.ReportFailure('getFuncsArray', LError, False);
  end;
end;

function messageProc(Msg: Integer; _wParam: WPARAM; _lParam: LPARAM): LRESULT;
var
  LMessage: TMessage;
begin
  LMessage.Msg := Msg;
  LMessage.WParam := _wParam;
  LMessage.LParam := _lParam;
  LMessage.Result := 0;
  try
    if TMyFormatViewPlugin.Current <> nil then
      TMyFormatViewPlugin.Current.MessageProc(LMessage);
  except
    on LError: Exception do
      TMyFormatViewPlugin.ReportFailure('messageProc', LError, False);
  end;
  Result := LMessage.Result;
end;

procedure setInfo(NppData: TNppData);
begin
  try
    if TMyFormatViewPlugin.Current <> nil then
      TMyFormatViewPlugin.Current.SetInfo(NppData);
  except
    on LError: Exception do
      TMyFormatViewPlugin.ReportFailure('setInfo', LError, False);
  end;
end;

procedure beNotified(Msg: PSciNotification);
begin
  try
    if TMyFormatViewPlugin.Current <> nil then
      TMyFormatViewPlugin.Current.BeNotified(Msg);
  except
    on LError: Exception do
      TMyFormatViewPlugin.ReportFailure('beNotified', LError, False);
  end;
end;

end.
