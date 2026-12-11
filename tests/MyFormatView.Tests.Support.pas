unit MyFormatView.Tests.Support;

{ Funções auxiliares compartilhadas pelas suítes de teste. }

interface

uses
  System.SysUtils,
  MyFormatView.Core.Parser;

{ Converte texto em bytes UTF-8. }
function ToBytes(const AText: string): TBytes;

{ Converte bytes UTF-8 em texto. }
function ToText(const ABytes: TBytes): string;

{ Junta as linhas com LF, sem LF final. }
function JoinLf(const ALines: array of string): string;

{ Opções com LF e dois espaços, usadas nas comparações de texto. }
function LfOptions: TFormatOptions;

{ Remove espaço em branco fora de strings JSON, para comparar o conteúdo antes e depois da formatação. }
function StripJsonWhitespace(const AText: string): string;

implementation

function ToBytes(const AText: string): TBytes;
begin
  Result := TEncoding.UTF8.GetBytes(AText);
end;

function ToText(const ABytes: TBytes): string;
begin
  Result := TEncoding.UTF8.GetString(ABytes);
end;

function JoinLf(const ALines: array of string): string;
var
  LIndex: Integer;
begin
  Result := '';
  for LIndex := Low(ALines) to High(ALines) do
  begin
    if LIndex > Low(ALines) then
      Result := Result + #10;
    Result := Result + ALines[LIndex];
  end;
end;

function LfOptions: TFormatOptions;
begin
  Result := TFormatOptions.Standard;
  Result.EolStyle := esLf;
end;

function StripJsonWhitespace(const AText: string): string;
var
  LIndex: Integer;
  LInString: Boolean;
  LChar: Char;
begin
  Result := '';
  LInString := False;
  LIndex := 1;
  while LIndex <= Length(AText) do
  begin
    LChar := AText[LIndex];
    if LInString then
    begin
      Result := Result + LChar;
      if LChar = '\' then
      begin
        Inc(LIndex);
        Result := Result + AText[LIndex];
      end
      else if LChar = '"' then
        LInString := False;
    end
    else if LChar = '"' then
    begin
      LInString := True;
      Result := Result + LChar;
    end
    else if not CharInSet(LChar, [#32, #9, #10, #13]) then
      Result := Result + LChar;
    Inc(LIndex);
  end;
end;

end.
