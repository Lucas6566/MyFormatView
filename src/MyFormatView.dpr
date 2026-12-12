{
  MyFormatView - plugin do Notepad++ que formata JSON e XML e mostra a estrutura do documento.

  Baseado no delphiplugintemplate (Copyright 2008 Damjan Zobo Cvetko; revisões de Robert Di Pardo).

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

library MyFormatView;

{$WEAKLINKRTTI ON}
{$RTTI EXPLICIT METHODS([]) PROPERTIES([]) FIELDS([])}
{$WARN SYMBOL_PLATFORM OFF} // o Notepad++ só roda no Windows

uses
  System.SysUtils,
  Winapi.Windows,
  NppPlugin in '..\vendor\delphiplugintemplate\Source\Units\Common\NppPlugin.pas',
  NppForms in '..\vendor\delphiplugintemplate\Source\Forms\Common\NppForms.pas' {NppForm},
  NppDockingForms in '..\vendor\delphiplugintemplate\Source\Forms\Common\NppDockingForms.pas' {NppDockingForm},
  MyFormatView.Core.Nodes in 'Core\MyFormatView.Core.Nodes.pas',
  MyFormatView.Core.Parser in 'Core\MyFormatView.Core.Parser.pas',
  MyFormatView.Core.Detector in 'Core\MyFormatView.Core.Detector.pas',
  MyFormatView.Core.Locator in 'Core\MyFormatView.Core.Locator.pas',
  MyFormatView.Core.Json in 'Core\MyFormatView.Core.Json.pas',
  MyFormatView.Core.Xml in 'Core\MyFormatView.Core.Xml.pas',
  MyFormatView.Core.Service in 'Core\MyFormatView.Core.Service.pas',
  MyFormatView.Core.Labels in 'Core\MyFormatView.Core.Labels.pas',
  MyFormatView.Core.Snapshot in 'Core\MyFormatView.Core.Snapshot.pas',
  MyFormatView.UI.Theme in 'UI\MyFormatView.UI.Theme.pas',
  MyFormatView.UI.TreePanel in 'UI\MyFormatView.UI.TreePanel.pas' {TreePanel},
  MyFormatView.Plugin.AltClick in 'Plugin\MyFormatView.Plugin.AltClick.pas',
  MyFormatView.Plugin.CtrlClick in 'Plugin\MyFormatView.Plugin.CtrlClick.pas',
  MyFormatView.Plugin.KeyHook in 'Plugin\MyFormatView.Plugin.KeyHook.pas',
  MyFormatView.Plugin.Session in 'Plugin\MyFormatView.Plugin.Session.pas',
  MyFormatView.Plugin.Editor in 'Plugin\MyFormatView.Plugin.Editor.pas',
  MyFormatView.Plugin.Main in 'Plugin\MyFormatView.Plugin.Main.pas',
  MyFormatView.Plugin.DllExports in 'Plugin\MyFormatView.Plugin.DllExports.pas';

exports
  setInfo, getName, getFuncsArray, beNotified, messageProc, isUnicode;

begin
  ReportMemoryLeaksOnShutdown := DebugHook <> 0;
  { Primeiro, atribui o procedimento a DllProc; depois o chama para refletir que a DLL está sendo carregada. }
  DllProc := @DLLEntryPoint;
  DLLEntryPoint(DLL_PROCESS_ATTACH);
end.
