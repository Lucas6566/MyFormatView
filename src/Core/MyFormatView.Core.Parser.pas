unit MyFormatView.Core.Parser;

{ Contrato comum dos processadores de documento: resultados, erros, opções de formatação
  e utilitários compartilhados pelos parsers de JSON e XML. }

interface

uses
  System.SysUtils,
  MyFormatView.Core.Nodes;

const
  C_MAX_DEPTH = 1000;

type
  TEolStyle = (esCrLf, esCr, esLf);

  EDocumentSyntax = class(Exception)
  strict private
    FPosition: NativeInt;
  public
    constructor Create(APosition: NativeInt; const AText: string);
    property Position: NativeInt read FPosition;
  end;

  TParseError = record
    Line: Integer;
    Column: Integer;
    Text: string;
    class function At(const ASource: TBytes; APosition: NativeInt; const AText: string): TParseError; static;
  end;

  TParseResult = record
    Success: Boolean;
    Tree: TDocTree;
    Error: TParseError;
  end;

  TFormatOptions = record
    UseTabs: Boolean;
    IndentWidth: Integer;
    EolStyle: TEolStyle;
    class function Standard: TFormatOptions; static;
    function EolBytes: TBytes;
    function IndentUnit: TBytes;
  end;

  TFormatResult = record
    Success: Boolean;
    Output: TBytes;
    Error: TParseError;
  end;

  IDocumentProcessor = interface
    ['{6F1D2B53-8C0E-4C0A-9B7A-3E5D1A7C4F10}']
    function Parse(const ASource: TBytes): TParseResult;
    function Format(const ASource: TBytes; const AOptions: TFormatOptions): TFormatResult;
  end;

  { Acumulador de bytes com crescimento amortizado. }
  TByteWriter = class
  strict private
    FBuffer: TBytes;
    FSize: NativeInt;
    procedure Reserve(AExtra: NativeInt);
  public
    procedure Append(AByte: Byte); overload;
    procedure Append(const ABytes: TBytes); overload;
    procedure Append(const ASource: TBytes; AStart, AEnd: NativeInt); overload;
    procedure AppendRepeated(const ABytes: TBytes; ACount: Integer);
    function ToBytes: TBytes;
    property Size: NativeInt read FSize;
  end;

{ True quando o texto começa com a marca de ordem de bytes UTF-8. }
function HasUtf8Bom(const ASource: TBytes): Boolean;

{ True quando o último byte do texto é uma quebra de linha. }
function EndsWithLineBreak(const ASource: TBytes): Boolean;

function IsWhitespaceByte(AByte: Byte): Boolean; inline;

implementation

function HasUtf8Bom(const ASource: TBytes): Boolean;
begin
  Result := (Length(ASource) >= 3) and (ASource[0] = $EF) and (ASource[1] = $BB) and (ASource[2] = $BF);
end;

function EndsWithLineBreak(const ASource: TBytes): Boolean;
var
  LLast: Byte;
begin
  Result := False;
  if Length(ASource) > 0 then
  begin
    LLast := ASource[High(ASource)];
    Result := (LLast = 10) or (LLast = 13);
  end;
end;

function IsWhitespaceByte(AByte: Byte): Boolean;
begin
  Result := (AByte = 32) or (AByte = 9) or (AByte = 10) or (AByte = 13);
end;

{ EDocumentSyntax }

constructor EDocumentSyntax.Create(APosition: NativeInt; const AText: string);
begin
  inherited Create(AText);
  FPosition := APosition;
end;

{ TParseError }

class function TParseError.At(const ASource: TBytes; APosition: NativeInt; const AText: string): TParseError;
var
  LIndex: NativeInt;
  LLimit: NativeInt;
  LByte: Byte;
begin
  Result.Text := AText;
  Result.Line := 1;
  Result.Column := 1;
  LLimit := APosition;
  if LLimit > Length(ASource) then
    LLimit := Length(ASource);
  LIndex := 0;
  while LIndex < LLimit do
  begin
    LByte := ASource[LIndex];
    if (LByte = 10) or ((LByte = 13) and ((LIndex + 1 >= Length(ASource)) or (ASource[LIndex + 1] <> 10))) then
    begin
      Inc(Result.Line);
      Result.Column := 1;
    end
    else if (LByte <> 13) and ((LByte and $C0) <> $80) then
      Inc(Result.Column);
    Inc(LIndex);
  end;
end;

{ TFormatOptions }

class function TFormatOptions.Standard: TFormatOptions;
begin
  Result.UseTabs := False;
  Result.IndentWidth := 2;
  Result.EolStyle := esCrLf;
end;

function TFormatOptions.EolBytes: TBytes;
begin
  case EolStyle of
    esCrLf: Result := TBytes.Create(13, 10);
    esCr: Result := TBytes.Create(13);
  else
    Result := TBytes.Create(10);
  end;
end;

function TFormatOptions.IndentUnit: TBytes;
var
  LWidth: Integer;
  LIndex: Integer;
begin
  if UseTabs then
    Exit(TBytes.Create(9));
  LWidth := IndentWidth;
  if LWidth < 1 then
    LWidth := 1;
  if LWidth > 16 then
    LWidth := 16;
  SetLength(Result, LWidth);
  for LIndex := 0 to LWidth - 1 do
    Result[LIndex] := 32;
end;

{ TByteWriter }

procedure TByteWriter.Reserve(AExtra: NativeInt);
var
  LNeeded: NativeInt;
  LCapacity: NativeInt;
begin
  LNeeded := FSize + AExtra;
  LCapacity := Length(FBuffer);
  if LNeeded > LCapacity then
  begin
    LCapacity := LCapacity * 2;
    if LCapacity < LNeeded then
      LCapacity := LNeeded;
    if LCapacity < 256 then
      LCapacity := 256;
    SetLength(FBuffer, LCapacity);
  end;
end;

procedure TByteWriter.Append(AByte: Byte);
begin
  Reserve(1);
  FBuffer[FSize] := AByte;
  Inc(FSize);
end;

procedure TByteWriter.Append(const ABytes: TBytes);
begin
  if Length(ABytes) > 0 then
  begin
    Reserve(Length(ABytes));
    Move(ABytes[0], FBuffer[FSize], Length(ABytes));
    Inc(FSize, Length(ABytes));
  end;
end;

procedure TByteWriter.Append(const ASource: TBytes; AStart, AEnd: NativeInt);
begin
  if AEnd > AStart then
  begin
    Reserve(AEnd - AStart);
    Move(ASource[AStart], FBuffer[FSize], AEnd - AStart);
    Inc(FSize, AEnd - AStart);
  end;
end;

procedure TByteWriter.AppendRepeated(const ABytes: TBytes; ACount: Integer);
var
  LIndex: Integer;
begin
  for LIndex := 1 to ACount do
    Append(ABytes);
end;

function TByteWriter.ToBytes: TBytes;
begin
  SetLength(Result, FSize);
  if FSize > 0 then
    Move(FBuffer[0], Result[0], FSize);
end;

end.
