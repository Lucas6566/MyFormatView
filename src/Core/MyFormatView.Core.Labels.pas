unit MyFormatView.Core.Labels;

{ Monta o texto exibido para cada nó da árvore a partir dos bytes do documento. }

interface

uses
  System.SysUtils,
  MyFormatView.Core.Nodes;

const
  C_MAX_LABEL_CHARS = 80;

type
  TNodeLabels = class
  strict private
    FSource: TBytes;
    FUtf8: Boolean;
    function Decode(AStart, AEnd: NativeInt): string;
    function JsonName(const ANode: TDocNode): string;
    function JsonScalar(const ANode: TDocNode): string;
    function JsonLabel(const ANode: TDocNode): string;
    function XmlLabel(const ANode: TDocNode): string;
  public
    constructor Create(const ASource: TBytes; AUtf8: Boolean);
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

function TNodeLabels.JsonName(const ANode: TDocNode): string;
begin
  if ANode.Parent < 0 then
    Result := ''
  else if ANode.ItemIndex >= 0 then
    Result := '[' + IntToStr(ANode.ItemIndex) + ']'
  else
    Result := ToPreview(UnescapeJson(Decode(ANode.NameStart, ANode.NameEnd)));
end;

function TNodeLabels.JsonScalar(const ANode: TDocNode): string;
var
  LToken: string;
begin
  LToken := Decode(ANode.ValueStart, ANode.ValueEnd);
  if (Length(LToken) > 0) and (LToken[1] = '"') then
    Result := ToPreview('"' + UnescapeJson(Copy(LToken, 2, Length(LToken))))
  else
    Result := ToPreview(LToken);
end;

function TNodeLabels.JsonLabel(const ANode: TDocNode): string;
var
  LName: string;
begin
  LName := JsonName(ANode);
  case ANode.Kind of
    nkObject: Result := Trim(LName + ' {' + IntToStr(ANode.ChildCount) + '}');
    nkArray: Result := Trim(LName + ' [' + IntToStr(ANode.ChildCount) + ']');
  else
    if LName = '' then
      Result := JsonScalar(ANode)
    else
      Result := LName + ': ' + JsonScalar(ANode);
  end;
end;

function TNodeLabels.XmlLabel(const ANode: TDocNode): string;
var
  LName: string;
  LValue: string;
begin
  LName := Decode(ANode.NameStart, ANode.NameEnd);
  if ANode.Kind = nkAttribute then
    LName := '@' + LName;
  LValue := ToPreview(Decode(ANode.ValueStart, ANode.ValueEnd));
  if LValue = '' then
    Result := LName
  else
    Result := LName + ': ' + LValue;
end;

function TNodeLabels.Build(const ATree: TDocTree; AIndex: Integer): string;
var
  LNode: TDocNode;
begin
  LNode := ATree[AIndex];
  if LNode.Kind in [nkElement, nkAttribute] then
    Result := XmlLabel(LNode)
  else
    Result := JsonLabel(LNode);
end;

end.
