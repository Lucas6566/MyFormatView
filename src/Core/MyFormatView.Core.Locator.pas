unit MyFormatView.Core.Locator;

{ Converte uma posição do texto no nó mais interno que a contém. }

interface

uses
  MyFormatView.Core.Nodes;

type
  TNodeLocator = class
  public
    { Retorna o índice do nó mais interno cujo intervalo contém APosition, ou -1 quando nenhum contém. }
    class function FindDeepest(const ATree: TDocTree; APosition: NativeInt): Integer; static;
  end;

implementation

class function TNodeLocator.FindDeepest(const ATree: TDocTree; APosition: NativeInt): Integer;
var
  LLow: Integer;
  LHigh: Integer;
  LMid: Integer;
begin
  Result := -1;
  LLow := 0;
  LHigh := ATree.Count - 1;
  while LLow <= LHigh do
  begin
    LMid := (LLow + LHigh) div 2;
    if ATree.Ref(LMid).RangeStart <= APosition then
    begin
      Result := LMid;
      LLow := LMid + 1;
    end
    else
      LHigh := LMid - 1;
  end;
  while (Result >= 0) and (APosition >= ATree.Ref(Result).RangeEnd) do
    Result := ATree.Ref(Result).Parent;
end;

end.
