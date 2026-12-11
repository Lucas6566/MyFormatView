unit MyFormatView.Core.Detector;

{ Reconhece o formato do documento pelo primeiro byte que não seja espaço em branco.
  A extensão do arquivo e a linguagem do editor não são consideradas. }

interface

uses
  System.SysUtils,
  MyFormatView.Core.Nodes;

type
  TDocumentDetector = class
  public
    class function Detect(const ASource: TBytes): TDocumentFormat; static;
  end;

implementation

uses
  MyFormatView.Core.Parser;

class function TDocumentDetector.Detect(const ASource: TBytes): TDocumentFormat;
var
  LIndex: NativeInt;
begin
  Result := dfUnknown;
  LIndex := 0;
  if HasUtf8Bom(ASource) then
    LIndex := 3;
  while (LIndex < Length(ASource)) and IsWhitespaceByte(ASource[LIndex]) do
    Inc(LIndex);
  if LIndex < Length(ASource) then
  begin
    if (ASource[LIndex] = Ord('{')) or (ASource[LIndex] = Ord('[')) then
      Result := dfJson
    else if ASource[LIndex] = Ord('<') then
      Result := dfXml;
  end;
end;

end.
