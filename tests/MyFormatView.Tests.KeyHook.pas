unit MyFormatView.Tests.KeyHook;

interface

uses
  DUnitX.TestFramework,
  MyFormatView.Plugin.KeyHook;

type
  [TestFixture]
  TKeyRuleTests = class
  public
    [Test]
    procedure Test_IsPlain_ExpectedKeyAlone_IsTrue;
    [Test]
    procedure Test_IsPlain_OtherKey_IsFalse;
    [Test]
    procedure Test_IsPlain_WithCtrl_IsFalse;
    [Test]
    procedure Test_IsPlain_WithAlt_IsFalse;
    [Test]
    procedure Test_IsPlain_WithShift_IsFalse;
    [Test]
    procedure Test_IsPlain_WithWindowsKey_IsFalse;

    [Test]
    procedure Test_IsAutoRepeat_FirstPress_IsFalse;
    [Test]
    procedure Test_IsAutoRepeat_KeyHeldDown_IsTrue;
    [Test]
    procedure Test_IsAutoRepeat_OtherBitsSet_FirstPressStillFalse;

    [Test]
    procedure Test_MenuTextEndsWith_NameAndShortcut_IsTrue;
    [Test]
    procedure Test_MenuTextEndsWith_IgnoresCase;
    [Test]
    procedure Test_MenuTextEndsWith_ShortcutWithModifier_IsFalse;
    [Test]
    procedure Test_MenuTextEndsWith_OtherKeyWithSameSuffix_IsFalse;
    [Test]
    procedure Test_MenuTextEndsWith_NoShortcut_IsFalse;
    [Test]
    procedure Test_MenuTextEndsWith_EmptyText_IsFalse;
    [Test]
    procedure Test_MenuTextEndsWith_NameContainingTheKey_IsFalse;
  end;

implementation

const
  C_VK_F8 = $77;
  C_VK_F9 = $78;

procedure TKeyRuleTests.Test_IsPlain_ExpectedKeyAlone_IsTrue;
begin
  Assert.IsTrue(TKeyRule.IsPlain(C_VK_F8, C_VK_F8, False, False, False, False));
end;

procedure TKeyRuleTests.Test_IsPlain_OtherKey_IsFalse;
begin
  Assert.IsFalse(TKeyRule.IsPlain(C_VK_F9, C_VK_F8, False, False, False, False));
end;

procedure TKeyRuleTests.Test_IsPlain_WithCtrl_IsFalse;
begin
  Assert.IsFalse(TKeyRule.IsPlain(C_VK_F8, C_VK_F8, True, False, False, False));
end;

procedure TKeyRuleTests.Test_IsPlain_WithAlt_IsFalse;
begin
  Assert.IsFalse(TKeyRule.IsPlain(C_VK_F8, C_VK_F8, False, True, False, False));
end;

procedure TKeyRuleTests.Test_IsPlain_WithShift_IsFalse;
begin
  Assert.IsFalse(TKeyRule.IsPlain(C_VK_F8, C_VK_F8, False, False, True, False));
end;

procedure TKeyRuleTests.Test_IsPlain_WithWindowsKey_IsFalse;
begin
  Assert.IsFalse(TKeyRule.IsPlain(C_VK_F8, C_VK_F8, False, False, False, True));
end;

procedure TKeyRuleTests.Test_IsAutoRepeat_FirstPress_IsFalse;
begin
  Assert.IsFalse(TKeyRule.IsAutoRepeat($00420001));
end;

procedure TKeyRuleTests.Test_IsAutoRepeat_KeyHeldDown_IsTrue;
begin
  Assert.IsTrue(TKeyRule.IsAutoRepeat($40420001));
end;

procedure TKeyRuleTests.Test_IsAutoRepeat_OtherBitsSet_FirstPressStillFalse;
begin
  { Bits 0-15 (repetições), 16-23 (scan code), 24 (tecla estendida) e 29 (Alt) não são o bit 30. }
  Assert.IsFalse(TKeyRule.IsAutoRepeat($3FFFFFFF));
end;

procedure TKeyRuleTests.Test_MenuTextEndsWith_NameAndShortcut_IsTrue;
begin
  Assert.IsTrue(TKeyRule.MenuTextEndsWith('Formatar'#9'F8', 'F8'));
end;

procedure TKeyRuleTests.Test_MenuTextEndsWith_IgnoresCase;
begin
  Assert.IsTrue(TKeyRule.MenuTextEndsWith('Formatar'#9'f8', 'F8'));
end;

procedure TKeyRuleTests.Test_MenuTextEndsWith_ShortcutWithModifier_IsFalse;
begin
  Assert.IsFalse(TKeyRule.MenuTextEndsWith('Formatar'#9'Ctrl+F8', 'F8'));
end;

procedure TKeyRuleTests.Test_MenuTextEndsWith_OtherKeyWithSameSuffix_IsFalse;
begin
  Assert.IsFalse(TKeyRule.MenuTextEndsWith('Formatar'#9'Shift+F8', 'F8'));
end;

procedure TKeyRuleTests.Test_MenuTextEndsWith_NoShortcut_IsFalse;
begin
  Assert.IsFalse(TKeyRule.MenuTextEndsWith('Formatar', 'F8'));
end;

procedure TKeyRuleTests.Test_MenuTextEndsWith_EmptyText_IsFalse;
begin
  Assert.IsFalse(TKeyRule.MenuTextEndsWith('', 'F8'));
end;

procedure TKeyRuleTests.Test_MenuTextEndsWith_NameContainingTheKey_IsFalse;
begin
  { O que vale é o que vem depois da tabulação, não o fim do nome. }
  Assert.IsFalse(TKeyRule.MenuTextEndsWith('Ir para F8', 'F8'));
end;

initialization
  TDUnitX.RegisterTestFixture(TKeyRuleTests);

end.
