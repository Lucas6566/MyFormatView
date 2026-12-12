unit MyFormatView.Core.Labels;

{ Monta o texto exibido para cada nó da árvore a partir dos bytes do documento. O texto sai em trechos, cada um com o
  papel que teria no realce de sintaxe do editor (nome da chave, número, string...), para que a tela possa pintá-lo
  com as cores do tema. }

interface

uses
  System.SysUtils,
  MyFormatView.Core.Nodes;

const
  C_MAX_LABEL_CHARS = 80;

type
  { Papel de um trecho do rótulo. Não há cor aqui: quem desenha escolhe a cor do estilo equivalente do editor. }
  TLabelRole = (
    { Texto comum: separadores, o conteúdo de um elemento XML. }
    lrText,
    { Nome de uma chave JSON ou de um elemento XML. }
    lrName,
    { Nome de um atributo XML, com o @. }
    lrAttribute,
    { String JSON entre aspas ou valor de um atributo XML. }
    lrString,
    lrNumber,
    { true, false e null. }
    lrKeyword,
    { Delimitadores de JSON: colchetes, chaves e dois-pontos. }
    lrOperator);

  TLabelRun = record
    Text: string;
    Role: TLabelRole;
  end;

  TLabelRuns = TArray<TLabelRun>;

  TNodeLabels = class
  strict private
    FSource: TBytes;
    FUtf8: Boolean;
    function Decode(AStart, AEnd: NativeInt): string;
    procedure AddJsonName(var ARuns: TLabelRuns; const ANode: TDocNode);
    procedure AddJsonScalar(var ARuns: TLabelRuns; const ANode: TDocNode);
    function JsonRuns(const ANode: TDocNode): TLabelRuns;
    function XmlRuns(const ANode: TDocNode): TLabelRuns;
  public
    constructor Create(const ASource: TBytes; AUtf8: Boolean);
    { O texto do nó em trechos; juntos, formam exatamente o resultado de Build. }
    function Runs(const ATree: TDocTree; AIndex: Integer): TLabelRuns;
    function Build(const ATree: TDocTree; AIndex: Integer): string;
  end;

{ Interpreta as sequências de escape de uma string JSON para exibição. Sequências incompletas ficam como estão. }
function UnescapeJson(const AText: string): string;

{ Troca quebras de linha e tabulações por espaço, reduz repetições de espaço e limita o tamanho. }
function ToPreview(const AText: string): string;

implementation

const
  C_MAX_DECODE_BYTES = 400;

function HexValue(AChar: Char): Integer;
begin
  case AChar of
    '0'..'9': Result := Ord(AChar) - Ord('0');
    'a'..'f': Result := Ord(AChar) - Ord('a') + 10;
    'A'..'F': Result := Ord(AChar) - Ord('A') + 10;
  else
    Result := -1;
  end;
end;

function UnicodeEscapeAt(const AText: string; AIndex: Integer): Integer;
var
  LOffset: Integer;
  LDigit: Integer;
begin
  Result := 0;
  LOffset := 1;
  while (Result >= 0) and (LOffset <= 4) do
  begin
    LDigit := HexValue(AText[AIndex + LOffset]);
    if LDigit < 0 then
      Result := -1
    else
      Result := Result * 16 + LDigit;
    Inc(LOffset);
  end;
end;

function SimpleEscape(AChar: Char): Char;
begin
  case AChar of
    'b', 'f', 'n', 'r', 't': Result := ' ';
  else
    Result := AChar;
  end;
end;

function UnicodeCodeAt(const AText: string; AIndex: Integer): Integer;
begin
  if AIndex + 5 <= Length(AText) then
    Result := UnicodeEscapeAt(AText, AIndex + 1)
  else
    Result := -1;
end;

function UnescapeJson(const AText: string): string;
var
  LIndex: Integer;
  LCode: Integer;
begin
  Result := '';
  LIndex := 1;
  while LIndex <= Length(AText) do
  begin
    if (AText[LIndex] <> '\') or (LIndex = Length(AText)) then
      Result := Result + AText[LIndex]
    else if AText[LIndex + 1] <> 'u' then
    begin
      Result := Result + SimpleEscape(AText[LIndex + 1]);
      Inc(LIndex);
    end
    else
    begin
      LCode := UnicodeCodeAt(AText, LIndex);
      if LCode < 0 then
        Result := Result + '\'
      else
      begin
        Result := Result + Char(LCode);
        Inc(LIndex, 5);
      end;
    end;
    Inc(LIndex);
  end;
end;

function ToPreview(const AText: string): string;
var
  LIndex: Integer;
  LChar: Char;
  LLastWasSpace: Boolean;
begin
  Result := '';
  LLastWasSpace := True;
  for LIndex := 1 to Length(AText) do
  begin
    LChar := AText[LIndex];
    if LChar < ' ' then
      LChar := ' ';
    if (LChar <> ' ') or not LLastWasSpace then
      Result := Result + LChar;
    LLastWasSpace := LChar = ' ';
  end;
  Result := Result.TrimRight;
  if Length(Result) > C_MAX_LABEL_CHARS then
    Result := Copy(Result, 1, C_MAX_LABEL_CHARS) + '…';
end;

{ TNodeLabels }

constructor TNodeLabels.Create(const ASource: TBytes; AUtf8: Boolean);
begin
  inherited Create;
  FSource := ASource;
  FUtf8 := AUtf8;
end;

function TNodeLabels.Decode(AStart, AEnd: NativeInt): string;
begin
  if AEnd > AStart + C_MAX_DECODE_BYTES then
    AEnd := AStart + C_MAX_DECODE_BYTES;
  if AEnd <= AStart then
    Result := ''
  else if FUtf8 then
    Result := TEncoding.UTF8.GetString(FSource, AStart, AEnd - AStart)
  else
    Result := TEncoding.ANSI.GetString(FSource, AStart, AEnd - AStart);
end;

{ Acrescenta um trecho; texto vazio não gera trecho. }
procedure AddRun(var ARuns: TLabelRuns; const AText: string; ARole: TLabelRole);
begin
  if AText = '' then
    Exit;
  SetLength(ARuns, Length(ARuns) + 1);
  ARuns[High(ARuns)].Text := AText;
  ARuns[High(ARuns)].Role := ARole;
end;

{ O papel de um literal JSON que não é string, pela sua primeira letra: número, true, false ou null. }
function BareTokenRole(const AToken: string): TLabelRole;
begin
  Result := lrText;
  if AToken <> '' then
    if CharInSet(AToken[1], ['-', '0'..'9']) then
      Result := lrNumber
    else if CharInSet(AToken[1], ['t', 'f', 'n']) then
      Result := lrKeyword;
end;

procedure TNodeLabels.AddJsonName(var ARuns: TLabelRuns; const ANode: TDocNode);
begin
  if ANode.Parent < 0 then
    Exit;
  if ANode.ItemIndex >= 0 then
  begin
    AddRun(ARuns, '[', lrOperator);
    AddRun(ARuns, IntToStr(ANode.ItemIndex), lrNumber);
    AddRun(ARuns, ']', lrOperator);
  end
  else
    AddRun(ARuns, ToPreview(UnescapeJson(Decode(ANode.NameStart, ANode.NameEnd))), lrName);
end;

procedure TNodeLabels.AddJsonScalar(var ARuns: TLabelRuns; const ANode: TDocNode);
var
  LToken: string;
  LText: string;
begin
  LToken := Decode(ANode.ValueStart, ANode.ValueEnd);
  if (Length(LToken) > 0) and (LToken[1] = '"') then
    AddRun(ARuns, ToPreview('"' + UnescapeJson(Copy(LToken, 2, Length(LToken)))), lrString)
  else
  begin
    LText := ToPreview(LToken);
    AddRun(ARuns, LText, BareTokenRole(LText));
  end;
end;

function TNodeLabels.JsonRuns(const ANode: TDocNode): TLabelRuns;
var
  LHasName: Boolean;
begin
  Result := nil;
  AddJsonName(Result, ANode);
  LHasName := Length(Result) > 0;
  case ANode.Kind of
    nkObject, nkArray:
      begin
        if LHasName then
          AddRun(Result, ' ', lrText);
        if ANode.Kind = nkObject then
          AddRun(Result, '{', lrOperator)
        else
          AddRun(Result, '[', lrOperator);
        AddRun(Result, IntToStr(ANode.ChildCount), lrNumber);
        if ANode.Kind = nkObject then
          AddRun(Result, '}', lrOperator)
        else
          AddRun(Result, ']', lrOperator);
      end;
  else
    if LHasName then
    begin
      AddRun(Result, ':', lrOperator);
      AddRun(Result, ' ', lrText);
    end;
    AddJsonScalar(Result, ANode);
  end;
end;

function TNodeLabels.XmlRuns(const ANode: TDocNode): TLabelRuns;
var
  LName: string;
  LValue: string;
begin
  Result := nil;
  LName := Decode(ANode.NameStart, ANode.NameEnd);
  if ANode.Kind = nkAttribute then
    AddRun(Result, '@' + LName, lrAttribute)
  else
    AddRun(Result, LName, lrName);
  LValue := ToPreview(Decode(ANode.ValueStart, ANode.ValueEnd));
  if LValue <> '' then
  begin
    AddRun(Result, ': ', lrText);
    if ANode.Kind = nkAttribute then
      AddRun(Result, LValue, lrString)
    else
      AddRun(Result, LValue, lrText);
  end;
end;

function TNodeLabels.Runs(const ATree: TDocTree; AIndex: Integer): TLabelRuns;
var
  LNode: TDocNode;
begin
  LNode := ATree[AIndex];
  if LNode.Kind in [nkElement, nkAttribute] then
    Result := XmlRuns(LNode)
  else
    Result := JsonRuns(LNode);
end;

function TNodeLabels.Build(const ATree: TDocTree; AIndex: Integer): string;
var
  LRun: TLabelRun;
begin
  Result := '';
  for LRun in Runs(ATree, AIndex) do
    Result := Result + LRun.Text;
end;

end.
