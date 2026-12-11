unit MyFormatView.Core.Json;

{ Parser e escritor de JSON que operam sobre os bytes do documento.
  O parser registra a posição de cada nó; o escritor copia os literais como estão e só
  reorganiza o espaço em branco. O parser não usa recursão: o aninhamento fica limitado
  por C_MAX_DEPTH e usa uma pilha explícita. }

interface

uses
  System.SysUtils,
  MyFormatView.Core.Nodes,
  MyFormatView.Core.Parser;

type
  TJsonProcessor = class(TInterfacedObject, IDocumentProcessor)
  public
    function Parse(const ASource: TBytes): TParseResult;
    function Format(const ASource: TBytes; const AOptions: TFormatOptions): TFormatResult;
  end;

implementation

type
  TFrameState = (fsFirst, fsAfterValue, fsAfterComma);

  TValueContext = record
    Parent: Integer;
    ItemIndex: Integer;
    RangeStart: NativeInt;
    KeyStart: NativeInt;
    KeyEnd: NativeInt;
  end;

  TJsonParser = class
  strict private
    FSource: TBytes;
    FLength: NativeInt;
    FPos: NativeInt;
    FTree: TDocTree;
    FStack: TArray<Integer>;
    FStates: TArray<TFrameState>;
    FDepth: Integer;
    function PeekByte: Integer;
    procedure SkipWhitespace;
    procedure Fail(APosition: NativeInt; const AText: string);
    function IsDelimiterAt(APosition: NativeInt): Boolean;
    function SkipUnicodeEscape(APosition: NativeInt): NativeInt;
    function SkipEscape(APosition: NativeInt): NativeInt;
    function SkipDigits(APosition: NativeInt; ARequired: Boolean): NativeInt;
    function ScanString: NativeInt;
    function ScanNumber: NativeInt;
    function ScanLiteral(const AWord: string): NativeInt;
    function ScanBareToken: NativeInt;
    procedure AddScalar(const AContext: TValueContext; AStart, AEnd: NativeInt);
    procedure OpenContainer(const AContext: TValueContext; AKind: TNodeKind);
    procedure CloseContainer;
    procedure ReadValue(const AContext: TValueContext);
    procedure ReadMember(ATop: Integer);
    procedure ReadItem(ATop: Integer);
    procedure ReadElement(ATop: Integer);
    procedure StepContainer;
    function Closer(ATop: Integer): Byte;
    procedure ParseDocument;
  public
    constructor Create(const ASource: TBytes);
    function Run: TParseResult;
  end;

  TJsonWriter = class
  strict private
    FSource: TBytes;
    FOutput: TByteWriter;
    FEol: TBytes;
    FIndent: TBytes;
    FDepth: Integer;
    procedure NewLine;
    function NextSignificant(APosition: NativeInt): NativeInt;
    function CopyString(APosition: NativeInt): NativeInt;
    function CopyBareToken(APosition: NativeInt): NativeInt;
    function OpenBracket(APosition: NativeInt): NativeInt;
    function CloseBracket(APosition: NativeInt): NativeInt;
    function Step(APosition: NativeInt): NativeInt;
  public
    constructor Create(const ASource: TBytes; const AOptions: TFormatOptions);
    destructor Destroy; override;
    function Run: TBytes;
  end;

{ TJsonParser }

constructor TJsonParser.Create(const ASource: TBytes);
begin
  inherited Create;
  FSource := ASource;
  FLength := Length(ASource);
  SetLength(FStack, C_MAX_DEPTH + 1);
  SetLength(FStates, C_MAX_DEPTH + 1);
end;

procedure TJsonParser.Fail(APosition: NativeInt; const AText: string);
begin
  raise EDocumentSyntax.Create(APosition, AText);
end;

function TJsonParser.PeekByte: Integer;
begin
  if FPos < FLength then
    Result := FSource[FPos]
  else
    Result := -1;
end;

procedure TJsonParser.SkipWhitespace;
begin
  while (FPos < FLength) and IsWhitespaceByte(FSource[FPos]) do
    Inc(FPos);
end;

function TJsonParser.IsDelimiterAt(APosition: NativeInt): Boolean;
begin
  Result := (APosition >= FLength) or IsWhitespaceByte(FSource[APosition]) or
    (FSource[APosition] = Ord(',')) or (FSource[APosition] = Ord(']')) or (FSource[APosition] = Ord('}'));
end;

function TJsonParser.SkipUnicodeEscape(APosition: NativeInt): NativeInt;
var
  LIndex: Integer;
begin
  for LIndex := 2 to 5 do
  begin
    if (APosition + LIndex >= FLength) or
      not (AnsiChar(FSource[APosition + LIndex]) in ['0'..'9', 'a'..'f', 'A'..'F']) then
      Fail(APosition, 'Escape \u inválido: esperados 4 dígitos hexadecimais');
  end;
  Result := APosition + 6;
end;

function TJsonParser.SkipEscape(APosition: NativeInt): NativeInt;
begin
  Result := APosition + 2;
  if APosition + 1 >= FLength then
    Fail(APosition, 'String não terminada');
  case AnsiChar(FSource[APosition + 1]) of
    '"', '\', '/', 'b', 'f', 'n', 'r', 't': ;
    'u': Result := SkipUnicodeEscape(APosition);
  else
    Fail(APosition, 'Sequência de escape inválida na string');
  end;
end;

function TJsonParser.ScanString: NativeInt;
var
  LDone: Boolean;
  LByte: Byte;
begin
  Result := FPos + 1;
  LDone := False;
  while not LDone do
  begin
    if Result >= FLength then
      Fail(FPos, 'String não terminada');
    LByte := FSource[Result];
    if LByte = Ord('"') then
    begin
      Inc(Result);
      LDone := True;
    end
    else if LByte < 32 then
      Fail(Result, 'Caractere de controle dentro da string')
    else if LByte = Ord('\') then
      Result := SkipEscape(Result)
    else
      Inc(Result);
  end;
end;

function TJsonParser.SkipDigits(APosition: NativeInt; ARequired: Boolean): NativeInt;
begin
  Result := APosition;
  while (Result < FLength) and (AnsiChar(FSource[Result]) in ['0'..'9']) do
    Inc(Result);
  if ARequired and (Result = APosition) then
    Fail(FPos, 'Número inválido');
end;

function TJsonParser.ScanNumber: NativeInt;
begin
  Result := FPos;
  if FSource[Result] = Ord('-') then
    Inc(Result);
  if (Result < FLength) and (FSource[Result] = Ord('0')) then
    Inc(Result)
  else
    Result := SkipDigits(Result, True);
  if (Result < FLength) and (FSource[Result] = Ord('.')) then
    Result := SkipDigits(Result + 1, True);
  if (Result < FLength) and (AnsiChar(FSource[Result]) in ['e', 'E']) then
  begin
    Inc(Result);
    if (Result < FLength) and (AnsiChar(FSource[Result]) in ['+', '-']) then
      Inc(Result);
    Result := SkipDigits(Result, True);
  end;
  if not IsDelimiterAt(Result) then
    Fail(FPos, 'Número inválido');
end;

function TJsonParser.ScanLiteral(const AWord: string): NativeInt;
var
  LIndex: Integer;
begin
  Result := FPos + Length(AWord);
  for LIndex := 1 to Length(AWord) do
  begin
    if (FPos + LIndex - 1 >= FLength) or (FSource[FPos + LIndex - 1] <> Ord(AWord[LIndex])) then
      Fail(FPos, 'Valor inválido');
  end;
  if not IsDelimiterAt(Result) then
    Fail(FPos, 'Valor inválido');
end;

function TJsonParser.ScanBareToken: NativeInt;
begin
  case PeekByte of
    Ord('t'): Result := ScanLiteral('true');
    Ord('f'): Result := ScanLiteral('false');
    Ord('n'): Result := ScanLiteral('null');
    Ord('-'), Ord('0')..Ord('9'): Result := ScanNumber;
  else
    Fail(FPos, 'Esperado um valor JSON');
    Result := FPos;
  end;
end;

procedure TJsonParser.AddScalar(const AContext: TValueContext; AStart, AEnd: NativeInt);
var
  LNode: TDocNode;
begin
  LNode := TDocNode.New(nkScalar);
  LNode.ItemIndex := AContext.ItemIndex;
  LNode.RangeStart := AContext.RangeStart;
  LNode.RangeEnd := AEnd;
  LNode.ValueStart := AStart;
  LNode.ValueEnd := AEnd;
  if AContext.KeyStart >= 0 then
  begin
    LNode.NameStart := AContext.KeyStart;
    LNode.NameEnd := AContext.KeyEnd;
  end
  else
  begin
    LNode.NameStart := AStart;
    LNode.NameEnd := AEnd;
  end;
  FTree.Add(AContext.Parent, LNode);
  FPos := AEnd;
end;

procedure TJsonParser.OpenContainer(const AContext: TValueContext; AKind: TNodeKind);
var
  LNode: TDocNode;
begin
  if FDepth >= C_MAX_DEPTH then
    Fail(FPos, Format('Aninhamento maior que %d níveis', [C_MAX_DEPTH]));
  LNode := TDocNode.New(AKind);
  LNode.ItemIndex := AContext.ItemIndex;
  LNode.RangeStart := AContext.RangeStart;
  LNode.ValueStart := FPos;
  if AContext.KeyStart >= 0 then
  begin
    LNode.NameStart := AContext.KeyStart;
    LNode.NameEnd := AContext.KeyEnd;
  end
  else
  begin
    LNode.NameStart := FPos;
    LNode.NameEnd := FPos + 1;
  end;
  FStack[FDepth] := FTree.Add(AContext.Parent, LNode);
  FStates[FDepth] := fsFirst;
  Inc(FDepth);
  Inc(FPos);
end;

procedure TJsonParser.CloseContainer;
var
  LNode: PDocNode;
begin
  LNode := FTree.Ref(FStack[FDepth - 1]);
  LNode.RangeEnd := FPos + 1;
  LNode.ValueEnd := FPos + 1;
  Dec(FDepth);
  Inc(FPos);
end;

procedure TJsonParser.ReadValue(const AContext: TValueContext);
var
  LStart: NativeInt;
begin
  LStart := FPos;
  case PeekByte of
    Ord('{'): OpenContainer(AContext, nkObject);
    Ord('['): OpenContainer(AContext, nkArray);
    Ord('"'): AddScalar(AContext, LStart, ScanString);
  else
    AddScalar(AContext, LStart, ScanBareToken);
  end;
end;

function TJsonParser.Closer(ATop: Integer): Byte;
begin
  if FTree.Ref(FStack[ATop]).Kind = nkObject then
    Result := Ord('}')
  else
    Result := Ord(']');
end;

procedure TJsonParser.ReadMember(ATop: Integer);
var
  LContext: TValueContext;
  LKeyEnd: NativeInt;
begin
  if PeekByte = Closer(ATop) then
    Fail(FPos, 'Vírgula sobrando antes de "}"');
  if PeekByte <> Ord('"') then
    Fail(FPos, 'Esperada uma chave entre aspas');
  LContext.Parent := FStack[ATop];
  LContext.ItemIndex := -1;
  LContext.RangeStart := FPos;
  LKeyEnd := ScanString;
  LContext.KeyStart := FPos + 1;
  LContext.KeyEnd := LKeyEnd - 1;
  FPos := LKeyEnd;
  SkipWhitespace;
  if PeekByte <> Ord(':') then
    Fail(FPos, 'Esperado ":" depois da chave');
  Inc(FPos);
  SkipWhitespace;
  FStates[ATop] := fsAfterValue;
  ReadValue(LContext);
end;

procedure TJsonParser.ReadItem(ATop: Integer);
var
  LContext: TValueContext;
begin
  if PeekByte = Closer(ATop) then
    Fail(FPos, 'Vírgula sobrando antes de "]"');
  LContext.Parent := FStack[ATop];
  LContext.ItemIndex := FTree.Ref(FStack[ATop]).ChildCount;
  LContext.RangeStart := FPos;
  LContext.KeyStart := -1;
  LContext.KeyEnd := -1;
  FStates[ATop] := fsAfterValue;
  ReadValue(LContext);
end;

procedure TJsonParser.ReadElement(ATop: Integer);
begin
  if FTree.Ref(FStack[ATop]).Kind = nkObject then
    ReadMember(ATop)
  else
    ReadItem(ATop);
end;

procedure TJsonParser.StepContainer;
var
  LTop: Integer;
  LCloser: Byte;
begin
  SkipWhitespace;
  LTop := FDepth - 1;
  LCloser := Closer(LTop);
  case FStates[LTop] of
    fsFirst:
      if PeekByte = LCloser then
        CloseContainer
      else
        ReadElement(LTop);
    fsAfterValue:
      if PeekByte = Ord(',') then
      begin
        Inc(FPos);
        FStates[LTop] := fsAfterComma;
        SkipWhitespace;
      end
      else if PeekByte = LCloser then
        CloseContainer
      else
        Fail(FPos, Format('Esperado "," ou "%s"', [Char(LCloser)]));
    fsAfterComma:
      ReadElement(LTop);
  end;
end;

procedure TJsonParser.ParseDocument;
var
  LContext: TValueContext;
begin
  if HasUtf8Bom(FSource) then
    FPos := 3;
  SkipWhitespace;
  LContext.Parent := -1;
  LContext.ItemIndex := -1;
  LContext.RangeStart := FPos;
  LContext.KeyStart := -1;
  LContext.KeyEnd := -1;
  ReadValue(LContext);
  while FDepth > 0 do
    StepContainer;
  SkipWhitespace;
  if FPos < FLength then
    Fail(FPos, 'Conteúdo inesperado depois do fim do documento');
end;

function TJsonParser.Run: TParseResult;
begin
  Result := Default(TParseResult);
  try
    ParseDocument;
    Result.Success := True;
    Result.Tree := FTree;
  except
    on LError: EDocumentSyntax do
      Result.Error := TParseError.At(FSource, LError.Position, LError.Message);
  end;
end;

{ TJsonWriter }

constructor TJsonWriter.Create(const ASource: TBytes; const AOptions: TFormatOptions);
begin
  inherited Create;
  FSource := ASource;
  FOutput := TByteWriter.Create;
  FEol := AOptions.EolBytes;
  FIndent := AOptions.IndentUnit;
end;

destructor TJsonWriter.Destroy;
begin
  FOutput.Free;
  inherited;
end;

procedure TJsonWriter.NewLine;
begin
  FOutput.Append(FEol);
  FOutput.AppendRepeated(FIndent, FDepth);
end;

function TJsonWriter.NextSignificant(APosition: NativeInt): NativeInt;
begin
  Result := APosition;
  while (Result < Length(FSource)) and IsWhitespaceByte(FSource[Result]) do
    Inc(Result);
end;

function TJsonWriter.CopyString(APosition: NativeInt): NativeInt;
begin
  Result := APosition + 1;
  while FSource[Result] <> Ord('"') do
  begin
    if FSource[Result] = Ord('\') then
      Inc(Result, 2)
    else
      Inc(Result);
  end;
  Inc(Result);
  FOutput.Append(FSource, APosition, Result);
end;

function TJsonWriter.CopyBareToken(APosition: NativeInt): NativeInt;
begin
  Result := APosition;
  while (Result < Length(FSource)) and not IsWhitespaceByte(FSource[Result]) and
    not (AnsiChar(FSource[Result]) in [',', ']', '}', ':']) do
    Inc(Result);
  FOutput.Append(FSource, APosition, Result);
end;

function TJsonWriter.OpenBracket(APosition: NativeInt): NativeInt;
var
  LNext: NativeInt;
  LOpen: Byte;
  LClose: Byte;
begin
  LOpen := FSource[APosition];
  if LOpen = Ord('{') then
    LClose := Ord('}')
  else
    LClose := Ord(']');
  LNext := NextSignificant(APosition + 1);
  FOutput.Append(LOpen);
  if (LNext < Length(FSource)) and (FSource[LNext] = LClose) then
  begin
    FOutput.Append(LClose);
    Result := LNext + 1;
  end
  else
  begin
    Inc(FDepth);
    NewLine;
    Result := APosition + 1;
  end;
end;

function TJsonWriter.CloseBracket(APosition: NativeInt): NativeInt;
begin
  Dec(FDepth);
  NewLine;
  FOutput.Append(FSource[APosition]);
  Result := APosition + 1;
end;

function TJsonWriter.Step(APosition: NativeInt): NativeInt;
begin
  Result := APosition + 1;
  case AnsiChar(FSource[APosition]) of
    '{', '[': Result := OpenBracket(APosition);
    '}', ']': Result := CloseBracket(APosition);
    ',':
      begin
        FOutput.Append(Ord(','));
        NewLine;
      end;
    ':':
      begin
        FOutput.Append(Ord(':'));
        FOutput.Append(Ord(' '));
      end;
    '"': Result := CopyString(APosition);
  else
    if not IsWhitespaceByte(FSource[APosition]) then
      Result := CopyBareToken(APosition);
  end;
end;

function TJsonWriter.Run: TBytes;
var
  LPos: NativeInt;
begin
  LPos := 0;
  if HasUtf8Bom(FSource) then
  begin
    FOutput.Append(FSource, 0, 3);
    LPos := 3;
  end;
  while LPos < Length(FSource) do
    LPos := Step(LPos);
  if EndsWithLineBreak(FSource) then
    FOutput.Append(FEol);
  Result := FOutput.ToBytes;
end;

{ TJsonProcessor }

function TJsonProcessor.Parse(const ASource: TBytes): TParseResult;
var
  LParser: TJsonParser;
begin
  LParser := TJsonParser.Create(ASource);
  try
    Result := LParser.Run;
  finally
    LParser.Free;
  end;
end;

function TJsonProcessor.Format(const ASource: TBytes; const AOptions: TFormatOptions): TFormatResult;
var
  LCheck: TParseResult;
  LWriter: TJsonWriter;
begin
  Result := Default(TFormatResult);
  LCheck := Parse(ASource);
  if not LCheck.Success then
    Result.Error := LCheck.Error
  else
  begin
    LWriter := TJsonWriter.Create(ASource, AOptions);
    try
      Result.Output := LWriter.Run;
      Result.Success := True;
    finally
      LWriter.Free;
    end;
  end;
end;

end.
