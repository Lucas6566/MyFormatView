unit MyFormatView.Core.Nodes;

{ Modelo de nós da estrutura de um documento JSON ou XML.
  Todas as posições são deslocamentos em bytes no texto do documento, os mesmos do Scintilla. }

interface

uses
  System.SysUtils;

type
  TDocumentFormat = (dfUnknown, dfJson, dfXml);

  TNodeKind = (nkObject, nkArray, nkScalar, nkElement, nkAttribute);

  PDocNode = ^TDocNode;

  TDocNode = record
    Kind: TNodeKind;
    Parent: Integer;
    FirstChild: Integer;
    LastChild: Integer;
    NextSibling: Integer;
    ChildCount: Integer;
    ItemIndex: Integer;
    RangeStart: NativeInt;
    RangeEnd: NativeInt;
    NameStart: NativeInt;
    NameEnd: NativeInt;
    ValueStart: NativeInt;
    ValueEnd: NativeInt;
    class function New(AKind: TNodeKind): TDocNode; static;
  end;

  { Lista plana de nós na ordem do documento (pai antes dos filhos). O primeiro nó é a raiz. }
  TDocTree = record
  strict private
    FItems: TArray<TDocNode>;
    FCount: Integer;
    function GetItem(AIndex: Integer): TDocNode;
  public
    function Add(AParent: Integer; const ANode: TDocNode): Integer;
    function Ref(AIndex: Integer): PDocNode;
    function IsEmpty: Boolean;
    property Count: Integer read FCount;
    property Items[AIndex: Integer]: TDocNode read GetItem; default;
  end;

implementation

class function TDocNode.New(AKind: TNodeKind): TDocNode;
begin
  Result := Default(TDocNode);
  Result.Kind := AKind;
  Result.Parent := -1;
  Result.FirstChild := -1;
  Result.LastChild := -1;
  Result.NextSibling := -1;
  Result.ItemIndex := -1;
end;

function TDocTree.GetItem(AIndex: Integer): TDocNode;
begin
  Result := FItems[AIndex];
end;

function TDocTree.IsEmpty: Boolean;
begin
  Result := FCount = 0;
end;

function TDocTree.Ref(AIndex: Integer): PDocNode;
begin
  Result := @FItems[AIndex];
end;

function TDocTree.Add(AParent: Integer; const ANode: TDocNode): Integer;
begin
  if FCount = Length(FItems) then
    SetLength(FItems, FCount * 2 + 16);
  Result := FCount;
  FItems[Result] := ANode;
  FItems[Result].Parent := AParent;
  FItems[Result].FirstChild := -1;
  FItems[Result].LastChild := -1;
  FItems[Result].NextSibling := -1;
  FItems[Result].ChildCount := 0;
  Inc(FCount);
  if AParent >= 0 then
  begin
    if FItems[AParent].FirstChild < 0 then
      FItems[AParent].FirstChild := Result
    else
      FItems[FItems[AParent].LastChild].NextSibling := Result;
    FItems[AParent].LastChild := Result;
    Inc(FItems[AParent].ChildCount);
  end;
end;

end.
