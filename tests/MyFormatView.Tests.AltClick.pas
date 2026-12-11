unit MyFormatView.Tests.AltClick;

interface

uses
  DUnitX.TestFramework,
  MyFormatView.Plugin.AltClick;

type
  [TestFixture]
  TAltClickGestureTests = class
  strict private
    FGesture: TAltClickGesture;
  public
    [Setup]
    procedure Setup;

    [Test]
    procedure Test_Release_AltPressWithoutMove_IsClick;
    [Test]
    procedure Test_Release_PressWithoutAlt_IsNotClick;
    [Test]
    procedure Test_Release_AltWithCtrl_IsNotClick;
    [Test]
    procedure Test_Release_AltWithShift_IsNotClick;
    [Test]
    procedure Test_Release_MoveInsideDragTolerance_IsStillClick;
    [Test]
    procedure Test_Release_MoveBeyondDragTolerance_IsNotClick;
    [Test]
    procedure Test_Release_MoveBeyondToleranceVertically_IsNotClick;
    [Test]
    procedure Test_Release_MoveAwayAndBack_IsStillNotClick;
    [Test]
    procedure Test_Release_WithoutPress_IsNotClick;
    [Test]
    procedure Test_Release_SecondReleaseAfterClick_IsNotClick;
    [Test]
    procedure Test_Release_AfterCancel_IsNotClick;
    [Test]
    procedure Test_Release_NewPressAfterDrag_IsClickAgain;
  end;

implementation

const
  C_DRAG_SIZE = 4; { valor típico de SM_CXDRAG e SM_CYDRAG }

procedure TAltClickGestureTests.Setup;
begin
  FGesture := Default(TAltClickGesture);
end;

procedure TAltClickGestureTests.Test_Release_AltPressWithoutMove_IsClick;
begin
  FGesture.Press(10, 10, True, False, False);
  Assert.IsTrue(FGesture.Release);
end;

procedure TAltClickGestureTests.Test_Release_PressWithoutAlt_IsNotClick;
begin
  FGesture.Press(10, 10, False, False, False);
  Assert.IsFalse(FGesture.Release);
end;

procedure TAltClickGestureTests.Test_Release_AltWithCtrl_IsNotClick;
begin
  { Ctrl+Alt é também o AltGr de vários teclados }
  FGesture.Press(10, 10, True, True, False);
  Assert.IsFalse(FGesture.Release);
end;

procedure TAltClickGestureTests.Test_Release_AltWithShift_IsNotClick;
begin
  FGesture.Press(10, 10, True, False, True);
  Assert.IsFalse(FGesture.Release);
end;

procedure TAltClickGestureTests.Test_Release_MoveInsideDragTolerance_IsStillClick;
begin
  FGesture.Press(10, 10, True, False, False);
  FGesture.Move(12, 8, C_DRAG_SIZE, C_DRAG_SIZE);
  Assert.IsTrue(FGesture.Release);
end;

procedure TAltClickGestureTests.Test_Release_MoveBeyondDragTolerance_IsNotClick;
begin
  FGesture.Press(10, 10, True, False, False);
  FGesture.Move(13, 10, C_DRAG_SIZE, C_DRAG_SIZE);
  Assert.IsFalse(FGesture.Release);
end;

procedure TAltClickGestureTests.Test_Release_MoveBeyondToleranceVertically_IsNotClick;
begin
  FGesture.Press(10, 10, True, False, False);
  FGesture.Move(10, 7, C_DRAG_SIZE, C_DRAG_SIZE);
  Assert.IsFalse(FGesture.Release);
end;

procedure TAltClickGestureTests.Test_Release_MoveAwayAndBack_IsStillNotClick;
begin
  { Quem arrastou e voltou ao ponto de partida fez uma seleção, não um clique }
  FGesture.Press(10, 10, True, False, False);
  FGesture.Move(40, 10, C_DRAG_SIZE, C_DRAG_SIZE);
  FGesture.Move(10, 10, C_DRAG_SIZE, C_DRAG_SIZE);
  Assert.IsFalse(FGesture.Release);
end;

procedure TAltClickGestureTests.Test_Release_WithoutPress_IsNotClick;
begin
  Assert.IsFalse(FGesture.Release);
end;

procedure TAltClickGestureTests.Test_Release_SecondReleaseAfterClick_IsNotClick;
begin
  FGesture.Press(10, 10, True, False, False);
  FGesture.Release;
  Assert.IsFalse(FGesture.Release);
end;

procedure TAltClickGestureTests.Test_Release_AfterCancel_IsNotClick;
begin
  FGesture.Press(10, 10, True, False, False);
  FGesture.Cancel;
  Assert.IsFalse(FGesture.Release);
end;

procedure TAltClickGestureTests.Test_Release_NewPressAfterDrag_IsClickAgain;
begin
  FGesture.Press(10, 10, True, False, False);
  FGesture.Move(50, 50, C_DRAG_SIZE, C_DRAG_SIZE);
  FGesture.Release;
  FGesture.Press(30, 30, True, False, False);
  Assert.IsTrue(FGesture.Release);
end;

initialization
  TDUnitX.RegisterTestFixture(TAltClickGestureTests);

end.
