program MyFormatView.Tests;

{$APPTYPE CONSOLE}
{$STRONGLINKTYPES ON}

uses
  System.SysUtils,
  DUnitX.Loggers.Console,
  DUnitX.TestFramework,
  MyFormatView.Core.Nodes in '..\src\Core\MyFormatView.Core.Nodes.pas',
  MyFormatView.Core.Parser in '..\src\Core\MyFormatView.Core.Parser.pas',
  MyFormatView.Core.Detector in '..\src\Core\MyFormatView.Core.Detector.pas',
  MyFormatView.Core.Locator in '..\src\Core\MyFormatView.Core.Locator.pas',
  MyFormatView.Core.Json in '..\src\Core\MyFormatView.Core.Json.pas',
  MyFormatView.Core.Xml in '..\src\Core\MyFormatView.Core.Xml.pas',
  MyFormatView.Core.Service in '..\src\Core\MyFormatView.Core.Service.pas',
  MyFormatView.Core.Labels in '..\src\Core\MyFormatView.Core.Labels.pas',
  MyFormatView.Core.Snapshot in '..\src\Core\MyFormatView.Core.Snapshot.pas',
  MyFormatView.Plugin.AltClick in '..\src\Plugin\MyFormatView.Plugin.AltClick.pas',
  MyFormatView.Plugin.CtrlClick in '..\src\Plugin\MyFormatView.Plugin.CtrlClick.pas',
  MyFormatView.Plugin.KeyHook in '..\src\Plugin\MyFormatView.Plugin.KeyHook.pas',
  MyFormatView.Plugin.Session in '..\src\Plugin\MyFormatView.Plugin.Session.pas',
  MyFormatView.UI.Theme in '..\src\UI\MyFormatView.UI.Theme.pas',
  MyFormatView.Tests.Support in 'MyFormatView.Tests.Support.pas',
  MyFormatView.Tests.AltClick in 'MyFormatView.Tests.AltClick.pas',
  MyFormatView.Tests.CtrlClick in 'MyFormatView.Tests.CtrlClick.pas',
  MyFormatView.Tests.KeyHook in 'MyFormatView.Tests.KeyHook.pas',
  MyFormatView.Tests.Theme in 'MyFormatView.Tests.Theme.pas',
  MyFormatView.Tests.Session in 'MyFormatView.Tests.Session.pas',
  MyFormatView.Tests.Labels in 'MyFormatView.Tests.Labels.pas',
  MyFormatView.Tests.Service in 'MyFormatView.Tests.Service.pas',
  MyFormatView.Tests.Detector in 'MyFormatView.Tests.Detector.pas',
  MyFormatView.Tests.Locator in 'MyFormatView.Tests.Locator.pas',
  MyFormatView.Tests.Json in 'MyFormatView.Tests.Json.pas',
  MyFormatView.Tests.Xml in 'MyFormatView.Tests.Xml.pas';

var
  GRunner: ITestRunner;
  GResults: IRunResults;
  GLogger: ITestLogger;

begin
  try
    TDUnitX.CheckCommandLine;
    GRunner := TDUnitX.CreateRunner;
    GRunner.UseRTTI := True;
    GRunner.FailsOnNoAsserts := True;
    GLogger := TDUnitXConsoleLogger.Create(True);
    GRunner.AddLogger(GLogger);
    GResults := GRunner.Execute;
    if not GResults.AllPassed then
      System.ExitCode := 1;
  except
    on LError: Exception do
    begin
      Writeln(LError.ClassName, ': ', LError.Message);
      System.ExitCode := 2;
    end;
  end;
end.
