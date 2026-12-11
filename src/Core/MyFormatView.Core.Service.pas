unit MyFormatView.Core.Service;

{ Orquestra a formatação de um documento: reconhece o formato, formata e lê de novo o texto
  formatado para obter a árvore com as posições finais. Não conhece o editor. }

interface

uses
  System.SysUtils,
  MyFormatView.Core.Nodes,
  MyFormatView.Core.Parser;

type
  TOutcomeStatus = (osFormatted, osUnrecognized, osInvalid);

  TDocumentOutcome = record
    Status: TOutcomeStatus;
    Format: TDocumentFormat;
    Output: TBytes;
    Tree: TDocTree;
    Error: TParseError;
  end;

  TDocumentService = class
  strict private
    FJson: IDocumentProcessor;
    FXml: IDocumentProcessor;
    function ProcessorFor(AFormat: TDocumentFormat): IDocumentProcessor;
    procedure ReadFormatted(const AProcessor: IDocumentProcessor; var AOutcome: TDocumentOutcome);
  public
    constructor Create(AJson, AXml: IDocumentProcessor);
    function Process(const ASource: TBytes; const AOptions: TFormatOptions): TDocumentOutcome;
  end;

implementation

uses
  MyFormatView.Core.Detector;

constructor TDocumentService.Create(AJson, AXml: IDocumentProcessor);
begin
  inherited Create;
  FJson := AJson;
  FXml := AXml;
end;

function TDocumentService.ProcessorFor(AFormat: TDocumentFormat): IDocumentProcessor;
begin
  case AFormat of
    dfJson: Result := FJson;
    dfXml: Result := FXml;
  else
    Result := nil;
  end;
end;

procedure TDocumentService.ReadFormatted(const AProcessor: IDocumentProcessor; var AOutcome: TDocumentOutcome);
var
  LParsed: TParseResult;
begin
  LParsed := AProcessor.Parse(AOutcome.Output);
  if LParsed.Success then
  begin
    AOutcome.Status := osFormatted;
    AOutcome.Tree := LParsed.Tree;
  end
  else
  begin
    AOutcome.Status := osInvalid;
    AOutcome.Error := TParseError.At(AOutcome.Output, 0, 'Falha ao reler o documento formatado: ' + LParsed.Error.Text);
  end;
end;

function TDocumentService.Process(const ASource: TBytes; const AOptions: TFormatOptions): TDocumentOutcome;
var
  LProcessor: IDocumentProcessor;
  LFormatted: TFormatResult;
begin
  Result := Default(TDocumentOutcome);
  Result.Format := TDocumentDetector.Detect(ASource);
  LProcessor := ProcessorFor(Result.Format);
  if LProcessor = nil then
    Result.Status := osUnrecognized
  else
  begin
    LFormatted := LProcessor.Format(ASource, AOptions);
    if LFormatted.Success then
    begin
      Result.Output := LFormatted.Output;
      ReadFormatted(LProcessor, Result);
    end
    else
    begin
      Result.Status := osInvalid;
      Result.Error := LFormatted.Error;
    end;
  end;
end;

end.
