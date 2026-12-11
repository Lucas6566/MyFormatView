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

initialization
  TDUnitX.RegisterTestFixture(TLabelsTests);

end.
