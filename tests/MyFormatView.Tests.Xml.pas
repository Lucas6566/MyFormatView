unit MyFormatView.Tests.Xml;

interface

uses
  System.SysUtils,
  DUnitX.TestFramework,
  MyFormatView.Core.Nodes,
  MyFormatView.Core.Parser;

type
  [TestFixture]
  TXmlTests = class
  strict private
    FProcessor: IDocumentProcessor;
    function ParseText(const AText: string): TParseResult;
    function FormatText(const AText: string): string; overload;
    function FormatText(const AText: string; const AOptions: TFormatOptions): string; overload;
    function Slice(const AText: string; AStart, AEnd: NativeInt): string;
    function Nest(ACount: Integer): string;
    function KindLetters(const ATree: TDocTree): string;
  public
    [Setup]
    procedure Setup;

    [Test]
    procedure Test_Parse_SelfClosingRoot_Succeeds;
    [Test]
    procedure Test_Parse_DeclarationCommentsAndDoctype_Succeed;
    [Test]
    procedure Test_Parse_Attributes_BecomeChildNodesBeforeChildElements;
    [Test]
    procedure Test_Parse_ElementName_RangeCoversTagName;
    [Test]
    procedure Test_Parse_Attribute_NameAndValueRanges;
    [Test]
    procedure Test_Parse_Element_RangeCoversStartTagThroughEndTag;
    [Test]
    procedure Test_Parse_TextOnlyElement_ValueIsTrimmedText;
    [Test]
    procedure Test_Parse_ElementWithChildElements_HasNoValue;
    [Test]
    procedure Test_Parse_SelfClosingElement_RangeEndsAfterSlashAngle;
    [Test]
    procedure Test_Parse_UnclosedElement_Fails;
    [Test]
    procedure Test_Parse_MismatchedEndTag_ReportsLineAndColumn;
    [Test]
    procedure Test_Parse_TwoRootElements_Fails;
    [Test]
    procedure Test_Parse_TextAfterRoot_Fails;
    [Test]
    procedure Test_Parse_TextBeforeRoot_Fails;
    [Test]
    procedure Test_Parse_OnlyComment_FailsWithoutRoot;
    [Test]
    procedure Test_Parse_DuplicateAttribute_Fails;
    [Test]
    procedure Test_Parse_AttributeWithoutQuotes_Fails;
    [Test]
    procedure Test_Parse_LessThanInsideAttributeValue_Fails;
    [Test]
    procedure Test_Parse_UnterminatedComment_Fails;
    [Test]
    procedure Test_Parse_UnterminatedCData_Fails;
    [Test]
    procedure Test_Parse_ExtremeNesting_FailsWithoutCrash;
    [Test]
    procedure Test_Parse_MaxDepth_Succeeds;

    [Test]
    procedure Test_Format_NestedElements_Indents;
    [Test]
    procedure Test_Format_TextOnlyElement_StaysInline;
    [Test]
    procedure Test_Format_TextWithSurroundingWhitespace_IsPreserved;
    [Test]
    procedure Test_Format_MixedContent_IsNotReindented;
    [Test]
    procedure Test_Format_XmlSpacePreserve_KeepsContent;
    [Test]
    procedure Test_Format_XmlSpacePreserve_IsInheritedByDescendants;
    [Test]
    procedure Test_Format_Attributes_AreNormalizedOnOneLine;
    [Test]
    procedure Test_Format_Comments_ArePreserved;
    [Test]
    procedure Test_Format_CData_IsPreserved;
    [Test]
    procedure Test_Format_DeclarationAndInstructions_GoOnTheirOwnLines;
    [Test]
    procedure Test_Format_Doctype_IsPreserved;
    [Test]
    procedure Test_Format_EmptyElementForms_ArePreserved;
    [Test]
    procedure Test_Format_WhitespaceOnlyElement_IsPreserved;
    [Test]
    procedure Test_Format_Accents_ArePreserved;
    [Test]
    procedure Test_Format_Twice_ProducesSameText;
    [Test]
    procedure Test_Format_WithCrLfStyle_UsesCrLf;
    [Test]
    procedure Test_Format_WithTabs_IndentsWithTabs;
    [Test]
    procedure Test_Format_SourceWithFinalNewline_KeepsIt;
    [Test]
    procedure Test_Format_InvalidSource_FailsWithoutOutput;
    [Test]
    procedure Test_Format_ThenParse_ElementNamesPointCorrectly;
    [Test]
    procedure Test_Format_ThenParse_NodesInsideVerbatimContentKeepExactPositions;
  end;

implementation

uses
  MyFormatView.Core.Xml,
  MyFormatView.Tests.Support;

procedure TXmlTests.Setup;
begin
  FProcessor := TXmlProcessor.Create;
end;

function TXmlTests.ParseText(const AText: string): TParseResult;
begin
  Result := FProcessor.Parse(ToBytes(AText));
end;

function TXmlTests.FormatText(const AText: string; const AOptions: TFormatOptions): string;
var
  LResult: TFormatResult;
begin
  LResult := FProcessor.Format(ToBytes(AText), AOptions);
  Result := ToText(LResult.Output);
end;

function TXmlTests.FormatText(const AText: string): string;
begin
  Result := FormatText(AText, LfOptions);
end;

function TXmlTests.Slice(const AText: string; AStart, AEnd: NativeInt): string;
var
  LBytes: TBytes;
begin
  LBytes := ToBytes(AText);
  Result := ToText(Copy(LBytes, AStart, AEnd - AStart));
end;

function TXmlTests.KindLetters(const ATree: TDocTree): string;
var
  LIndex: Integer;
begin
  Result := '';
  for LIndex := 0 to ATree.Count - 1 do
  begin
    if ATree[LIndex].Kind = nkAttribute then
      Result := Result + 'A'
    else
      Result := Result + 'E';
  end;
end;

function TXmlTests.Nest(ACount: Integer): string;
var
  LIndex: Integer;
begin
  Result := '';
  for LIndex := 1 to ACount do
    Result := Result + '<a>';
  for LIndex := 1 to ACount do
    Result := Result + '</a>';
end;

{ Parse }

procedure TXmlTests.Test_Parse_SelfClosingRoot_Succeeds;
begin
  Assert.IsTrue(ParseText('<a/>').Success);
end;

procedure TXmlTests.Test_Parse_DeclarationCommentsAndDoctype_Succeed;
begin
  Assert.IsTrue(ParseText('<?xml version="1.0"?><!-- c --><!DOCTYPE a [<!ELEMENT a ANY>]><a><!-- x --></a><!-- fim -->').Success);
end;

procedure TXmlTests.Test_Parse_Attributes_BecomeChildNodesBeforeChildElements;
begin
  { E = elemento, A = atributo, na ordem do documento }
  Assert.AreEqual('EAAE', KindLetters(ParseText('<c a="1" b="2"><x/></c>').Tree));
end;

procedure TXmlTests.Test_Parse_ElementName_RangeCoversTagName;
var
  LTree: TDocTree;
begin
  LTree := ParseText('<cliente><nome/></cliente>').Tree;
  Assert.AreEqual('nome', Slice('<cliente><nome/></cliente>', LTree[1].NameStart, LTree[1].NameEnd));
end;

procedure TXmlTests.Test_Parse_Attribute_NameAndValueRanges;
var
  LTree: TDocTree;
  LText: string;
begin
  LText := '<c codigo="7"/>';
  LTree := ParseText(LText).Tree;
  Assert.AreEqual('codigo=7', Slice(LText, LTree[1].NameStart, LTree[1].NameEnd) + '=' +
    Slice(LText, LTree[1].ValueStart, LTree[1].ValueEnd));
end;

procedure TXmlTests.Test_Parse_Element_RangeCoversStartTagThroughEndTag;
var
  LTree: TDocTree;
begin
  LTree := ParseText('<a><b>x</b></a>').Tree;
  Assert.AreEqual('<b>x</b>', Slice('<a><b>x</b></a>', LTree[1].RangeStart, LTree[1].RangeEnd));
end;

procedure TXmlTests.Test_Parse_TextOnlyElement_ValueIsTrimmedText;
var
  LTree: TDocTree;
  LText: string;
begin
  LText := '<n>'#10'  Ana '#10'</n>';
  LTree := ParseText(LText).Tree;
  Assert.AreEqual('Ana', Slice(LText, LTree[0].ValueStart, LTree[0].ValueEnd));
end;

procedure TXmlTests.Test_Parse_ElementWithChildElements_HasNoValue;
var
  LTree: TDocTree;
begin
  LTree := ParseText('<a>texto<b/></a>').Tree;
  Assert.AreEqual(LTree[0].ValueStart, LTree[0].ValueEnd);
end;

procedure TXmlTests.Test_Parse_SelfClosingElement_RangeEndsAfterSlashAngle;
var
  LTree: TDocTree;
begin
  LTree := ParseText('<a><b x="1"/></a>').Tree;
  Assert.AreEqual('<b x="1"/>', Slice('<a><b x="1"/></a>', LTree[1].RangeStart, LTree[1].RangeEnd));
end;

procedure TXmlTests.Test_Parse_UnclosedElement_Fails;
var
  LResult: TParseResult;
begin
  LResult := ParseText('<a><b></a>');
  Assert.IsFalse(LResult.Success);
end;

procedure TXmlTests.Test_Parse_MismatchedEndTag_ReportsLineAndColumn;
var
  LResult: TParseResult;
begin
  LResult := ParseText('<a>'#10'  <b></c>'#10'</a>');
  Assert.AreEqual('2:8', Format('%d:%d', [LResult.Error.Line, LResult.Error.Column]));
end;

procedure TXmlTests.Test_Parse_TwoRootElements_Fails;
begin
  Assert.IsFalse(ParseText('<a/><b/>').Success);
end;

procedure TXmlTests.Test_Parse_TextAfterRoot_Fails;
begin
  Assert.IsFalse(ParseText('<a/> texto').Success);
end;

procedure TXmlTests.Test_Parse_TextBeforeRoot_Fails;
begin
  Assert.IsFalse(ParseText('texto <a/>').Success);
end;

procedure TXmlTests.Test_Parse_OnlyComment_FailsWithoutRoot;
begin
  Assert.IsFalse(ParseText('<!-- só comentário -->').Success);
end;

procedure TXmlTests.Test_Parse_DuplicateAttribute_Fails;
begin
  Assert.IsFalse(ParseText('<a x="1" x="2"/>').Success);
end;

procedure TXmlTests.Test_Parse_AttributeWithoutQuotes_Fails;
begin
  Assert.IsFalse(ParseText('<a x=1/>').Success);
end;

procedure TXmlTests.Test_Parse_LessThanInsideAttributeValue_Fails;
begin
  Assert.IsFalse(ParseText('<a x="1<2"/>').Success);
end;

procedure TXmlTests.Test_Parse_UnterminatedComment_Fails;
begin
  Assert.IsFalse(ParseText('<a><!-- sem fim</a>').Success);
end;

procedure TXmlTests.Test_Parse_UnterminatedCData_Fails;
begin
  Assert.IsFalse(ParseText('<a><![CDATA[ sem fim</a>').Success);
end;

procedure TXmlTests.Test_Parse_ExtremeNesting_FailsWithoutCrash;
var
  LText: string;
  LIndex: Integer;
begin
  LText := '';
  for LIndex := 1 to 50000 do
    LText := LText + '<a>';
  Assert.IsFalse(ParseText(LText).Success);
end;

procedure TXmlTests.Test_Parse_MaxDepth_Succeeds;
begin
  Assert.IsTrue(ParseText(Nest(C_MAX_DEPTH)).Success);
end;

{ Format }

procedure TXmlTests.Test_Format_NestedElements_Indents;
begin
  Assert.AreEqual(
    JoinLf(['<a>', '  <b>', '    <c/>', '  </b>', '  <d/>', '</a>']),
    FormatText('<a><b><c/></b><d/></a>'));
end;

procedure TXmlTests.Test_Format_TextOnlyElement_StaysInline;
begin
  Assert.AreEqual(JoinLf(['<a>', '  <n>Ana</n>', '</a>']), FormatText('<a><n>Ana</n></a>'));
end;

procedure TXmlTests.Test_Format_TextWithSurroundingWhitespace_IsPreserved;
begin
  Assert.AreEqual(
    JoinLf(['<a>', '  <n>', '  Ana', '</n>', '</a>']),
    FormatText('<a><n>'#10'  Ana'#10'</n></a>'));
end;

procedure TXmlTests.Test_Format_MixedContent_IsNotReindented;
begin
  Assert.AreEqual(
    JoinLf(['<r>', '  <p>Olá <b>mundo</b>!</p>', '</r>']),
    FormatText('<r><p>Olá <b>mundo</b>!</p></r>'));
end;

procedure TXmlTests.Test_Format_XmlSpacePreserve_KeepsContent;
begin
  Assert.AreEqual(
    JoinLf(['<r>', '  <pre xml:space="preserve"><a/>', '  <b/></pre>', '</r>']),
    FormatText('<r><pre xml:space="preserve"><a/>'#10'  <b/></pre></r>'));
end;

procedure TXmlTests.Test_Format_XmlSpacePreserve_IsInheritedByDescendants;
const
  C_SOURCE = '<r xml:space="preserve"><a>'#10'<b/></a></r>';
begin
  Assert.AreEqual(C_SOURCE, FormatText(C_SOURCE));
end;

procedure TXmlTests.Test_Format_Attributes_AreNormalizedOnOneLine;
begin
  Assert.AreEqual('<a x="1" y=''2''></a>', FormatText('<a   x = "1"'#10'   y=''2''   ></a>'));
end;

procedure TXmlTests.Test_Format_Comments_ArePreserved;
begin
  Assert.AreEqual(
    JoinLf(['<a>', '  <!-- c1 -->', '  <b/>', '  <!--', ' multi', '-->', '</a>']),
    FormatText('<a><!-- c1 --><b/><!--'#10' multi'#10'--></a>'));
end;

procedure TXmlTests.Test_Format_CData_IsPreserved;
begin
  Assert.AreEqual('<a><![CDATA[ <x> & ]]></a>', FormatText('<a><![CDATA[ <x> & ]]></a>'));
end;

procedure TXmlTests.Test_Format_DeclarationAndInstructions_GoOnTheirOwnLines;
begin
  Assert.AreEqual(
    JoinLf(['<?xml version="1.0" encoding="UTF-8"?>', '<?pi data?>', '<a/>']),
    FormatText('<?xml version="1.0" encoding="UTF-8"?>  <?pi data?><a/>'));
end;

procedure TXmlTests.Test_Format_Doctype_IsPreserved;
begin
  Assert.AreEqual(
    JoinLf(['<!DOCTYPE a [<!ENTITY x "y>z">]>', '<a/>']),
    FormatText('<!DOCTYPE a [<!ENTITY x "y>z">]><a/>'));
end;

procedure TXmlTests.Test_Format_EmptyElementForms_ArePreserved;
begin
  Assert.AreEqual(
    JoinLf(['<r>', '  <a/>', '  <b></b>', '</r>']),
    FormatText('<r><a/><b></b></r>'));
end;

procedure TXmlTests.Test_Format_WhitespaceOnlyElement_IsPreserved;
begin
  Assert.AreEqual(JoinLf(['<r>', '  <a>   </a>', '</r>']), FormatText('<r><a>   </a></r>'));
end;

procedure TXmlTests.Test_Format_Accents_ArePreserved;
begin
  Assert.AreEqual(JoinLf(['<r>', '  <n>João Çé</n>', '</r>']), FormatText('<r><n>João Çé</n></r>'));
end;

procedure TXmlTests.Test_Format_Twice_ProducesSameText;
var
  LFirst: string;
begin
  LFirst := FormatText('<?xml version="1.0"?><r a="1"><!-- c --><x><y>1</y><z/></x><p>t <b>n</b> f</p>' +
    '<e>   </e><![CDATA[d]]></r>');
  Assert.AreEqual(LFirst, FormatText(LFirst));
end;

procedure TXmlTests.Test_Format_WithCrLfStyle_UsesCrLf;
begin
  Assert.AreEqual('<a>'#13#10'  <b/>'#13#10'</a>', FormatText('<a><b/></a>', TFormatOptions.Standard));
end;

procedure TXmlTests.Test_Format_WithTabs_IndentsWithTabs;
var
  LOptions: TFormatOptions;
begin
  LOptions := LfOptions;
  LOptions.UseTabs := True;
  Assert.AreEqual('<a>'#10#9'<b/>'#10'</a>', FormatText('<a><b/></a>', LOptions));
end;

procedure TXmlTests.Test_Format_SourceWithFinalNewline_KeepsIt;
begin
  Assert.AreEqual('<a>'#10'  <b/>'#10'</a>'#10, FormatText('<a><b/></a>'#13#10));
end;

procedure TXmlTests.Test_Format_InvalidSource_FailsWithoutOutput;
var
  LResult: TFormatResult;
begin
  LResult := FProcessor.Format(ToBytes('<a><b></a>'), LfOptions);
  Assert.IsFalse(LResult.Success or (Length(LResult.Output) > 0));
end;

procedure TXmlTests.Test_Format_ThenParse_ElementNamesPointCorrectly;
var
  LText: string;
  LTree: TDocTree;
begin
  LText := FormatText('<a><b><nome>x</nome></b></a>');
  LTree := ParseText(LText).Tree;
  Assert.AreEqual('nome', Slice(LText, LTree[2].NameStart, LTree[2].NameEnd));
end;

procedure TXmlTests.Test_Format_ThenParse_NodesInsideVerbatimContentKeepExactPositions;
var
  LText: string;
  LTree: TDocTree;
begin
  LText := FormatText('<r><p>a <b>x</b></p></r>');
  LTree := ParseText(LText).Tree;
  Assert.AreEqual('b', Slice(LText, LTree[2].NameStart, LTree[2].NameEnd));
end;

initialization
  TDUnitX.RegisterTestFixture(TXmlTests);

end.
