unit MyFormatView.Tests.Json;

interface

uses
  System.SysUtils,
  DUnitX.TestFramework,
  MyFormatView.Core.Nodes,
  MyFormatView.Core.Parser;

type
  [TestFixture]
  TJsonTests = class
  strict private
    FProcessor: IDocumentProcessor;
    function ParseText(const AText: string): TParseResult;
    function FormatText(const AText: string): string; overload;
    function FormatText(const AText: string; const AOptions: TFormatOptions): string; overload;
    function Slice(const AText: string; AStart, AEnd: NativeInt): string;
  public
    [Setup]
    procedure Setup;

    [Test]
    procedure Test_Parse_ValidObject_Succeeds;
    [Test]
    procedure Test_Parse_ScalarRoot_Succeeds;
    [Test]
    procedure Test_Parse_Literals_Succeed;
    [Test]
    procedure Test_Parse_Utf8Bom_IsAccepted;
    [Test]
    procedure Test_Parse_ArrayOfObjects_CreatesOneNodePerKeyAndItem;
    [Test]
    procedure Test_Parse_ArrayItem_RecordsItemIndexAndParent;
    [Test]
    procedure Test_Parse_MemberKey_NameRangeCoversKeyText;
    [Test]
    procedure Test_Parse_ScalarArrayItem_NameRangeCoversToken;
    [Test]
    procedure Test_Parse_ObjectArrayItem_NameRangeIsOpeningBrace;
    [Test]
    procedure Test_Parse_Member_RangeCoversKeyThroughValue;
    [Test]
    procedure Test_Parse_Object_ReportsChildCount;
    [Test]
    procedure Test_Parse_TrailingComma_ReportsLineAndColumn;
    [Test]
    procedure Test_Parse_MissingColon_Fails;
    [Test]
    procedure Test_Parse_UnterminatedString_Fails;
    [Test]
    procedure Test_Parse_ContentAfterRoot_Fails;
    [Test]
    procedure Test_Parse_NumberWithLeadingZero_Fails;
    [Test]
    procedure Test_Parse_InvalidEscape_Fails;
    [Test]
    procedure Test_Parse_MisspelledLiteral_Fails;
    [Test]
    procedure Test_Parse_ExtremeNesting_FailsWithoutCrash;
    [Test]
    procedure Test_Parse_MaxDepth_Succeeds;
    [Test]
    procedure Test_Parse_OneLevelBeyondMaxDepth_Fails;

    [Test]
    procedure Test_Format_CompactObject_IndentsMembers;
    [Test]
    procedure Test_Format_EmptyContainers_StayOnOneLine;
    [Test]
    procedure Test_Format_NumberLiterals_ArePreserved;
    [Test]
    procedure Test_Format_Escapes_ArePreserved;
    [Test]
    procedure Test_Format_DuplicateKeys_KeepOrderAndAll;
    [Test]
    procedure Test_Format_Accents_ArePreserved;
    [Test]
    procedure Test_Format_Twice_ProducesSameText;
    [Test]
    procedure Test_Format_Content_OnlyWhitespaceChanges;
    [Test]
    procedure Test_Format_WithLfStyle_UsesOnlyLf;
    [Test]
    procedure Test_Format_WithCrLfStyle_UsesCrLf;
    [Test]
    procedure Test_Format_WithTabs_IndentsWithTabs;
    [Test]
    procedure Test_Format_WithFourSpaces_IndentsWithFourSpaces;
    [Test]
    procedure Test_Format_SourceWithFinalNewline_KeepsIt;
    [Test]
    procedure Test_Format_SourceWithoutFinalNewline_DoesNotAddOne;
    [Test]
    procedure Test_Format_LeadingBlankLines_AreDropped;
    [Test]
    procedure Test_Format_InvalidSource_FailsWithoutOutput;
    [Test]
    procedure Test_Format_ThenParse_NameRangesPointAtKeys;
  end;

implementation

uses
  MyFormatView.Core.Json,
  MyFormatView.Tests.Support;

procedure TJsonTests.Setup;
begin
  FProcessor := TJsonProcessor.Create;
end;

function TJsonTests.ParseText(const AText: string): TParseResult;
begin
  Result := FProcessor.Parse(ToBytes(AText));
end;

function TJsonTests.FormatText(const AText: string; const AOptions: TFormatOptions): string;
var
  LResult: TFormatResult;
begin
  LResult := FProcessor.Format(ToBytes(AText), AOptions);
  Result := ToText(LResult.Output);
end;

function TJsonTests.FormatText(const AText: string): string;
begin
  Result := FormatText(AText, LfOptions);
end;

function TJsonTests.Slice(const AText: string; AStart, AEnd: NativeInt): string;
var
  LBytes: TBytes;
begin
  LBytes := ToBytes(AText);
  Result := ToText(Copy(LBytes, AStart, AEnd - AStart));
end;

{ Parse }

procedure TJsonTests.Test_Parse_ValidObject_Succeeds;
begin
  Assert.IsTrue(ParseText('{"a":1}').Success);
end;

procedure TJsonTests.Test_Parse_ScalarRoot_Succeeds;
begin
  Assert.IsTrue(ParseText('"abc"').Success);
end;

procedure TJsonTests.Test_Parse_Literals_Succeed;
begin
  Assert.IsTrue(ParseText('[true,false,null,-1.5e+3,0]').Success);
end;

procedure TJsonTests.Test_Parse_Utf8Bom_IsAccepted;
var
  LBytes: TBytes;
begin
  LBytes := TBytes.Create($EF, $BB, $BF, Ord('['), Ord(']'));
  Assert.IsTrue(FProcessor.Parse(LBytes).Success);
end;

procedure TJsonTests.Test_Parse_ArrayOfObjects_CreatesOneNodePerKeyAndItem;
begin
  { raiz, itens, [0], id, [1], id }
  Assert.AreEqual(6, ParseText('{"itens":[{"id":1},{"id":2}]}').Tree.Count);
end;

procedure TJsonTests.Test_Parse_ArrayItem_RecordsItemIndexAndParent;
var
  LTree: TDocTree;
begin
  LTree := ParseText('{"itens":[{"id":1},{"id":2}]}').Tree;
  Assert.AreEqual('1:1:1', Format('%d:%d:%d', [LTree[4].ItemIndex, LTree[4].Parent, LTree[2].Parent]));
end;

procedure TJsonTests.Test_Parse_MemberKey_NameRangeCoversKeyText;
var
  LTree: TDocTree;
begin
  LTree := ParseText('{"abc":1}').Tree;
  Assert.AreEqual('abc', Slice('{"abc":1}', LTree[1].NameStart, LTree[1].NameEnd));
end;

procedure TJsonTests.Test_Parse_ScalarArrayItem_NameRangeCoversToken;
var
  LTree: TDocTree;
begin
  LTree := ParseText('[10,"x"]').Tree;
  Assert.AreEqual('"x"', Slice('[10,"x"]', LTree[2].NameStart, LTree[2].NameEnd));
end;

procedure TJsonTests.Test_Parse_ObjectArrayItem_NameRangeIsOpeningBrace;
var
  LTree: TDocTree;
begin
  LTree := ParseText('[{"a":1}]').Tree;
  Assert.AreEqual('{', Slice('[{"a":1}]', LTree[1].NameStart, LTree[1].NameEnd));
end;

procedure TJsonTests.Test_Parse_Member_RangeCoversKeyThroughValue;
var
  LTree: TDocTree;
begin
  LTree := ParseText('{"a":[1,2]}').Tree;
  Assert.AreEqual('"a":[1,2]', Slice('{"a":[1,2]}', LTree[1].RangeStart, LTree[1].RangeEnd));
end;

procedure TJsonTests.Test_Parse_Object_ReportsChildCount;
begin
  Assert.AreEqual(2, ParseText('{"a":1,"b":2}').Tree[0].ChildCount);
end;

procedure TJsonTests.Test_Parse_TrailingComma_ReportsLineAndColumn;
var
  LResult: TParseResult;
begin
  LResult := ParseText('{'#10'  "a": 1,'#10'}');
  Assert.AreEqual('3:1', Format('%d:%d', [LResult.Error.Line, LResult.Error.Column]));
end;

procedure TJsonTests.Test_Parse_MissingColon_Fails;
begin
  Assert.IsFalse(ParseText('{"a" 1}').Success);
end;

procedure TJsonTests.Test_Parse_UnterminatedString_Fails;
begin
  Assert.IsFalse(ParseText('{"a":"abc}').Success);
end;

procedure TJsonTests.Test_Parse_ContentAfterRoot_Fails;
begin
  Assert.IsFalse(ParseText('{} x').Success);
end;

procedure TJsonTests.Test_Parse_NumberWithLeadingZero_Fails;
begin
  Assert.IsFalse(ParseText('[01]').Success);
end;

procedure TJsonTests.Test_Parse_InvalidEscape_Fails;
begin
  Assert.IsFalse(ParseText('["\q"]').Success);
end;

procedure TJsonTests.Test_Parse_MisspelledLiteral_Fails;
begin
  Assert.IsFalse(ParseText('[tru]').Success);
end;

procedure TJsonTests.Test_Parse_ExtremeNesting_FailsWithoutCrash;
begin
  Assert.IsFalse(ParseText(StringOfChar('[', 200000)).Success);
end;

procedure TJsonTests.Test_Parse_MaxDepth_Succeeds;
begin
  Assert.IsTrue(ParseText(StringOfChar('[', C_MAX_DEPTH) + StringOfChar(']', C_MAX_DEPTH)).Success);
end;

procedure TJsonTests.Test_Parse_OneLevelBeyondMaxDepth_Fails;
begin
  Assert.IsFalse(ParseText(StringOfChar('[', C_MAX_DEPTH + 1) + StringOfChar(']', C_MAX_DEPTH + 1)).Success);
end;

{ Format }

procedure TJsonTests.Test_Format_CompactObject_IndentsMembers;
begin
  Assert.AreEqual(
    JoinLf(['{', '  "a": 1,', '  "b": [', '    1,', '    2', '  ]', '}']),
    FormatText('{"a":1,"b":[1,2]}'));
end;

procedure TJsonTests.Test_Format_EmptyContainers_StayOnOneLine;
begin
  Assert.AreEqual(
    JoinLf(['{', '  "a": {},', '  "b": []', '}']),
    FormatText('{ "a" : { } , "b" : [  ] }'));
end;

procedure TJsonTests.Test_Format_NumberLiterals_ArePreserved;
begin
  Assert.AreEqual(
    JoinLf(['[', '  1.0,', '  1e10,', '  -0.5E+3,', '  0', ']']),
    FormatText('[1.0,1e10,-0.5E+3,0]'));
end;

procedure TJsonTests.Test_Format_Escapes_ArePreserved;
begin
  Assert.AreEqual(
    JoinLf(['{', '  "k": "café \"q\" \\ \n"', '}']),
    FormatText('{"k":"café \"q\" \\ \n"}'));
end;

procedure TJsonTests.Test_Format_DuplicateKeys_KeepOrderAndAll;
begin
  Assert.AreEqual(
    JoinLf(['{', '  "a": 1,', '  "a": 2,', '  "b": 0,', '  "a": 3', '}']),
    FormatText('{"a":1,"a":2,"b":0,"a":3}'));
end;

procedure TJsonTests.Test_Format_Accents_ArePreserved;
begin
  Assert.AreEqual(
    JoinLf(['{', '  "nome": "João Çé"', '}']),
    FormatText('{"nome":"João Çé"}'));
end;

procedure TJsonTests.Test_Format_Twice_ProducesSameText;
var
  LFirst: string;
begin
  LFirst := FormatText('{"a":[1,{"b":null},[]],"c":{"d":"x y"}}');
  Assert.AreEqual(LFirst, FormatText(LFirst));
end;

procedure TJsonTests.Test_Format_Content_OnlyWhitespaceChanges;
const
  C_SOURCE = '{"a" : [1, 2.50, "x  y", {"k":true}], "b":{"c":null}, "d":"\"q\" , :"}';
begin
  Assert.AreEqual(StripJsonWhitespace(C_SOURCE), StripJsonWhitespace(FormatText(C_SOURCE)));
end;

procedure TJsonTests.Test_Format_WithLfStyle_UsesOnlyLf;
begin
  Assert.AreEqual(0, Pos(#13, FormatText('{"a":[1,2]}')));
end;

procedure TJsonTests.Test_Format_WithCrLfStyle_UsesCrLf;
begin
  Assert.AreEqual('{'#13#10'  "a": 1'#13#10'}', FormatText('{"a":1}', TFormatOptions.Standard));
end;

procedure TJsonTests.Test_Format_WithTabs_IndentsWithTabs;
var
  LOptions: TFormatOptions;
begin
  LOptions := LfOptions;
  LOptions.UseTabs := True;
  Assert.AreEqual('{'#10#9'"a": 1'#10'}', FormatText('{"a":1}', LOptions));
end;

procedure TJsonTests.Test_Format_WithFourSpaces_IndentsWithFourSpaces;
var
  LOptions: TFormatOptions;
begin
  LOptions := LfOptions;
  LOptions.IndentWidth := 4;
  Assert.AreEqual('{'#10'    "a": 1'#10'}', FormatText('{"a":1}', LOptions));
end;

procedure TJsonTests.Test_Format_SourceWithFinalNewline_KeepsIt;
begin
  Assert.AreEqual('{'#10'  "a": 1'#10'}'#10, FormatText('{"a":1}'#13#10));
end;

procedure TJsonTests.Test_Format_SourceWithoutFinalNewline_DoesNotAddOne;
begin
  Assert.AreEqual('{'#10'  "a": 1'#10'}', FormatText('{"a":1}'));
end;

procedure TJsonTests.Test_Format_LeadingBlankLines_AreDropped;
begin
  Assert.AreEqual('[]', FormatText(#13#10#13#10'  []'));
end;

procedure TJsonTests.Test_Format_InvalidSource_FailsWithoutOutput;
var
  LResult: TFormatResult;
begin
  LResult := FProcessor.Format(ToBytes('{"a":,}'), LfOptions);
  Assert.IsFalse(LResult.Success or (Length(LResult.Output) > 0));
end;

procedure TJsonTests.Test_Format_ThenParse_NameRangesPointAtKeys;
var
  LText: string;
  LTree: TDocTree;
begin
  LText := FormatText('{"a":{"bb":1}}');
  LTree := ParseText(LText).Tree;
  Assert.AreEqual('bb', Slice(LText, LTree[2].NameStart, LTree[2].NameEnd));
end;

initialization
  TDUnitX.RegisterTestFixture(TJsonTests);

end.
