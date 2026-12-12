unit MyFormatView.Tests.Session;

interface

uses
  System.Generics.Collections,
  System.Generics.Defaults,
  System.SysUtils,
  DUnitX.TestFramework,
  MyFormatView.Core.Nodes,
  MyFormatView.Core.Parser,
  MyFormatView.Plugin.Session;

type
  { Editor em memória. Sem contagem de referência: quem cria é dono e libera no TearDown. }
  TFakeEditor = class(TSingletonImplementation, IDocumentEditor)
  strict private
    FBufferId: NativeUInt;
    FText: TBytes;
  public
    Code: Integer;
    ReadOnly: Boolean;
    Options: TFormatOptions;
    ReplaceCount: Integer;
    SelectCount: Integer;
    SelectedStart: NativeInt;
    SelectedEnd: NativeInt;
    PointPosition: NativeInt;
    CaretPosition: NativeInt;
    { Última linguagem pedida (dfUnknown enquanto nenhuma foi) e quantas vezes foi pedida. }
    Language: TDocumentFormat;
    LanguageCount: Integer;
    constructor Create(ABufferId: NativeUInt; const AText: string);
    { Simula a digitação do usuário. }
    procedure SetText(const AText: string);
    function Text: string;
    function BufferId: NativeUInt;
    function TextLength: NativeInt;
    function ReadText: TBytes;
    function CodePage: Integer;
    function IsReadOnly: Boolean;
    function FormatOptions: TFormatOptions;
    procedure ReplaceText(const AText: TBytes);
    procedure ApplyLanguage(AFormat: TDocumentFormat);
    function PositionAtPoint(AX, AY: Integer): NativeInt;
    procedure Select(AStart, AEnd: NativeInt);
    procedure MoveCaret(APosition: NativeInt);
  end;

  [TestFixture]
  TSessionTests = class
  strict private
    FSession: TSession;
    FEditors: TObjectList<TFakeEditor>;
    function NewEditor(ABufferId: NativeUInt; const AText: string): TFakeEditor;
    function PositionOf(const AText, AFragment: string): NativeInt;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;

    [Test]
    procedure Test_FormatDocument_CompactJson_ReplacesTextWithFormattedOne;
    [Test]
    procedure Test_FormatDocument_CompactJson_ReportsFormattedAndChanged;
    [Test]
    procedure Test_FormatDocument_CompactXml_ReplacesTextWithFormattedOne;
    [Test]
    procedure Test_FormatDocument_UsesIndentationOfTheEditor;
    [Test]
    procedure Test_FormatDocument_AlreadyFormatted_DoesNotReplaceText;
    [Test]
    procedure Test_FormatDocument_AlreadyFormatted_StillBuildsTheTree;
    [Test]
    procedure Test_FormatDocument_Json_SetsJsonLanguage;
    [Test]
    procedure Test_FormatDocument_Xml_SetsXmlLanguage;
    [Test]
    procedure Test_FormatDocument_AlreadyFormatted_StillSetsLanguage;
    [Test]
    procedure Test_FormatDocument_JsonThenXmlInSameEditor_FollowsTheNewFormat;
    [Test]
    procedure Test_FormatDocument_Invalid_DoesNotChangeLanguage;
    [Test]
    procedure Test_FormatDocument_Unrecognized_DoesNotChangeLanguage;
    [Test]
    procedure Test_FormatDocument_ReadOnlyThatNeedsChange_DoesNotChangeLanguage;
    [Test]
    procedure Test_FormatDocument_MultibyteCodePage_DoesNotChangeLanguage;
    [Test]
    procedure Test_FormatDocument_PlainText_IsUnrecognizedAndUntouched;
    [Test]
    procedure Test_FormatDocument_EmptyDocument_IsUnrecognized;
    [Test]
    procedure Test_FormatDocument_InvalidJson_ReportsPositionAndLeavesText;
    [Test]
    procedure Test_FormatDocument_InvalidXml_ReportsPositionAndLeavesText;
    [Test]
    procedure Test_FormatDocument_InvalidAfterValid_KeepsPreviousSnapshot;
    [Test]
    procedure Test_FormatDocument_ReadOnlyThatNeedsChange_RefusesAndLeavesText;
    [Test]
    procedure Test_FormatDocument_ReadOnlyAlreadyFormatted_BuildsTheTree;
    [Test]
    procedure Test_FormatDocument_MultibyteCodePage_IsRefused;
    [Test]
    procedure Test_FormatDocument_AnsiCodePage_IsAccepted;
    [Test]
    procedure Test_IsCurrent_RightAfterFormat_IsTrue;
    [Test]
    procedure Test_IsCurrent_AfterEdit_IsFalse;
    [Test]
    procedure Test_IsCurrent_AfterEditIsUndone_IsTrue;
    [Test]
    procedure Test_IsCurrent_SameLengthDifferentContent_IsFalse;
    [Test]
    procedure Test_IsCurrent_BeforeAnyFormat_IsFalse;
    [Test]
    procedure Test_FormatDocument_AgainAfterEdit_MakesTreeCurrentAgain;
    [Test]
    procedure Test_SnapshotOf_TwoBuffers_AreIndependent;
    [Test]
    procedure Test_Discard_RemovesOnlyThatBuffer;
    [Test]
    procedure Test_Snapshot_LabelOf_UsesTheFormattedText;
    [Test]
    procedure Test_Snapshot_LabelOf_Utf8DecodesAccents;
    [Test]
    procedure Test_FindNodeAtPoint_Current_ReturnsDeepestNode;
    [Test]
    procedure Test_FindNodeAtPoint_Stale_ReturnsNone;
    [Test]
    procedure Test_FindNodeAtPoint_NoTextUnderPoint_ReturnsNone;
    [Test]
    procedure Test_FindNodeAtPoint_BeforeAnyFormat_ReturnsNone;
    [Test]
    procedure Test_RevealNode_Current_SelectsTheIdentifier;
    [Test]
    procedure Test_RevealNode_Stale_DoesNotTouchTheEditor;
    [Test]
    procedure Test_RevealNode_InvalidIndex_DoesNotTouchTheEditor;
    [Test]
    procedure Test_RevealNode_AfterNewFormat_WorksAgain;
    [Test]
    procedure Test_RevealNode_SameNameFields_SelectsTheRightOccurrence;
  end;

implementation

uses
  MyFormatView.Core.Json,
  MyFormatView.Core.Service,
  MyFormatView.Core.Snapshot,
  MyFormatView.Core.Xml,
  MyFormatView.Tests.Support;

{ TFakeEditor }

constructor TFakeEditor.Create(ABufferId: NativeUInt; const AText: string);
begin
  inherited Create;
  FBufferId := ABufferId;
  FText := ToBytes(AText);
  Code := 65001;
  Options := LfOptions;
  PointPosition := -1;
end;

procedure TFakeEditor.SetText(const AText: string);
begin
  FText := ToBytes(AText);
end;

function TFakeEditor.Text: string;
begin
  Result := ToText(FText);
end;

function TFakeEditor.BufferId: NativeUInt;
begin
  Result := FBufferId;
end;

function TFakeEditor.TextLength: NativeInt;
begin
  Result := Length(FText);
end;

function TFakeEditor.ReadText: TBytes;
begin
  Result := Copy(FText);
end;

function TFakeEditor.CodePage: Integer;
begin
  Result := Code;
end;

function TFakeEditor.IsReadOnly: Boolean;
begin
  Result := ReadOnly;
end;

function TFakeEditor.FormatOptions: TFormatOptions;
begin
  Result := Options;
end;

procedure TFakeEditor.ReplaceText(const AText: TBytes);
begin
  FText := Copy(AText);
  Inc(ReplaceCount);
end;

procedure TFakeEditor.ApplyLanguage(AFormat: TDocumentFormat);
begin
  Language := AFormat;
  Inc(LanguageCount);
end;

function TFakeEditor.PositionAtPoint(AX, AY: Integer): NativeInt;
begin
  Result := PointPosition;
end;

procedure TFakeEditor.Select(AStart, AEnd: NativeInt);
begin
  SelectedStart := AStart;
  SelectedEnd := AEnd;
  Inc(SelectCount);
end;

procedure TFakeEditor.MoveCaret(APosition: NativeInt);
begin
  CaretPosition := APosition;
end;

{ TSessionTests }

procedure TSessionTests.Setup;
begin
  FSession := TSession.Create(TDocumentService.Create(TJsonProcessor.Create, TXmlProcessor.Create));
  FEditors := TObjectList<TFakeEditor>.Create(True);
end;

procedure TSessionTests.TearDown;
begin
  FEditors.Free;
  FSession.Free;
end;

function TSessionTests.NewEditor(ABufferId: NativeUInt; const AText: string): TFakeEditor;
begin
  Result := TFakeEditor.Create(ABufferId, AText);
  FEditors.Add(Result);
end;

{ Posição em bytes de AFragment dentro de AText (os textos dos testes são ASCII até o fragmento procurado). }
function TSessionTests.PositionOf(const AText, AFragment: string): NativeInt;
begin
  Result := Pos(AFragment, AText) - 1;
end;

procedure TSessionTests.Test_FormatDocument_CompactJson_ReplacesTextWithFormattedOne;
var
  LEditor: TFakeEditor;
begin
  LEditor := NewEditor(1, '{"a":1}');
  FSession.FormatDocument(LEditor);
  Assert.AreEqual(JoinLf(['{', '  "a": 1', '}']), LEditor.Text);
end;

procedure TSessionTests.Test_FormatDocument_CompactJson_ReportsFormattedAndChanged;
var
  LReport: TFormatReport;
begin
  LReport := FSession.FormatDocument(NewEditor(1, '{"a":1}'));
  Assert.AreEqual('0|True', Format('%d|%s', [Ord(LReport.Status), BoolToStr(LReport.TextChanged, True)]));
end;

procedure TSessionTests.Test_FormatDocument_CompactXml_ReplacesTextWithFormattedOne;
var
  LEditor: TFakeEditor;
begin
  LEditor := NewEditor(1, '<a><b/></a>');
  FSession.FormatDocument(LEditor);
  Assert.AreEqual(JoinLf(['<a>', '  <b/>', '</a>']), LEditor.Text);
end;

procedure TSessionTests.Test_FormatDocument_UsesIndentationOfTheEditor;
var
  LEditor: TFakeEditor;
begin
  LEditor := NewEditor(1, '{"a":1}');
  LEditor.Options.IndentWidth := 4;
  FSession.FormatDocument(LEditor);
  Assert.AreEqual(JoinLf(['{', '    "a": 1', '}']), LEditor.Text);
end;

procedure TSessionTests.Test_FormatDocument_AlreadyFormatted_DoesNotReplaceText;
var
  LEditor: TFakeEditor;
begin
  LEditor := NewEditor(1, JoinLf(['{', '  "a": 1', '}']));
  FSession.FormatDocument(LEditor);
  Assert.AreEqual(0, LEditor.ReplaceCount);
end;

procedure TSessionTests.Test_FormatDocument_AlreadyFormatted_StillBuildsTheTree;
var
  LEditor: TFakeEditor;
begin
  LEditor := NewEditor(1, JoinLf(['{', '  "a": 1', '}']));
  FSession.FormatDocument(LEditor);
  Assert.IsNotNull(FSession.SnapshotOf(1));
end;

procedure TSessionTests.Test_FormatDocument_Json_SetsJsonLanguage;
var
  LEditor: TFakeEditor;
begin
  LEditor := NewEditor(1, '{"a":1}');
  FSession.FormatDocument(LEditor);
  Assert.AreEqual(Ord(dfJson), Ord(LEditor.Language));
end;

procedure TSessionTests.Test_FormatDocument_Xml_SetsXmlLanguage;
var
  LEditor: TFakeEditor;
begin
  LEditor := NewEditor(1, '<a><b/></a>');
  FSession.FormatDocument(LEditor);
  Assert.AreEqual(Ord(dfXml), Ord(LEditor.Language));
end;

procedure TSessionTests.Test_FormatDocument_AlreadyFormatted_StillSetsLanguage;
var
  LEditor: TFakeEditor;
begin
  LEditor := NewEditor(1, JoinLf(['{', '  "a": 1', '}']));
  FSession.FormatDocument(LEditor);
  Assert.AreEqual(Ord(dfJson), Ord(LEditor.Language));
end;

procedure TSessionTests.Test_FormatDocument_JsonThenXmlInSameEditor_FollowsTheNewFormat;
var
  LEditor: TFakeEditor;
begin
  LEditor := NewEditor(1, '{"a":1}');
  FSession.FormatDocument(LEditor);
  LEditor.SetText('<a/>');
  FSession.FormatDocument(LEditor);
  Assert.AreEqual(Ord(dfXml), Ord(LEditor.Language));
end;

procedure TSessionTests.Test_FormatDocument_Invalid_DoesNotChangeLanguage;
var
  LEditor: TFakeEditor;
begin
  LEditor := NewEditor(1, '{"a":1,}');
  FSession.FormatDocument(LEditor);
  Assert.AreEqual(0, LEditor.LanguageCount);
end;

procedure TSessionTests.Test_FormatDocument_Unrecognized_DoesNotChangeLanguage;
var
  LEditor: TFakeEditor;
begin
  LEditor := NewEditor(1, 'texto qualquer');
  FSession.FormatDocument(LEditor);
  Assert.AreEqual(0, LEditor.LanguageCount);
end;

procedure TSessionTests.Test_FormatDocument_ReadOnlyThatNeedsChange_DoesNotChangeLanguage;
var
  LEditor: TFakeEditor;
begin
  LEditor := NewEditor(1, '{"a":1}');
  LEditor.ReadOnly := True;
  FSession.FormatDocument(LEditor);
  Assert.AreEqual(0, LEditor.LanguageCount);
end;

procedure TSessionTests.Test_FormatDocument_MultibyteCodePage_DoesNotChangeLanguage;
var
  LEditor: TFakeEditor;
begin
  LEditor := NewEditor(1, '{"a":1}');
  LEditor.Code := 932;
  FSession.FormatDocument(LEditor);
  Assert.AreEqual(0, LEditor.LanguageCount);
end;

procedure TSessionTests.Test_FormatDocument_PlainText_IsUnrecognizedAndUntouched;
var
  LEditor: TFakeEditor;
  LReport: TFormatReport;
begin
  LEditor := NewEditor(1, 'texto qualquer');
  LReport := FSession.FormatDocument(LEditor);
  Assert.AreEqual('1|texto qualquer|0', Format('%d|%s|%d', [Ord(LReport.Status), LEditor.Text, LEditor.ReplaceCount]));
end;

procedure TSessionTests.Test_FormatDocument_EmptyDocument_IsUnrecognized;
begin
  Assert.AreEqual(Ord(fsUnrecognized), Ord(FSession.FormatDocument(NewEditor(1, '')).Status));
end;

procedure TSessionTests.Test_FormatDocument_InvalidJson_ReportsPositionAndLeavesText;
var
  LEditor: TFakeEditor;
  LReport: TFormatReport;
begin
  LEditor := NewEditor(1, '{'#10'"a": 1,'#10'}');
  LReport := FSession.FormatDocument(LEditor);
  Assert.AreEqual('2@3:1|0', Format('%d@%d:%d|%d', [Ord(LReport.Status), LReport.Error.Line, LReport.Error.Column,
    LEditor.ReplaceCount]));
end;

procedure TSessionTests.Test_FormatDocument_InvalidXml_ReportsPositionAndLeavesText;
var
  LEditor: TFakeEditor;
  LReport: TFormatReport;
begin
  LEditor := NewEditor(1, '<a>'#10'<b></c></a>');
  LReport := FSession.FormatDocument(LEditor);
  Assert.AreEqual('2@2:6|0', Format('%d@%d:%d|%d', [Ord(LReport.Status), LReport.Error.Line, LReport.Error.Column,
    LEditor.ReplaceCount]));
end;

procedure TSessionTests.Test_FormatDocument_InvalidAfterValid_KeepsPreviousSnapshot;
var
  LEditor: TFakeEditor;
  LBefore: IDocumentSnapshot;
begin
  LEditor := NewEditor(1, '{"a":1}');
  FSession.FormatDocument(LEditor);
  LBefore := FSession.SnapshotOf(1);
  LEditor.SetText('{"a":1,}');
  FSession.FormatDocument(LEditor);
  Assert.IsTrue(LBefore = FSession.SnapshotOf(1));
end;

procedure TSessionTests.Test_FormatDocument_ReadOnlyThatNeedsChange_RefusesAndLeavesText;
var
  LEditor: TFakeEditor;
  LReport: TFormatReport;
begin
  LEditor := NewEditor(1, '{"a":1}');
  LEditor.ReadOnly := True;
  LReport := FSession.FormatDocument(LEditor);
  Assert.AreEqual('3|{"a":1}|0', Format('%d|%s|%d', [Ord(LReport.Status), LEditor.Text, LEditor.ReplaceCount]));
end;

procedure TSessionTests.Test_FormatDocument_ReadOnlyAlreadyFormatted_BuildsTheTree;
var
  LEditor: TFakeEditor;
begin
  LEditor := NewEditor(1, JoinLf(['{', '  "a": 1', '}']));
  LEditor.ReadOnly := True;
  Assert.AreEqual(Ord(fsFormatted), Ord(FSession.FormatDocument(LEditor).Status));
end;

procedure TSessionTests.Test_FormatDocument_MultibyteCodePage_IsRefused;
var
  LEditor: TFakeEditor;
  LReport: TFormatReport;
begin
  LEditor := NewEditor(1, '{"a":1}');
  LEditor.Code := 932; { Shift-JIS }
  LReport := FSession.FormatDocument(LEditor);
  Assert.AreEqual('4|{"a":1}', Format('%d|%s', [Ord(LReport.Status), LEditor.Text]));
end;

procedure TSessionTests.Test_FormatDocument_AnsiCodePage_IsAccepted;
var
  LEditor: TFakeEditor;
begin
  LEditor := NewEditor(1, '{"a":1}');
  LEditor.Code := 0;
  Assert.AreEqual(Ord(fsFormatted), Ord(FSession.FormatDocument(LEditor).Status));
end;

procedure TSessionTests.Test_IsCurrent_RightAfterFormat_IsTrue;
var
  LEditor: TFakeEditor;
begin
  LEditor := NewEditor(1, '{"a":1}');
  FSession.FormatDocument(LEditor);
  Assert.IsTrue(FSession.IsCurrent(LEditor));
end;

procedure TSessionTests.Test_IsCurrent_AfterEdit_IsFalse;
var
  LEditor: TFakeEditor;
begin
  LEditor := NewEditor(1, '{"a":1}');
  FSession.FormatDocument(LEditor);
  LEditor.SetText(LEditor.Text + ' ');
  Assert.IsFalse(FSession.IsCurrent(LEditor));
end;

procedure TSessionTests.Test_IsCurrent_AfterEditIsUndone_IsTrue;
var
  LEditor: TFakeEditor;
  LFormatted: string;
begin
  LEditor := NewEditor(1, '{"a":1}');
  FSession.FormatDocument(LEditor);
  LFormatted := LEditor.Text;
  LEditor.SetText(LFormatted + 'x');
  LEditor.SetText(LFormatted);
  Assert.IsTrue(FSession.IsCurrent(LEditor));
end;

procedure TSessionTests.Test_IsCurrent_SameLengthDifferentContent_IsFalse;
var
  LEditor: TFakeEditor;
begin
  LEditor := NewEditor(1, '{"a":1}');
  FSession.FormatDocument(LEditor);
  LEditor.SetText(StringReplace(LEditor.Text, '1', '2', []));
  Assert.IsFalse(FSession.IsCurrent(LEditor));
end;

procedure TSessionTests.Test_IsCurrent_BeforeAnyFormat_IsFalse;
begin
  Assert.IsFalse(FSession.IsCurrent(NewEditor(1, '{"a":1}')));
end;

procedure TSessionTests.Test_FormatDocument_AgainAfterEdit_MakesTreeCurrentAgain;
var
  LEditor: TFakeEditor;
begin
  LEditor := NewEditor(1, '{"a":1}');
  FSession.FormatDocument(LEditor);
  LEditor.SetText('{"a":1,"b":2}');
  FSession.FormatDocument(LEditor);
  Assert.IsTrue(FSession.IsCurrent(LEditor));
end;

procedure TSessionTests.Test_SnapshotOf_TwoBuffers_AreIndependent;
var
  LA: TFakeEditor;
  LB: TFakeEditor;
begin
  LA := NewEditor(1, '{"a":1}');
  LB := NewEditor(2, '[1,2,3]');
  FSession.FormatDocument(LA);
  FSession.FormatDocument(LB);
  Assert.AreEqual('2|4', Format('%d|%d', [FSession.SnapshotOf(1).Tree.Count, FSession.SnapshotOf(2).Tree.Count]));
end;

procedure TSessionTests.Test_Discard_RemovesOnlyThatBuffer;
begin
  FSession.FormatDocument(NewEditor(1, '{"a":1}'));
  FSession.FormatDocument(NewEditor(2, '{"b":2}'));
  FSession.Discard(2);
  Assert.AreEqual('True|True', BoolToStr(FSession.SnapshotOf(1) <> nil, True) + '|' +
    BoolToStr(FSession.SnapshotOf(2) = nil, True));
end;

procedure TSessionTests.Test_Snapshot_LabelOf_UsesTheFormattedText;
begin
  FSession.FormatDocument(NewEditor(1, '{"nome":"Ana"}'));
  Assert.AreEqual('nome: "Ana"', FSession.SnapshotOf(1).LabelOf(1));
end;

procedure TSessionTests.Test_Snapshot_LabelOf_Utf8DecodesAccents;
begin
  FSession.FormatDocument(NewEditor(1, '{"café":"João"}'));
  Assert.AreEqual('café: "João"', FSession.SnapshotOf(1).LabelOf(1));
end;

procedure TSessionTests.Test_FindNodeAtPoint_Current_ReturnsDeepestNode;
var
  LEditor: TFakeEditor;
begin
  LEditor := NewEditor(1, '{"a":{"bb":1}}');
  FSession.FormatDocument(LEditor);
  LEditor.PointPosition := PositionOf(LEditor.Text, '1');
  { nós: 0 raiz, 1 "a", 2 "bb" }
  Assert.AreEqual(2, FSession.FindNodeAtPoint(LEditor, 10, 10));
end;

procedure TSessionTests.Test_FindNodeAtPoint_Stale_ReturnsNone;
var
  LEditor: TFakeEditor;
begin
  LEditor := NewEditor(1, '{"a":{"bb":1}}');
  FSession.FormatDocument(LEditor);
  LEditor.PointPosition := PositionOf(LEditor.Text, '1');
  LEditor.SetText(LEditor.Text + ' ');
  Assert.AreEqual(-1, FSession.FindNodeAtPoint(LEditor, 10, 10));
end;

procedure TSessionTests.Test_FindNodeAtPoint_NoTextUnderPoint_ReturnsNone;
var
  LEditor: TFakeEditor;
begin
  LEditor := NewEditor(1, '{"a":1}');
  FSession.FormatDocument(LEditor);
  LEditor.PointPosition := -1;
  Assert.AreEqual(-1, FSession.FindNodeAtPoint(LEditor, 500, 500));
end;

procedure TSessionTests.Test_FindNodeAtPoint_BeforeAnyFormat_ReturnsNone;
var
  LEditor: TFakeEditor;
begin
  LEditor := NewEditor(1, '{"a":1}');
  LEditor.PointPosition := 2;
  Assert.AreEqual(-1, FSession.FindNodeAtPoint(LEditor, 10, 10));
end;

procedure TSessionTests.Test_RevealNode_Current_SelectsTheIdentifier;
var
  LEditor: TFakeEditor;
begin
  LEditor := NewEditor(1, '{"a":{"bb":1}}');
  FSession.FormatDocument(LEditor);
  Assert.IsTrue(FSession.RevealNode(LEditor, 2));
  Assert.AreEqual('bb', Copy(LEditor.Text, LEditor.SelectedStart + 1, LEditor.SelectedEnd - LEditor.SelectedStart));
end;

procedure TSessionTests.Test_RevealNode_Stale_DoesNotTouchTheEditor;
var
  LEditor: TFakeEditor;
begin
  LEditor := NewEditor(1, '{"a":{"bb":1}}');
  FSession.FormatDocument(LEditor);
  LEditor.SetText(LEditor.Text + ' ');
  Assert.AreEqual('False|0', BoolToStr(FSession.RevealNode(LEditor, 2), True) + '|' + IntToStr(LEditor.SelectCount));
end;

procedure TSessionTests.Test_RevealNode_InvalidIndex_DoesNotTouchTheEditor;
var
  LEditor: TFakeEditor;
begin
  LEditor := NewEditor(1, '{"a":1}');
  FSession.FormatDocument(LEditor);
  Assert.AreEqual('False|False|0', BoolToStr(FSession.RevealNode(LEditor, -1), True) + '|' +
    BoolToStr(FSession.RevealNode(LEditor, 99), True) + '|' + IntToStr(LEditor.SelectCount));
end;

procedure TSessionTests.Test_RevealNode_AfterNewFormat_WorksAgain;
var
  LEditor: TFakeEditor;
begin
  LEditor := NewEditor(1, '{"a":1}');
  FSession.FormatDocument(LEditor);
  LEditor.SetText('{"a":1,"b":2}');
  FSession.FormatDocument(LEditor);
  Assert.IsTrue(FSession.RevealNode(LEditor, 2));
end;

procedure TSessionTests.Test_RevealNode_SameNameFields_SelectsTheRightOccurrence;
var
  LEditor: TFakeEditor;
  LFirst: NativeInt;
begin
  LEditor := NewEditor(1, '{"id":{"id":1},"x":{"id":2}}');
  FSession.FormatDocument(LEditor);
  { nós: 0 raiz, 1 id, 2 id (interno), 3 x, 4 id (dentro de x) }
  FSession.RevealNode(LEditor, 4);
  LFirst := LEditor.SelectedStart;
  Assert.AreEqual('id": 2', Copy(LEditor.Text, LFirst + 1, 6));
end;

initialization
  TDUnitX.RegisterTestFixture(TSessionTests);

end.
