unit MyFormatView.Tests.CtrlClick;

interface

uses
  DUnitX.TestFramework,
  MyFormatView.Plugin.CtrlClick;

type
  [TestFixture]
  TCtrlClickFilterTests = class
  strict private
    FFilter: TCtrlClickFilter;
  public
    [Setup]
    procedure Setup;

    [Test]
    procedure Test_IsCtrlClick_CtrlAlone_IsTrue;
    [Test]
    procedure Test_IsCtrlClick_NoModifier_IsFalse;
    [Test]
    procedure Test_IsCtrlClick_CtrlWithShift_IsFalse;
    [Test]
    procedure Test_IsCtrlClick_CtrlWithAlt_IsFalse;
    [Test]
    procedure Test_IsCtrlClick_AltAlone_IsFalse;
    [Test]
    procedure Test_Release_AfterSwallowedPress_IsSwallowed;
    [Test]
    procedure Test_Release_AfterPassedPress_IsNotSwallowed;
    [Test]
    procedure Test_Release_WithoutPress_IsNotSwallowed;
    [Test]
    procedure Test_Release_SecondReleaseAfterSwallowed_IsNotSwallowed;
    [Test]
    procedure Test_Release_AfterCancel_IsNotSwallowed;
    [Test]
    procedure Test_Release_NewPassedPressAfterSwallowed_IsNotSwallowed;
    [Test]
    procedure Test_Release_NewSwallowedPressAfterPassed_IsSwallowed;
  end;

implementation

procedure TCtrlClickFilterTests.Setup;
begin
  FFilter := Default(TCtrlClickFilter);
end;

procedure TCtrlClickFilterTests.Test_IsCtrlClick_CtrlAlone_IsTrue;
begin
  Assert.IsTrue(TCtrlClickFilter.IsCtrlClick(True, False, False));
end;

procedure TCtrlClickFilterTests.Test_IsCtrlClick_NoModifier_IsFalse;
begin
  Assert.IsFalse(TCtrlClickFilter.IsCtrlClick(False, False, False));
end;

procedure TCtrlClickFilterTests.Test_IsCtrlClick_CtrlWithShift_IsFalse;
begin
  Assert.IsFalse(TCtrlClickFilter.IsCtrlClick(True, False, True));
end;

procedure TCtrlClickFilterTests.Test_IsCtrlClick_CtrlWithAlt_IsFalse;
begin
  { Ctrl+Alt é também o AltGr de vários teclados }
  Assert.IsFalse(TCtrlClickFilter.IsCtrlClick(True, True, False));
end;

procedure TCtrlClickFilterTests.Test_IsCtrlClick_AltAlone_IsFalse;
begin
  Assert.IsFalse(TCtrlClickFilter.IsCtrlClick(False, True, False));
end;

procedure TCtrlClickFilterTests.Test_Release_AfterSwallowedPress_IsSwallowed;
begin
  FFilter.Press(True);
  Assert.IsTrue(FFilter.Release);
end;

procedure TCtrlClickFilterTests.Test_Release_AfterPassedPress_IsNotSwallowed;
begin
  FFilter.Press(False);
  Assert.IsFalse(FFilter.Release);
end;

procedure TCtrlClickFilterTests.Test_Release_WithoutPress_IsNotSwallowed;
begin
  { Um botão que subiu sem que o plugin tenha visto o clique (começou fora da janela) segue para o Scintilla }
  Assert.IsFalse(FFilter.Release);
end;

procedure TCtrlClickFilterTests.Test_Release_SecondReleaseAfterSwallowed_IsNotSwallowed;
begin
  FFilter.Press(True);
  FFilter.Release;
  Assert.IsFalse(FFilter.Release);
end;

procedure TCtrlClickFilterTests.Test_Release_AfterCancel_IsNotSwallowed;
begin
  FFilter.Press(True);
  FFilter.Cancel;
  Assert.IsFalse(FFilter.Release);
end;

procedure TCtrlClickFilterTests.Test_Release_NewPassedPressAfterSwallowed_IsNotSwallowed;
begin
  { O botão do clique anterior nunca subiu (a janela perdeu a mensagem): o clique novo manda }
  FFilter.Press(True);
  FFilter.Press(False);
  Assert.IsFalse(FFilter.Release);
end;

procedure TCtrlClickFilterTests.Test_Release_NewSwallowedPressAfterPassed_IsSwallowed;
begin
  FFilter.Press(False);
  FFilter.Press(True);
  Assert.IsTrue(FFilter.Release);
end;

initialization
  TDUnitX.RegisterTestFixture(TCtrlClickFilterTests);

end.
