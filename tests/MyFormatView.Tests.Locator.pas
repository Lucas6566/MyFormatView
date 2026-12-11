unit MyFormatView.Tests.Locator;

interface

uses
  DUnitX.TestFramework,
  MyFormatView.Core.Nodes;

type
  // Documento usado: {"a":{"b":1},"c":2}  (19 bytes, posições 0 a 18)
  // Nós: 0 raiz [0,19)   1 "a" [1,12)   2 "b" [6,11)   3 "c" [13,18)
  [TestFixture]
  TLocatorTests = class
  strict private
    FTree: TDocTree;
  public
    [Setup]
    procedure Setup;
    [Test]
    procedure Test_FindDeepest_OnInnerValue_ReturnsInnermostNode;
    [Test]
    procedure Test_FindDeepest_OnKeyText_ReturnsMember;
    [Test]
    procedure Test_FindDeepest_OnSeparatorBetweenMembers_ReturnsParentContainer;
    [Test]
    procedure Test_FindDeepest_OnLastMember_ReturnsThatMember;
    [Test]
    procedure Test_FindDeepest_OnClosingBrace_ReturnsRoot;
    [Test]
    procedure Test_FindDeepest_AfterDocumentEnd_ReturnsNone;
    [Test]
    procedure Test_FindDeepest_BeforeFirstNode_ReturnsNone;
    [Test]
    procedure Test_FindDeepest_WithEmptyTree_ReturnsNone;
  end;

implementation

uses
  System.SysUtils,
  MyFormatView.Core.Json,
  MyFormatView.Core.Locator,
  MyFormatView.Core.Parser,
  MyFormatView.Tests.Support;

procedure TLocatorTests.Setup;
var
  LProcessor: IDocumentProcessor;
begin
  LProcessor := TJsonProcessor.Create;
  FTree := LProcessor.Parse(ToBytes('{"a":{"b":1},"c":2}')).Tree;
end;

procedure TLocatorTests.Test_FindDeepest_OnInnerValue_ReturnsInnermostNode;
begin
  Assert.AreEqual(2, TNodeLocator.FindDeepest(FTree, 10));
end;

procedure TLocatorTests.Test_FindDeepest_OnKeyText_ReturnsMember;
begin
  Assert.AreEqual(1, TNodeLocator.FindDeepest(FTree, 3));
end;

procedure TLocatorTests.Test_FindDeepest_OnSeparatorBetweenMembers_ReturnsParentContainer;
begin
  Assert.AreEqual(0, TNodeLocator.FindDeepest(FTree, 12));
end;

procedure TLocatorTests.Test_FindDeepest_OnLastMember_ReturnsThatMember;
begin
  Assert.AreEqual(3, TNodeLocator.FindDeepest(FTree, 17));
end;

procedure TLocatorTests.Test_FindDeepest_OnClosingBrace_ReturnsRoot;
begin
  Assert.AreEqual(0, TNodeLocator.FindDeepest(FTree, 18));
end;

procedure TLocatorTests.Test_FindDeepest_AfterDocumentEnd_ReturnsNone;
begin
  Assert.AreEqual(-1, TNodeLocator.FindDeepest(FTree, 19));
end;

procedure TLocatorTests.Test_FindDeepest_BeforeFirstNode_ReturnsNone;
var
  LProcessor: IDocumentProcessor;
  LTree: TDocTree;
begin
  LProcessor := TJsonProcessor.Create;
  LTree := LProcessor.Parse(ToBytes('  {"a":1}')).Tree;
  Assert.AreEqual(-1, TNodeLocator.FindDeepest(LTree, 0));
end;

procedure TLocatorTests.Test_FindDeepest_WithEmptyTree_ReturnsNone;
var
  LEmpty: TDocTree;
begin
  Assert.AreEqual(-1, TNodeLocator.FindDeepest(LEmpty, 5));
end;

initialization
  TDUnitX.RegisterTestFixture(TLocatorTests);

end.
