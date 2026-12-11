unit MyFormatView.Core.Snapshot;

{ A árvore de um documento junto com o texto exato de que ela foi extraída. Imutável: quem o recebe pode guardá-lo
  sem se preocupar com o que acontece depois com o documento. }

interface

uses
  System.SysUtils,
  MyFormatView.Core.Labels,
  MyFormatView.Core.Nodes;

type
  IDocumentSnapshot = interface
    ['{4C7A1E92-5B38-4F6D-A2C0-8D1E7B3F5A64}']
    function Tree: TDocTree;
    function Reference: TBytes;
    function DocumentFormat: TDocumentFormat;
    { Texto exibido para o nó na árvore. }
    function LabelOf(ANode: Integer): string;
  end;

  TDocumentSnapshot = class(TInterfacedObject, IDocumentSnapshot)
  strict private
    FTree: TDocTree;
    FReference: TBytes;
    FFormat: TDocumentFormat;
    FLabels: TNodeLabels;
  public
    { AUtf8 diz como decodificar os bytes de AReference para os rótulos. }
    constructor Create(const ATree: TDocTree; const AReference: TBytes; AFormat: TDocumentFormat; AUtf8: Boolean);
    destructor Destroy; override;
    function Tree: TDocTree;
    function Reference: TBytes;
    function DocumentFormat: TDocumentFormat;
    function LabelOf(ANode: Integer): string;
  end;

implementation

constructor TDocumentSnapshot.Create(const ATree: TDocTree; const AReference: TBytes; AFormat: TDocumentFormat;
  AUtf8: Boolean);
begin
  inherited Create;
  FTree := ATree;
  FReference := AReference;
  FFormat := AFormat;
  FLabels := TNodeLabels.Create(AReference, AUtf8);
end;

destructor TDocumentSnapshot.Destroy;
begin
  FLabels.Free;
  inherited;
end;

function TDocumentSnapshot.Tree: TDocTree;
begin
  Result := FTree;
end;

function TDocumentSnapshot.Reference: TBytes;
begin
  Result := FReference;
end;

function TDocumentSnapshot.DocumentFormat: TDocumentFormat;
begin
  Result := FFormat;
end;

function TDocumentSnapshot.LabelOf(ANode: Integer): string;
begin
  Result := FLabels.Build(FTree, ANode);
end;

end.
