unit MyFormatView.Tests.Detector;

interface

uses
  DUnitX.TestFramework,
  MyFormatView.Core.Nodes;

type
  [TestFixture]
  TDetectorTests = class
  public
    [Test]
    procedure Test_Detect_WhenStartsWithBrace_ReturnsJson;
    [Test]
    procedure Test_Detect_WhenStartsWithBracket_ReturnsJson;
    [Test]
    procedure Test_Detect_WhenStartsWithAngle_ReturnsXml;
    [Test]
    procedure Test_Detect_WithLeadingBlankLines_SkipsWhitespace;
    [Test]
    procedure Test_Detect_WithUtf8Bom_SkipsBom;
    [Test]
    procedure Test_Detect_WhenEmpty_ReturnsUnknown;
    [Test]
    procedure Test_Detect_WhenOnlyWhitespace_ReturnsUnknown;
    [Test]
    procedure Test_Detect_WhenPlainText_ReturnsUnknown;
    [Test]
    procedure Test_Detect_WhenStartsWithNumber_ReturnsUnknown;
  end;

implementation

uses
  System.SysUtils,
  MyFormatView.Core.Detector,
  MyFormatView.Tests.Support;

procedure TDetectorTests.Test_Detect_WhenStartsWithBrace_ReturnsJson;
begin
  Assert.AreEqual(dfJson, TDocumentDetector.Detect(ToBytes('{"a":1}')));
end;

procedure TDetectorTests.Test_Detect_WhenStartsWithBracket_ReturnsJson;
begin
  Assert.AreEqual(dfJson, TDocumentDetector.Detect(ToBytes('[1,2]')));
end;

procedure TDetectorTests.Test_Detect_WhenStartsWithAngle_ReturnsXml;
begin
  Assert.AreEqual(dfXml, TDocumentDetector.Detect(ToBytes('<a/>')));
end;

procedure TDetectorTests.Test_Detect_WithLeadingBlankLines_SkipsWhitespace;
begin
  Assert.AreEqual(dfXml, TDocumentDetector.Detect(ToBytes(#13#10#13#10'  <?xml version="1.0"?><a/>')));
end;

procedure TDetectorTests.Test_Detect_WithUtf8Bom_SkipsBom;
var
  LBytes: TBytes;
begin
  LBytes := TBytes.Create($EF, $BB, $BF, Ord('{'), Ord('}'));
  Assert.AreEqual(dfJson, TDocumentDetector.Detect(LBytes));
end;

procedure TDetectorTests.Test_Detect_WhenEmpty_ReturnsUnknown;
begin
  Assert.AreEqual(dfUnknown, TDocumentDetector.Detect(nil));
end;

procedure TDetectorTests.Test_Detect_WhenOnlyWhitespace_ReturnsUnknown;
begin
  Assert.AreEqual(dfUnknown, TDocumentDetector.Detect(ToBytes('  '#13#10#9)));
end;

procedure TDetectorTests.Test_Detect_WhenPlainText_ReturnsUnknown;
begin
  Assert.AreEqual(dfUnknown, TDocumentDetector.Detect(ToBytes('hello world')));
end;

procedure TDetectorTests.Test_Detect_WhenStartsWithNumber_ReturnsUnknown;
begin
  Assert.AreEqual(dfUnknown, TDocumentDetector.Detect(ToBytes('123')));
end;

initialization
  TDUnitX.RegisterTestFixture(TDetectorTests);

end.
