unit MyFormatView.Plugin.Session;

{ Estado por documento e as operações que ligam o núcleo ao editor. Não conhece o Notepad++ nem o Scintilla:
  fala com o editor por IDocumentEditor, o que permite testar tudo com um editor em memória. }

interface

uses
  System.Generics.Collections,
  System.SysUtils,
  MyFormatView.Core.Nodes,
  MyFormatView.Core.Parser,
  MyFormatView.Core.Service,
  MyFormatView.Core.Snapshot;

type
  { O que a sessão precisa de um editor. Posições são deslocamentos em bytes, como no Scintilla. }
  IDocumentEditor = interface
    ['{9B3E5F6A-2C41-4D7B-8E15-6A0D3C9F7B21}']
    function BufferId: NativeUInt;
    function TextLength: NativeInt;
    function ReadText: TBytes;
    { 65001 para UTF-8, 0 para ANSI de um byte; qualquer outro valor é uma página de código multibyte. }
    function CodePage: Integer;
    function IsReadOnly: Boolean;
    function FormatOptions: TFormatOptions;
    { Troca o documento inteiro em uma única ação de desfazer. }
    procedure ReplaceText(const AText: TBytes);
    { Põe o documento na linguagem do formato (realce de sintaxe). Não altera o texto nem o desfazer. }
    procedure ApplyLanguage(AFormat: TDocumentFormat);
    { Posição do texto sob o ponto do cliente, ou -1 quando o ponto não está sobre texto. }
    function PositionAtPoint(AX, AY: Integer): NativeInt;
    { Seleciona o intervalo, expandindo o que estiver recolhido, rolando até ele e levando o foco ao editor. }
    procedure Select(AStart, AEnd: NativeInt);
    { Põe o cursor na posição, sem seleção, e leva o foco ao editor; não rola o texto. Substitui o clique do usuário,
      quando o plugin o trata no lugar do editor. }
    procedure MoveCaret(APosition: NativeInt);
  end;

  TFormatStatus = (fsFormatted, fsUnrecognized, fsInvalid, fsReadOnly, fsUnsupportedEncoding);

  TFormatReport = record
    Status: TFormatStatus;
    { Preenchido quando Status é fsInvalid. }
    Error: TParseError;
    { Verdadeiro quando o texto do editor foi substituído. }
    TextChanged: Boolean;
    { Preenchido quando Status é fsFormatted. }
    Snapshot: IDocumentSnapshot;
  end;

  TSession = class
  strict private
    FService: TDocumentService;
    FSnapshots: TDictionary<NativeUInt, IDocumentSnapshot>;
    function CurrentSnapshot(const AEditor: IDocumentEditor): IDocumentSnapshot;
  public
    { Assume a posse do serviço. }
    constructor Create(AService: TDocumentService);
    destructor Destroy; override;
    function FormatDocument(const AEditor: IDocumentEditor): TFormatReport;
    { A última árvore do documento do editor, mesmo desatualizada; nil se ainda não houve F8 válido. }
    function SnapshotOf(ABufferId: NativeUInt): IDocumentSnapshot;
    { Verdadeiro quando o documento tem árvore e o texto atual é igual ao texto do último F8. }
    function IsCurrent(const AEditor: IDocumentEditor): Boolean;
    { Nó mais interno sob o ponto; -1 se não há texto ali ou se a árvore está desatualizada. }
    function FindNodeAtPoint(const AEditor: IDocumentEditor; AX, AY: Integer): Integer;
    { Seleciona o identificador do nó; devolve False, sem tocar no editor, se a árvore está desatualizada. }
    function RevealNode(const AEditor: IDocumentEditor; ANode: Integer): Boolean;
    procedure Discard(ABufferId: NativeUInt);
  end;

implementation

uses
  MyFormatView.Core.Locator;

const
  C_CODEPAGE_ANSI = 0;
  C_CODEPAGE_UTF8 = 65001;

function SameBytes(const ALeft, ARight: TBytes): Boolean;
begin
  Result := Length(ALeft) = Length(ARight);
  if Result and (Length(ALeft) > 0) then
    Result := CompareMem(@ALeft[0], @ARight[0], Length(ALeft));
end;

{ TSession }

constructor TSession.Create(AService: TDocumentService);
begin
  inherited Create;
  FService := AService;
  FSnapshots := TDictionary<NativeUInt, IDocumentSnapshot>.Create;
end;

destructor TSession.Destroy;
begin
  FSnapshots.Free;
  FService.Free;
  inherited;
end;

function TSession.SnapshotOf(ABufferId: NativeUInt): IDocumentSnapshot;
begin
  if not FSnapshots.TryGetValue(ABufferId, Result) then
    Result := nil;
end;

procedure TSession.Discard(ABufferId: NativeUInt);
begin
  FSnapshots.Remove(ABufferId);
end;

function TSession.CurrentSnapshot(const AEditor: IDocumentEditor): IDocumentSnapshot;
begin
  Result := SnapshotOf(AEditor.BufferId);
  { Só lê o texto quando o tamanho coincide: digitar quase sempre muda o tamanho. }
  if (Result <> nil) and
    ((AEditor.TextLength <> Length(Result.Reference)) or not SameBytes(AEditor.ReadText, Result.Reference)) then
    Result := nil;
end;

function TSession.IsCurrent(const AEditor: IDocumentEditor): Boolean;
begin
  Result := CurrentSnapshot(AEditor) <> nil;
end;

function TSession.FormatDocument(const AEditor: IDocumentEditor): TFormatReport;
var
  LSource: TBytes;
  LOutcome: TDocumentOutcome;
  LCodePage: Integer;
begin
  Result := Default(TFormatReport);
  LCodePage := AEditor.CodePage;
  if (LCodePage <> C_CODEPAGE_UTF8) and (LCodePage <> C_CODEPAGE_ANSI) then
  begin
    Result.Status := fsUnsupportedEncoding;
    Exit;
  end;
  LSource := AEditor.ReadText;
  LOutcome := FService.Process(LSource, AEditor.FormatOptions);
  case LOutcome.Status of
    osUnrecognized:
      Result.Status := fsUnrecognized;
    osInvalid:
      begin
        Result.Status := fsInvalid;
        Result.Error := LOutcome.Error;
      end;
  else
    Result.TextChanged := not SameBytes(LOutcome.Output, LSource);
    if Result.TextChanged and AEditor.IsReadOnly then
      Result.Status := fsReadOnly
    else
    begin
      if Result.TextChanged then
        AEditor.ReplaceText(LOutcome.Output);
      Result.Status := fsFormatted;
      Result.Snapshot := TDocumentSnapshot.Create(LOutcome.Tree, LOutcome.Output, LOutcome.Format,
        LCodePage = C_CODEPAGE_UTF8);
      FSnapshots.AddOrSetValue(AEditor.BufferId, Result.Snapshot);
      AEditor.ApplyLanguage(LOutcome.Format);
    end;
  end;
end;

function TSession.FindNodeAtPoint(const AEditor: IDocumentEditor; AX, AY: Integer): Integer;
var
  LSnapshot: IDocumentSnapshot;
  LPosition: NativeInt;
begin
  Result := -1;
  LSnapshot := CurrentSnapshot(AEditor);
  if LSnapshot <> nil then
  begin
    LPosition := AEditor.PositionAtPoint(AX, AY);
    if LPosition >= 0 then
      Result := TNodeLocator.FindDeepest(LSnapshot.Tree, LPosition);
  end;
end;

function TSession.RevealNode(const AEditor: IDocumentEditor; ANode: Integer): Boolean;
var
  LSnapshot: IDocumentSnapshot;
  LTree: TDocTree;
begin
  Result := False;
  LSnapshot := CurrentSnapshot(AEditor);
  if LSnapshot <> nil then
  begin
    LTree := LSnapshot.Tree;
    if (ANode >= 0) and (ANode < LTree.Count) then
    begin
      AEditor.Select(LTree[ANode].NameStart, LTree[ANode].NameEnd);
      Result := True;
    end;
  end;
end;

end.
