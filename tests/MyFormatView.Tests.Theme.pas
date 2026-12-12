unit MyFormatView.Tests.Theme;

interface

uses
  System.SysUtils,
  DUnitX.TestFramework,
  MyFormatView.Core.Labels,
  MyFormatView.UI.Theme;

type
  [TestFixture]
  TThemeTests = class
  public
    [Test]
    procedure Test_Luminance_Black_IsZero;
    [Test]
    procedure Test_Luminance_White_Is255;
    [Test]
    procedure Test_Luminance_GreenIsBrighterThanBlue;
    [Test]
    procedure Test_Blend_ZeroPercent_ReturnsFirst;
    [Test]
    procedure Test_Blend_HundredPercent_ReturnsSecond;
    [Test]
    procedure Test_Blend_Half_IsTheMidpointOfEachChannel;
    [Test]
    procedure Test_Blend_KeepsChannelsApart;
    [Test]
    procedure Test_Blend_PercentOutOfRange_IsClamped;
    [Test]
    procedure Test_IsDark_LightTextOnDarkBackground_IsTrue;
    [Test]
    procedure Test_IsDark_DarkTextOnLightBackground_IsFalse;
    [Test]
    procedure Test_Plain_IsDarkTextOnLightBackgroundWithoutFont;
    [Test]
    procedure Test_ColorOf_WithoutRoleColors_IsForegroundForEveryRole;
    [Test]
    procedure Test_ColorOf_WithRoleColors_IsTheColorOfTheRole;
  end;

implementation

const
  C_BLACK = $000000;
  C_WHITE = $FFFFFF;
  C_NAVY = $301008;

procedure TThemeTests.Test_Luminance_Black_IsZero;
begin
  Assert.AreEqual(0, TColorMath.Luminance(C_BLACK));
end;

procedure TThemeTests.Test_Luminance_White_Is255;
begin
  Assert.AreEqual(255, TColorMath.Luminance(C_WHITE));
end;

procedure TThemeTests.Test_Luminance_GreenIsBrighterThanBlue;
begin
  { COLORREF é $00BBGGRR: $FF00 é verde puro, $FF0000 é azul puro. }
  Assert.IsTrue(TColorMath.Luminance($00FF00) > TColorMath.Luminance($FF0000));
end;

procedure TThemeTests.Test_Blend_ZeroPercent_ReturnsFirst;
begin
  Assert.AreEqual($123456, TColorMath.Blend($123456, $ABCDEF, 0));
end;

procedure TThemeTests.Test_Blend_HundredPercent_ReturnsSecond;
begin
  Assert.AreEqual($ABCDEF, TColorMath.Blend($123456, $ABCDEF, 100));
end;

procedure TThemeTests.Test_Blend_Half_IsTheMidpointOfEachChannel;
begin
  Assert.AreEqual($7F7F7F, TColorMath.Blend(C_BLACK, C_WHITE, 50));
end;

procedure TThemeTests.Test_Blend_KeepsChannelsApart;
begin
  { Vermelho puro ($0000FF) com 50% de azul puro ($FF0000): o verde continua em zero; o vermelho cai e o azul sobe. }
  Assert.AreEqual($7F0080, TColorMath.Blend($0000FF, $FF0000, 50));
end;

procedure TThemeTests.Test_Blend_PercentOutOfRange_IsClamped;
begin
  Assert.AreEqual($ABCDEF, TColorMath.Blend($123456, $ABCDEF, 250));
  Assert.AreEqual($123456, TColorMath.Blend($123456, $ABCDEF, -40));
end;

procedure TThemeTests.Test_IsDark_LightTextOnDarkBackground_IsTrue;
var
  LTheme: TPanelTheme;
begin
  LTheme := TPanelTheme.Plain;
  LTheme.Background := C_NAVY;
  LTheme.Foreground := $F0F0F0;
  Assert.IsTrue(LTheme.IsDark);
end;

procedure TThemeTests.Test_IsDark_DarkTextOnLightBackground_IsFalse;
var
  LTheme: TPanelTheme;
begin
  LTheme := TPanelTheme.Plain;
  LTheme.Background := $F8F8F8;
  LTheme.Foreground := $202020;
  Assert.IsFalse(LTheme.IsDark);
end;

procedure TThemeTests.Test_Plain_IsDarkTextOnLightBackgroundWithoutFont;
var
  LTheme: TPanelTheme;
begin
  LTheme := TPanelTheme.Plain;
  Assert.AreEqual(Format('%x|%x|%s|%d', [C_WHITE, C_BLACK, '', 0]),
    Format('%x|%x|%s|%d', [LTheme.Background, LTheme.Foreground, LTheme.FontName, LTheme.FontSize]));
end;

procedure TThemeTests.Test_ColorOf_WithoutRoleColors_IsForegroundForEveryRole;
var
  LTheme: TPanelTheme;
  LRole: TLabelRole;
begin
  LTheme := TPanelTheme.Plain;
  LTheme.Foreground := $F8F8F8;
  for LRole := Low(TLabelRole) to High(TLabelRole) do
    Assert.AreEqual($F8F8F8, LTheme.ColorOf(LRole));
end;

procedure TThemeTests.Test_ColorOf_WithRoleColors_IsTheColorOfTheRole;
var
  LTheme: TPanelTheme;
  LRole: TLabelRole;
begin
  LTheme := TPanelTheme.Plain;
  LTheme.Foreground := $F8F8F8;
  LTheme.HasRoleColors := True;
  for LRole := Low(TLabelRole) to High(TLabelRole) do
    LTheme.RoleColors[LRole] := $100 * (Ord(LRole) + 1);
  Assert.AreEqual(Format('%x|%x|%x', [$100, $400, $700]),
    Format('%x|%x|%x', [LTheme.ColorOf(lrText), LTheme.ColorOf(lrString), LTheme.ColorOf(lrOperator)]));
end;

initialization
  TDUnitX.RegisterTestFixture(TThemeTests);

end.
