unit MyFormatView.Tests.Labels;

interface

uses
  System.SysUtils,
  DUnitX.TestFramework,
  MyFormatView.Core.Nodes,
  MyFormatView.Core.Parser,
  MyFormatView.Core.Labels;

type
  [TestFixture]
  TLabelsTests = class
  strict private
    function JsonLabel(const AText: string; AIndex: Integer): string;
    function XmlLabel(const AText: string; AIndex: Integer): string;
    { Os trechos como "N[nome]O[:]", uma letra de papel e o texto entre colchetes: T texto, N nome, A atributo,
      S string, # número, K palavra-chave, O operador. }
    function RunsOf(const AProcessor: IDocumentProcessor; const AText: string; AIndex: Integer): string;
    function JsonRuns(const AText: string; AIndex: Integer): string;
    function XmlRuns(const AText: string; AIndex: Integer): string;
  public
    [Test]
    procedure Test_Build_JsonScalarMember_ShowsKeyAndValue;
    [Test]
    procedure Test_Build_JsonObjectMember_ShowsKeyAndCount;
    [Test]
    procedure Test_Build_JsonArrayMember_ShowsKeyAndCount;
    [Test]
    procedure Test_Build_JsonArrayItemScalar_ShowsIndexAndValue;
    [Test]
    procedure Test_Build_JsonArrayItemObject_ShowsIndexAndCount;
    [Test]
    procedure Test_Build_JsonRootObject_ShowsOnlyCount;
    [Test]
    procedure Test_Build_JsonRootArray_ShowsOnlyCount;
    [Test]
    procedure Test_Build_JsonNumberAndLiteral_ShowRawToken;
    [Test]
    procedure Test_Build_JsonKeyWithUnicodeEscape_ShowsDecodedKey;
    [Test]
    procedure Test_Build_JsonLongString_IsTruncated;
    [Test]
    procedure Test_Build_XmlElementWithText_ShowsNameAndText;
    [Test]
    procedure Test_Build_XmlElementWithoutText_ShowsOnlyName;
    [Test]
    procedure Test_Build_XmlAttribute_ShowsAtSignNameAndValue;
    [Test]
    procedure Test_Build_XmlTextWithLineBreaks_CollapsesWhitespace;
    [Test]
    procedure Test_UnescapeJson_IncompleteEscape_IsLeftAsIs;
    [Test]
    procedure Test_Runs_JsonStringMember_NameOperatorString;
    [Test]
    procedure Test_Runs_JsonNumberMember_NumberRole;
    [Test]
    procedure Test_Runs_JsonNegativeNumber_NumberRole;
    [Test]
    procedure Test_Runs_JsonLiterals_KeywordRole;
    [Test]
    procedure Test_Runs_JsonObjectMember_NameAndBracedCount;
    [Test]
    procedure Test_Runs_JsonArrayMember_NameAndBracketedCount;
    [Test]
    procedure Test_Runs_JsonArrayItemScalar_IndexOperatorValue;
    [Test]
    procedure Test_Runs_JsonRootObject_OnlyBracedCount;
    [Test]
    procedure Test_Runs_XmlElementWithText_NameAndPlainText;
    [Test]
    procedure Test_Runs_XmlElementWithoutText_OnlyName;
    [Test]
    procedure Test_Runs_XmlAttribute_AttributeAndString;
    [Test]
    procedure Test_Runs_JoinedTextEqualsBuild_ForEveryNode;
  end;

implementation

uses
  MyFormatView.Core.Json,
  MyFormatView.Core.Xml,
  MyFormatView.Tests.Support;

function TLabelsTests.JsonLabel(const AText: string; AIndex: Integer): string;
var
  LProcessor: IDocumentProcessor;
  LTree: TDocTree;
  LLabels: TNodeLabels;
begin
  LProcessor := TJsonProcessor.Create;
  LTree := LProcessor.Parse(ToBytes(AText)).Tree;
  LLabels := TNodeLabels.Create(ToBytes(AText), True);
  try
    Result := LLabels.Build(LTree, AIndex);
  finally
    LLabels.Free;
  end;
end;

function TLabelsTests.XmlLabel(const AText: string; AIndex: Integer): string;
var
  LProcessor: IDocumentProcessor;
  LTree: TDocTree;
  LLabels: TNodeLabels;
begin
  LProcessor := TXmlProcessor.Create;
  LTree := LProcessor.Parse(ToBytes(AText)).Tree;
  LLabels := TNodeLabels.Create(ToBytes(AText), True);
  try
    Result := LLabels.Build(LTree, AIndex);
  finally
    LLabels.Free;
  end;
end;

function TLabelsTests.RunsOf(const AProcessor: IDocumentProcessor; const AText: string; AIndex: Integer): string;
const
  C_ROLE_LETTER: array[TLabelRole] of Char = ('T', 'N', 'A', 'S', '#', 'K', 'O');
var
  LTree: TDocTree;
  LLabels: TNodeLabels;
  LRun: TLabelRun;
begin
  LTree := AProcessor.Parse(ToBytes(AText)).Tree;
  LLabels := TNodeLabels.Create(ToBytes(AText), True);
  try
    Result := '';
    for LRun in LLabels.Runs(LTree, AIndex) do
      Result := Result + C_ROLE_LETTER[LRun.Role] + '[' + LRun.Text + ']';
  finally
    LLabels.Free;
  end;
end;

function TLabelsTests.JsonRuns(const AText: string; AIndex: Integer): string;
begin
  Result := RunsOf(TJsonProcessor.Create, AText, AIndex);
end;

function TLabelsTests.XmlRuns(const AText: string; AIndex: Integer): string;
begin
  Result := RunsOf(TXmlProcessor.Create, AText, AIndex);
end;

procedure TLabelsTests.Test_Build_JsonScalarMember_ShowsKeyAndValue;
begin
  Assert.AreEqual('nome: "Ana"', JsonLabel('{"nome":"Ana"}', 1));
end;

procedure TLabelsTests.Test_Build_JsonObjectMember_ShowsKeyAndCount;
begin
  Assert.AreEqual('cfg {2}', JsonLabel('{"cfg":{"a":1,"b":2}}', 1));
end;

procedure TLabelsTests.Test_Build_JsonArrayMember_ShowsKeyAndCount;
begin
  Assert.AreEqual('tags [2]', JsonLabel('{"tags":["a","b"]}', 1));
end;

procedure TLabelsTests.Test_Build_JsonArrayItemScalar_ShowsIndexAndValue;
begin
  Assert.AreEqual('[0]: "a"', JsonLabel('{"tags":["a","b"]}', 2));
end;

procedure TLabelsTests.Test_Build_JsonArrayItemObject_ShowsIndexAndCount;
begin
  Assert.AreEqual('[0] {1}', JsonLabel('[{"id":1}]', 1));
end;

procedure TLabelsTests.Test_Build_JsonRootObject_ShowsOnlyCount;
begin
  Assert.AreEqual('{1}', JsonLabel('{"a":1}', 0));
end;

procedure TLabelsTests.Test_Build_JsonRootArray_ShowsOnlyCount;
begin
  Assert.AreEqual('[3]', JsonLabel('[1,2,3]', 0));
end;

procedure TLabelsTests.Test_Build_JsonNumberAndLiteral_ShowRawToken;
begin
  Assert.AreEqual('n: 1.50|t: true', JsonLabel('{"n":1.50,"t":true}', 1) + '|' + JsonLabel('{"n":1.50,"t":true}', 2));
end;

procedure TLabelsTests.Test_Build_JsonKeyWithUnicodeEscape_ShowsDecodedKey;
begin
  Assert.AreEqual('café: 1', JsonLabel('{"café":1}', 1));
end;

procedure TLabelsTests.Test_Build_JsonLongString_IsTruncated;
var
  LLabel: string;
begin
  LLabel := JsonLabel('{"k":"' + StringOfChar('x', 200) + '"}', 1);
  Assert.IsTrue(Length(LLabel) <= Length('k: ') + C_MAX_LABEL_CHARS + 1);
end;

procedure TLabelsTests.Test_Build_XmlElementWithText_ShowsNameAndText;
begin
  Assert.AreEqual('nome: Ana', XmlLabel('<c><nome>Ana</nome></c>', 1));
end;

procedure TLabelsTests.Test_Build_XmlElementWithoutText_ShowsOnlyName;
begin
  Assert.AreEqual('a', XmlLabel('<a><b/></a>', 0));
end;

procedure TLabelsTests.Test_Build_XmlAttribute_ShowsAtSignNameAndValue;
begin
  Assert.AreEqual('@codigo: 7', XmlLabel('<c codigo="7"/>', 1));
end;

procedure TLabelsTests.Test_Build_XmlTextWithLineBreaks_CollapsesWhitespace;
begin
  Assert.AreEqual('n: a b', XmlLabel('<n>a'#13#10'   b</n>', 0));
end;

procedure TLabelsTests.Test_UnescapeJson_IncompleteEscape_IsLeftAsIs;
begin
  Assert.AreEqual('ab\u00', UnescapeJson('ab\u00'));
end;

procedure TLabelsTests.Test_Runs_JsonStringMember_NameOperatorString;
begin
  Assert.AreEqual('N[nome]O[:]T[ ]S["Ana"]', JsonRuns('{"nome":"Ana"}', 1));
end;

procedure TLabelsTests.Test_Runs_JsonNumberMember_NumberRole;
begin
  Assert.AreEqual('N[preco]O[:]T[ ]#[4599.90]', JsonRuns('{"preco":4599.90}', 1));
end;

procedure TLabelsTests.Test_Runs_JsonNegativeNumber_NumberRole;
begin
  Assert.AreEqual('N[n]O[:]T[ ]#[-3]', JsonRuns('{"n":-3}', 1));
end;

procedure TLabelsTests.Test_Runs_JsonLiterals_KeywordRole;
begin
  Assert.AreEqual('N[a]O[:]T[ ]K[true]', JsonRuns('{"a":true}', 1));
  Assert.AreEqual('N[a]O[:]T[ ]K[false]', JsonRuns('{"a":false}', 1));
  Assert.AreEqual('N[a]O[:]T[ ]K[null]', JsonRuns('{"a":null}', 1));
end;

procedure TLabelsTests.Test_Runs_JsonObjectMember_NameAndBracedCount;
begin
  Assert.AreEqual('N[cfg]T[ ]O[{]#[2]O[}]', JsonRuns('{"cfg":{"a":1,"b":2}}', 1));
end;

procedure TLabelsTests.Test_Runs_JsonArrayMember_NameAndBracketedCount;
begin
  Assert.AreEqual('N[tags]T[ ]O[[]#[2]O[]]', JsonRuns('{"tags":["a","b"]}', 1));
end;

procedure TLabelsTests.Test_Runs_JsonArrayItemScalar_IndexOperatorValue;
begin
  Assert.AreEqual('O[[]#[0]O[]]O[:]T[ ]S["a"]', JsonRuns('{"tags":["a","b"]}', 2));
end;

procedure TLabelsTests.Test_Runs_JsonRootObject_OnlyBracedCount;
begin
  Assert.AreEqual('O[{]#[1]O[}]', JsonRuns('{"a":1}', 0));
end;

procedure TLabelsTests.Test_Runs_XmlElementWithText_NameAndPlainText;
begin
  Assert.AreEqual('N[nome]T[: ]T[Ana]', XmlRuns('<c><nome>Ana</nome></c>', 1));
end;

procedure TLabelsTests.Test_Runs_XmlElementWithoutText_OnlyName;
begin
  Assert.AreEqual('N[a]', XmlRuns('<a><b/></a>', 0));
end;

procedure TLabelsTests.Test_Runs_XmlAttribute_AttributeAndString;
begin
  Assert.AreEqual('A[@codigo]T[: ]S[7]', XmlRuns('<c codigo="7"/>', 1));
end;

procedure TLabelsTests.Test_Runs_JoinedTextEqualsBuild_ForEveryNode;
const
  C_JSON = '{"itens":[{"id":1,"nome":"Notebook","ok":true,"x":null,"s":[]},{"id":2}],"cfg":{}}';
  C_XML = '<c codigo="7"><nome>Ana</nome><v/></c>';
var
  LTree: TDocTree;
  LLabels: TNodeLabels;
  LRun: TLabelRun;
  LJoined: string;
  LIndex: Integer;
begin
  LTree := TJsonProcessor.Create.Parse(ToBytes(C_JSON)).Tree;
  LLabels := TNodeLabels.Create(ToBytes(C_JSON), True);
  try
    for LIndex := 0 to LTree.Count - 1 do
    begin
      LJoined := '';
      for LRun in LLabels.Runs(LTree, LIndex) do
        LJoined := LJoined + LRun.Text;
      Assert.AreEqual(LLabels.Build(LTree, LIndex), LJoined);
    end;
  finally
    LLabels.Free;
  end;
  LTree := TXmlProcessor.Create.Parse(ToBytes(C_XML)).Tree;
  LLabels := TNodeLabels.Create(ToBytes(C_XML), True);
  try
    for LIndex := 0 to LTree.Count - 1 do
    begin
      LJoined := '';
      for LRun in LLabels.Runs(LTree, LIndex) do
        LJoined := LJoined + LRun.Text;
      Assert.AreEqual(LLabels.Build(LTree, LIndex), LJoined);
    end;
  finally
    LLabels.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TLabelsTests);

end.
