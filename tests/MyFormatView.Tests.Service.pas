unit MyFormatView.Tests.Service;

interface

uses
  System.SysUtils,
  DUnitX.TestFramework,
  MyFormatView.Core.Service;

type
  [TestFixture]
  TServiceTests = class
  strict private
    FService: TDocumentService;
    function Run(const AText: string): TDocumentOutcome;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;

    [Test]
    procedure Test_Process_CompactJson_ReturnsFormattedOutcome;
    [Test]
    procedure Test_Process_CompactJson_ReportsJsonFormat;
    [Test]
    procedure Test_Process_CompactXml_ReturnsFormattedOutcome;
    [Test]
    procedure Test_Process_CompactXml_ReportsXmlFormat;
    [Test]
    procedure Test_Process_PlainText_IsUnrecognized;
    [Test]
    procedure Test_Process_InvalidJson_IsInvalidWithPosition;
    [Test]
    procedure Test_Process_InvalidXml_IsInvalidWithPosition;
    [Test]
    procedure Test_Process_Json_TreePositionsPointIntoFormattedOutput;
    [Test]
    procedure Test_Process_Xml_TreePositionsPointIntoFormattedOutput;
    [Test]
    procedure Test_Process_AlreadyFormattedJson_OutputEqualsSource;
    [Test]
    procedure Test_Process_JsonInTextFile_IsFormattedRegardlessOfExtension;
  end;

implementation

uses
  MyFormatView.Core.Json,
  MyFormatView.Core.Nodes,
  MyFormatView.Core.Parser,
  MyFormatView.Core.Xml,
  MyFormatView.Tests.Support;

procedure TServiceTests.Setup;
begin
  FService := TDocumentService.Create(TJsonProcessor.Create, TXmlProcessor.Create);
end;

procedure TServiceTests.TearDown;
begin
  FService.Free;
end;

function TServiceTests.Run(const AText: string): TDocumentOutcome;
begin
  Result := FService.Process(ToBytes(AText), LfOptions);
end;

procedure TServiceTests.Test_Process_CompactJson_ReturnsFormattedOutcome;
begin
  Assert.AreEqual(Ord(osFormatted), Ord(Run('{"a":1}').Status));
end;

procedure TServiceTests.Test_Process_CompactJson_ReportsJsonFormat;
begin
  Assert.AreEqual(Ord(dfJson), Ord(Run('{"a":1}').Format));
end;

procedure TServiceTests.Test_Process_CompactXml_ReturnsFormattedOutcome;
begin
  Assert.AreEqual(Ord(osFormatted), Ord(Run('<a><b/></a>').Status));
end;

procedure TServiceTests.Test_Process_CompactXml_ReportsXmlFormat;
begin
  Assert.AreEqual(Ord(dfXml), Ord(Run('<a><b/></a>').Format));
end;

procedure TServiceTests.Test_Process_PlainText_IsUnrecognized;
begin
  Assert.AreEqual(Ord(osUnrecognized), Ord(Run('texto qualquer').Status));
end;

procedure TServiceTests.Test_Process_InvalidJson_IsInvalidWithPosition;
var
  LOutcome: TDocumentOutcome;
begin
  LOutcome := Run('{'#10'"a": 1,'#10'}');
  { status osInvalid = 2, depois linha:coluna }
  Assert.AreEqual('2@3:1', Format('%d@%d:%d', [Ord(LOutcome.Status), LOutcome.Error.Line, LOutcome.Error.Column]));
end;

procedure TServiceTests.Test_Process_InvalidXml_IsInvalidWithPosition;
var
  LOutcome: TDocumentOutcome;
begin
  LOutcome := Run('<a>'#10'<b></c></a>');
  Assert.AreEqual('2@2:6', Format('%d@%d:%d', [Ord(LOutcome.Status), LOutcome.Error.Line, LOutcome.Error.Column]));
end;

procedure TServiceTests.Test_Process_Json_TreePositionsPointIntoFormattedOutput;
var
  LOutcome: TDocumentOutcome;
  LNode: TDocNode;
begin
  LOutcome := Run('{"a":{"bb":1}}');
  LNode := LOutcome.Tree[2];
  Assert.AreEqual('bb', ToText(Copy(LOutcome.Output, LNode.NameStart, LNode.NameEnd - LNode.NameStart)));
end;

procedure TServiceTests.Test_Process_Xml_TreePositionsPointIntoFormattedOutput;
var
  LOutcome: TDocumentOutcome;
  LNode: TDocNode;
begin
  LOutcome := Run('<a><b><nome/></b></a>');
  LNode := LOutcome.Tree[2];
  Assert.AreEqual('nome', ToText(Copy(LOutcome.Output, LNode.NameStart, LNode.NameEnd - LNode.NameStart)));
end;

procedure TServiceTests.Test_Process_AlreadyFormattedJson_OutputEqualsSource;
var
  LFirst: TDocumentOutcome;
  LSecond: TDocumentOutcome;
begin
  LFirst := Run('{"a":[1,2],"b":{}}');
  LSecond := FService.Process(LFirst.Output, LfOptions);
  Assert.AreEqual(ToText(LFirst.Output), ToText(LSecond.Output));
end;

procedure TServiceTests.Test_Process_JsonInTextFile_IsFormattedRegardlessOfExtension;
begin
  { O serviço não recebe o nome do arquivo: só o conteúdo decide. }
  Assert.AreEqual(Ord(osFormatted), Ord(Run('  [1,2]').Status));
end;

initialization
  TDUnitX.RegisterTestFixture(TServiceTests);

end.
