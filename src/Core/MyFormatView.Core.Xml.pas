unit MyFormatView.Core.Xml;

{ Parser e escritor de XML que operam sobre os bytes do documento.
  O scanner verifica se o documento é bem formado, monta a árvore pública (elementos e atributos)
  e uma estrutura interna completa (texto, comentários, CDATA...) usada pelo escritor.
  O escritor só reorganiza espaço em branco sem significado: comentários, CDATA, DOCTYPE,
  instruções de processamento e o conteúdo de elementos com texto ou com xml:space="preserve"
  são copiados como estão. O scanner não usa recursão. }

interface

uses
  System.SysUtils,
  MyFormatView.Core.Nodes,
  MyFormatView.Core.Parser;

type
  TXmlProcessor = class(TInterfacedObject, IDocumentProcessor)
  public
    function Parse(const ASource: TBytes): TParseResult;
    function Format(const ASource: TBytes; const AOptions: TFormatOptions): TFormatResult;
  end;

implementation

type
  TXmlItemKind = (xkElement, xkText, xkComment, xkCData, xkPI, xkDoctype);

  TXmlItem = record
    Kind: TXmlItemKind;
    Parent: Integer;
    FirstChild: Integer;
    LastChild: Integer;
    NextSibling: Integer;
    StartPos: NativeInt;
    EndPos: NativeInt;
    NameStart: NativeInt;
    NameEnd: NativeInt;
    ContentStart: NativeInt;
    ContentEnd: NativeInt;
    AttrFirst: Integer;
    AttrCount: Integer;
    NodeIndex: Integer;
    SelfClosing: Boolean;
    Blank: Boolean;
    HasText: Boolean;
    HasElement: Boolean;
    Preserve: Boolean;
  end;

  TXmlAttr = record
    NameStart: NativeInt;
    NameEnd: NativeInt;
    ValueStart: NativeInt;
    ValueEnd: NativeInt;
  end;

  TXmlScanner = class
  strict private
    FSource: TBytes;
    FLength: NativeInt;
    FPos: NativeInt;
    FItems: TArray<TXmlItem>;
    FItemCount: Integer;
    FAttrs: TArray<TXmlAttr>;
    FAttrCount: Integer;
    FTree: TDocTree;
    FStack: TArray<Integer>;
    FDepth: Integer;
    procedure Fail(APosition: NativeInt; const AText: string);
    function Peek: Integer;
    function MatchesAt(APosition: NativeInt; const AText: string): Boolean;
    function Matches(const AText: string): Boolean;
    function FindSequence(const ASequence: string; AFrom: NativeInt): NativeInt;
    function SkipSpaces: Boolean;
    function ReadName: NativeInt;
    function NameText(AStart, AEnd: NativeInt): string;
    function SameBytes(AStartA, AEndA, AStartB, AEndB: NativeInt): Boolean;
    function AddItem(AKind: TXmlItemKind; AParent: Integer; AStart: NativeInt): Integer;
    procedure ScanComment(AParent: Integer);
    procedure ScanCData(AParent: Integer);
    procedure ScanPI(AParent: Integer);
    procedure ScanDoctype;
    procedure ScanText(AParent: Integer);
    procedure CheckDuplicate(AItem: Integer; const AAttr: TXmlAttr);
    procedure ApplySpaceAttribute(AItem: Integer; const AAttr: TXmlAttr);
    procedure ScanAttribute(AItem: Integer);
    procedure ScanAttributes(AItem: Integer);
    procedure FinalizeElement(AItem: Integer);
    procedure ScanStartTag(AParent: Integer);
    procedure ScanEndTag;
    procedure ScanContentStep;
    procedure ScanProlog;
    procedure ScanEpilog;
    procedure ScanDocument;
    function GetItem(AIndex: Integer): TXmlItem;
    function GetAttr(AIndex: Integer): TXmlAttr;
  public
    constructor Create(const ASource: TBytes);
    function Run: TParseResult;
    property ItemCount: Integer read FItemCount;
    property Items[AIndex: Integer]: TXmlItem read GetItem;
    property Attrs[AIndex: Integer]: TXmlAttr read GetAttr;
  end;

  TXmlWriter = class
  strict private
    FScanner: TXmlScanner;
    FSource: TBytes;
    FOutput: TByteWriter;
    FEol: TBytes;
    FIndent: TBytes;
    procedure NewLine(ADepth: Integer);
    procedure WriteStartTag(AIndex: Integer);
    procedure WriteEndTag(AIndex: Integer);
    function HasStructuralChild(AIndex: Integer): Boolean;
    function KeepsContentAsIs(AIndex: Integer): Boolean;
    procedure WriteChildren(AIndex, ADepth: Integer);
    procedure WriteElement(AIndex, ADepth: Integer);
    procedure WriteItem(AIndex, ADepth: Integer);
    procedure WriteTopLevel;
  public
    constructor Create(const ASource: TBytes; AScanner: TXmlScanner; const AOptions: TFormatOptions);
    destructor Destroy; override;
    function Run: TBytes;
  end;

function IsNameStartByte(AByte: Byte): Boolean;
begin
  Result := (AnsiChar(AByte) in ['A'..'Z', 'a'..'z', '_', ':']) or (AByte >= $80);
end;

function IsNameByte(AByte: Byte): Boolean;
begin
  Result := IsNameStartByte(AByte) or (AnsiChar(AByte) in ['0'..'9', '-', '.']);
end;

{ TXmlScanner }

constructor TXmlScanner.Create(const ASource: TBytes);
begin
  inherited Create;
  FSource := ASource;
  FLength := Length(ASource);
  SetLength(FStack, C_MAX_DEPTH + 1);
end;

function TXmlScanner.GetItem(AIndex: Integer): TXmlItem;
begin
  Result := FItems[AIndex];
end;

function TXmlScanner.GetAttr(AIndex: Integer): TXmlAttr;
begin
  Result := FAttrs[AIndex];
end;

procedure TXmlScanner.Fail(APosition: NativeInt; const AText: string);
begin
  raise EDocumentSyntax.Create(APosition, AText);
end;

function TXmlScanner.Peek: Integer;
begin
  if FPos < FLength then
    Result := FSource[FPos]
  else
    Result := -1;
end;

function TXmlScanner.MatchesAt(APosition: NativeInt; const AText: string): Boolean;
var
  LIndex: Integer;
begin
  Result := APosition + Length(AText) <= FLength;
  LIndex := 1;
  while Result and (LIndex <= Length(AText)) do
  begin
    Result := FSource[APosition + LIndex - 1] = Ord(AText[LIndex]);
    Inc(LIndex);
  end;
end;

function TXmlScanner.Matches(const AText: string): Boolean;
begin
  Result := MatchesAt(FPos, AText);
end;

function TXmlScanner.FindSequence(const ASequence: string; AFrom: NativeInt): NativeInt;
var
  LFound: Boolean;
begin
  LFound := False;
  Result := AFrom;
  while (not LFound) and (Result + Length(ASequence) <= FLength) do
  begin
    if MatchesAt(Result, ASequence) then
      LFound := True
    else
      Inc(Result);
  end;
  if not LFound then
    Result := -1;
end;

function TXmlScanner.SkipSpaces: Boolean;
var
  LStart: NativeInt;
begin
  LStart := FPos;
  while (FPos < FLength) and IsWhitespaceByte(FSource[FPos]) do
    Inc(FPos);
  Result := FPos > LStart;
end;

function TXmlScanner.ReadName: NativeInt;
begin
  if (FPos >= FLength) or not IsNameStartByte(FSource[FPos]) then
    Fail(FPos, 'Nome esperado');
  Result := FPos + 1;
  while (Result < FLength) and IsNameByte(FSource[Result]) do
    Inc(Result);
end;

function TXmlScanner.NameText(AStart, AEnd: NativeInt): string;
begin
  Result := TEncoding.UTF8.GetString(FSource, AStart, AEnd - AStart);
end;

function TXmlScanner.SameBytes(AStartA, AEndA, AStartB, AEndB: NativeInt): Boolean;
begin
  Result := (AEndA - AStartA = AEndB - AStartB) and
    ((AEndA = AStartA) or CompareMem(@FSource[AStartA], @FSource[AStartB], AEndA - AStartA));
end;

function TXmlScanner.AddItem(AKind: TXmlItemKind; AParent: Integer; AStart: NativeInt): Integer;
begin
  if FItemCount = Length(FItems) then
    SetLength(FItems, FItemCount * 2 + 16);
  Result := FItemCount;
  Inc(FItemCount);
  FItems[Result] := Default(TXmlItem);
  FItems[Result].Kind := AKind;
  FItems[Result].Parent := AParent;
  FItems[Result].FirstChild := -1;
  FItems[Result].LastChild := -1;
  FItems[Result].NextSibling := -1;
  FItems[Result].NodeIndex := -1;
  FItems[Result].StartPos := AStart;
  FItems[Result].EndPos := AStart;
  if AParent >= 0 then
  begin
    if FItems[AParent].FirstChild < 0 then
      FItems[AParent].FirstChild := Result
    else
      FItems[FItems[AParent].LastChild].NextSibling := Result;
    FItems[AParent].LastChild := Result;
  end;
end;

procedure TXmlScanner.ScanComment(AParent: Integer);
var
  LStart: NativeInt;
  LEnd: NativeInt;
  LItem: Integer;
begin
  LStart := FPos;
  LEnd := FindSequence('-->', FPos + 4);
  if LEnd < 0 then
    Fail(LStart, 'Comentário não terminado');
  FPos := LEnd + 3;
  LItem := AddItem(xkComment, AParent, LStart);
  FItems[LItem].EndPos := FPos;
end;

procedure TXmlScanner.ScanCData(AParent: Integer);
var
  LStart: NativeInt;
  LEnd: NativeInt;
  LItem: Integer;
begin
  LStart := FPos;
  LEnd := FindSequence(']]>', FPos + 9);
  if LEnd < 0 then
    Fail(LStart, 'Seção CDATA não terminada');
  FPos := LEnd + 3;
  LItem := AddItem(xkCData, AParent, LStart);
  FItems[LItem].EndPos := FPos;
  FItems[AParent].HasText := True;
end;

procedure TXmlScanner.ScanPI(AParent: Integer);
var
  LStart: NativeInt;
  LEnd: NativeInt;
  LItem: Integer;
begin
  LStart := FPos;
  LEnd := FindSequence('?>', FPos + 2);
  if LEnd < 0 then
    Fail(LStart, 'Instrução de processamento não terminada');
  FPos := LEnd + 2;
  LItem := AddItem(xkPI, AParent, LStart);
  FItems[LItem].EndPos := FPos;
end;

procedure TXmlScanner.ScanDoctype;
var
  LStart: NativeInt;
  LBrackets: Integer;
  LQuote: Byte;
  LDone: Boolean;
  LItem: Integer;
begin
  LStart := FPos;
  Inc(FPos, 9);
  LBrackets := 0;
  LQuote := 0;
  LDone := False;
  while (not LDone) and (FPos < FLength) do
  begin
    if LQuote <> 0 then
    begin
      if FSource[FPos] = LQuote then
        LQuote := 0;
    end
    else if (FSource[FPos] = Ord('"')) or (FSource[FPos] = Ord('''')) then
      LQuote := FSource[FPos]
    else if FSource[FPos] = Ord('[') then
      Inc(LBrackets)
    else if FSource[FPos] = Ord(']') then
      Dec(LBrackets)
    else if (FSource[FPos] = Ord('>')) and (LBrackets <= 0) then
      LDone := True;
    Inc(FPos);
  end;
  if not LDone then
    Fail(LStart, 'DOCTYPE não terminado');
  LItem := AddItem(xkDoctype, -1, LStart);
  FItems[LItem].EndPos := FPos;
end;

procedure TXmlScanner.ScanText(AParent: Integer);
var
  LStart: NativeInt;
  LBlank: Boolean;
  LItem: Integer;
begin
  LStart := FPos;
  LBlank := True;
  while (FPos < FLength) and (FSource[FPos] <> Ord('<')) do
  begin
    if not IsWhitespaceByte(FSource[FPos]) then
      LBlank := False;
    Inc(FPos);
  end;
  LItem := AddItem(xkText, AParent, LStart);
  FItems[LItem].EndPos := FPos;
  FItems[LItem].Blank := LBlank;
  if not LBlank then
    FItems[AParent].HasText := True;
end;

procedure TXmlScanner.CheckDuplicate(AItem: Integer; const AAttr: TXmlAttr);
var
  LIndex: Integer;
begin
  for LIndex := FItems[AItem].AttrFirst to FItems[AItem].AttrFirst + FItems[AItem].AttrCount - 1 do
  begin
    if SameBytes(FAttrs[LIndex].NameStart, FAttrs[LIndex].NameEnd, AAttr.NameStart, AAttr.NameEnd) then
      Fail(AAttr.NameStart, Format('Atributo "%s" repetido no mesmo elemento', [NameText(AAttr.NameStart, AAttr.NameEnd)]));
  end;
end;

procedure TXmlScanner.ApplySpaceAttribute(AItem: Integer; const AAttr: TXmlAttr);
var
  LValueLength: NativeInt;
begin
  if (AAttr.NameEnd - AAttr.NameStart = 9) and MatchesAt(AAttr.NameStart, 'xml:space') then
  begin
    LValueLength := AAttr.ValueEnd - AAttr.ValueStart;
    if (LValueLength = 8) and MatchesAt(AAttr.ValueStart, 'preserve') then
      FItems[AItem].Preserve := True
    else if (LValueLength = 7) and MatchesAt(AAttr.ValueStart, 'default') then
      FItems[AItem].Preserve := False;
  end;
end;

procedure TXmlScanner.ScanAttribute(AItem: Integer);
var
  LAttr: TXmlAttr;
  LNode: TDocNode;
  LQuote: Byte;
begin
  LAttr.NameStart := FPos;
  LAttr.NameEnd := ReadName;
  FPos := LAttr.NameEnd;
  SkipSpaces;
  if Peek <> Ord('=') then
    Fail(FPos, 'Esperado "=" depois do nome do atributo');
  Inc(FPos);
  SkipSpaces;
  if (Peek <> Ord('"')) and (Peek <> Ord('''')) then
    Fail(FPos, 'Esperadas aspas no valor do atributo');
  LQuote := FSource[FPos];
  Inc(FPos);
  LAttr.ValueStart := FPos;
  while (FPos < FLength) and (FSource[FPos] <> LQuote) do
  begin
    if FSource[FPos] = Ord('<') then
      Fail(FPos, 'O caractere "<" não é permitido no valor de atributo');
    Inc(FPos);
  end;
  if FPos >= FLength then
    Fail(LAttr.NameStart, 'Valor de atributo não terminado');
  LAttr.ValueEnd := FPos;
  Inc(FPos);
  CheckDuplicate(AItem, LAttr);
  if FItems[AItem].AttrCount = 0 then
    FItems[AItem].AttrFirst := FAttrCount;
  Inc(FItems[AItem].AttrCount);
  if FAttrCount = Length(FAttrs) then
    SetLength(FAttrs, FAttrCount * 2 + 16);
  FAttrs[FAttrCount] := LAttr;
  Inc(FAttrCount);
  ApplySpaceAttribute(AItem, LAttr);
  LNode := TDocNode.New(nkAttribute);
  LNode.RangeStart := LAttr.NameStart;
  LNode.RangeEnd := FPos;
  LNode.NameStart := LAttr.NameStart;
  LNode.NameEnd := LAttr.NameEnd;
  LNode.ValueStart := LAttr.ValueStart;
  LNode.ValueEnd := LAttr.ValueEnd;
  FTree.Add(FItems[AItem].NodeIndex, LNode);
end;

procedure TXmlScanner.ScanAttributes(AItem: Integer);
var
  LDone: Boolean;
  LSpaced: Boolean;
begin
  LDone := False;
  while not LDone do
  begin
    LSpaced := SkipSpaces;
    if Peek = Ord('>') then
    begin
      Inc(FPos);
      LDone := True;
    end
    else if Peek = Ord('/') then
    begin
      if not MatchesAt(FPos, '/>') then
        Fail(FPos, 'Esperado ">" depois de "/"');
      FItems[AItem].SelfClosing := True;
      Inc(FPos, 2);
      LDone := True;
    end
    else if (Peek >= 0) and IsNameStartByte(Byte(Peek)) then
    begin
      if not LSpaced then
        Fail(FPos, 'Esperado espaço antes do atributo');
      ScanAttribute(AItem);
    end
    else
      Fail(FPos, 'Esperado ">", "/>" ou um atributo');
  end;
end;

procedure TXmlScanner.FinalizeElement(AItem: Integer);
var
  LNode: PDocNode;
  LChild: Integer;
  LFirst: Integer;
  LLast: Integer;
  LStart: NativeInt;
  LEnd: NativeInt;
begin
  LNode := FTree.Ref(FItems[AItem].NodeIndex);
  LNode.RangeEnd := FItems[AItem].EndPos;
  LNode.ValueStart := FItems[AItem].ContentStart;
  LNode.ValueEnd := FItems[AItem].ContentStart;
  LFirst := -1;
  LLast := -1;
  LChild := FItems[AItem].FirstChild;
  while (LChild >= 0) and not FItems[AItem].HasElement do
  begin
    if (FItems[LChild].Kind in [xkText, xkCData]) and not FItems[LChild].Blank then
    begin
      if LFirst < 0 then
        LFirst := LChild;
      LLast := LChild;
    end;
    LChild := FItems[LChild].NextSibling;
  end;
  if LFirst >= 0 then
  begin
    LStart := FItems[LFirst].StartPos;
    LEnd := FItems[LLast].EndPos;
    while (LStart < LEnd) and IsWhitespaceByte(FSource[LStart]) do
      Inc(LStart);
    while (LEnd > LStart) and IsWhitespaceByte(FSource[LEnd - 1]) do
      Dec(LEnd);
    LNode.ValueStart := LStart;
    LNode.ValueEnd := LEnd;
  end;
end;

procedure TXmlScanner.ScanStartTag(AParent: Integer);
var
  LStart: NativeInt;
  LItem: Integer;
  LParentNode: Integer;
  LNode: TDocNode;
begin
  LStart := FPos;
  if FDepth >= C_MAX_DEPTH then
    Fail(LStart, Format('Aninhamento maior que %d níveis', [C_MAX_DEPTH]));
  Inc(FPos);
  LItem := AddItem(xkElement, AParent, LStart);
  FItems[LItem].NameStart := FPos;
  FItems[LItem].NameEnd := ReadName;
  FPos := FItems[LItem].NameEnd;
  LParentNode := -1;
  if AParent >= 0 then
  begin
    LParentNode := FItems[AParent].NodeIndex;
    FItems[AParent].HasElement := True;
    FItems[LItem].Preserve := FItems[AParent].Preserve;
  end;
  LNode := TDocNode.New(nkElement);
  LNode.RangeStart := LStart;
  LNode.NameStart := FItems[LItem].NameStart;
  LNode.NameEnd := FItems[LItem].NameEnd;
  FItems[LItem].NodeIndex := FTree.Add(LParentNode, LNode);
  ScanAttributes(LItem);
  FItems[LItem].ContentStart := FPos;
  FItems[LItem].ContentEnd := FPos;
  FItems[LItem].EndPos := FPos;
  if FItems[LItem].SelfClosing then
    FinalizeElement(LItem)
  else
  begin
    FStack[FDepth] := LItem;
    Inc(FDepth);
  end;
end;

procedure TXmlScanner.ScanEndTag;
var
  LStart: NativeInt;
  LNameStart: NativeInt;
  LNameEnd: NativeInt;
  LItem: Integer;
begin
  LStart := FPos;
  Inc(FPos, 2);
  LNameStart := FPos;
  LNameEnd := ReadName;
  LItem := FStack[FDepth - 1];
  if not SameBytes(FItems[LItem].NameStart, FItems[LItem].NameEnd, LNameStart, LNameEnd) then
    Fail(LNameStart, Format('Esperada a tag de fechamento </%s>',
      [NameText(FItems[LItem].NameStart, FItems[LItem].NameEnd)]));
  FPos := LNameEnd;
  SkipSpaces;
  if Peek <> Ord('>') then
    Fail(FPos, 'Esperado ">" no fim da tag de fechamento');
  Inc(FPos);
  FItems[LItem].ContentEnd := LStart;
  FItems[LItem].EndPos := FPos;
  FinalizeElement(LItem);
  Dec(FDepth);
end;

procedure TXmlScanner.ScanContentStep;
var
  LParent: Integer;
begin
  LParent := FStack[FDepth - 1];
  if FPos >= FLength then
    Fail(FItems[LParent].StartPos, Format('O elemento <%s> não foi fechado',
      [NameText(FItems[LParent].NameStart, FItems[LParent].NameEnd)]));
  if FSource[FPos] <> Ord('<') then
    ScanText(LParent)
  else if Matches('</') then
    ScanEndTag
  else if Matches('<!--') then
    ScanComment(LParent)
  else if Matches('<![CDATA[') then
    ScanCData(LParent)
  else if Matches('<?') then
    ScanPI(LParent)
  else
    ScanStartTag(LParent);
end;

procedure TXmlScanner.ScanProlog;
var
  LRootFound: Boolean;
  LDoctypeSeen: Boolean;
begin
  LRootFound := False;
  LDoctypeSeen := False;
  while not LRootFound do
  begin
    SkipSpaces;
    if FPos >= FLength then
      Fail(FPos, 'Elemento raiz ausente')
    else if Matches('<?') then
      ScanPI(-1)
    else if Matches('<!--') then
      ScanComment(-1)
    else if Matches('<!DOCTYPE') then
    begin
      if LDoctypeSeen then
        Fail(FPos, 'DOCTYPE repetido');
      ScanDoctype;
      LDoctypeSeen := True;
    end
    else if Peek = Ord('<') then
    begin
      ScanStartTag(-1);
      LRootFound := True;
    end
    else
      Fail(FPos, 'Conteúdo inesperado antes do elemento raiz');
  end;
end;

procedure TXmlScanner.ScanEpilog;
var
  LDone: Boolean;
begin
  LDone := False;
  while not LDone do
  begin
    SkipSpaces;
    if FPos >= FLength then
      LDone := True
    else if Matches('<?') then
      ScanPI(-1)
    else if Matches('<!--') then
      ScanComment(-1)
    else
      Fail(FPos, 'Conteúdo inesperado depois do elemento raiz');
  end;
end;

procedure TXmlScanner.ScanDocument;
begin
  if HasUtf8Bom(FSource) then
    FPos := 3;
  ScanProlog;
  while FDepth > 0 do
    ScanContentStep;
  ScanEpilog;
end;

function TXmlScanner.Run: TParseResult;
begin
  Result := Default(TParseResult);
  try
    ScanDocument;
    Result.Success := True;
    Result.Tree := FTree;
  except
    on LError: EDocumentSyntax do
      Result.Error := TParseError.At(FSource, LError.Position, LError.Message);
  end;
end;

{ TXmlWriter }

constructor TXmlWriter.Create(const ASource: TBytes; AScanner: TXmlScanner; const AOptions: TFormatOptions);
begin
  inherited Create;
  FSource := ASource;
  FScanner := AScanner;
  FOutput := TByteWriter.Create;
  FEol := AOptions.EolBytes;
  FIndent := AOptions.IndentUnit;
end;

destructor TXmlWriter.Destroy;
begin
  FOutput.Free;
  inherited;
end;

procedure TXmlWriter.NewLine(ADepth: Integer);
begin
  FOutput.Append(FEol);
  FOutput.AppendRepeated(FIndent, ADepth);
end;

procedure TXmlWriter.WriteStartTag(AIndex: Integer);
var
  LItem: TXmlItem;
  LAttr: TXmlAttr;
  LIndex: Integer;
begin
  LItem := FScanner.Items[AIndex];
  FOutput.Append(Ord('<'));
  FOutput.Append(FSource, LItem.NameStart, LItem.NameEnd);
  for LIndex := LItem.AttrFirst to LItem.AttrFirst + LItem.AttrCount - 1 do
  begin
    LAttr := FScanner.Attrs[LIndex];
    FOutput.Append(Ord(' '));
    FOutput.Append(FSource, LAttr.NameStart, LAttr.NameEnd);
    FOutput.Append(Ord('='));
    FOutput.Append(FSource[LAttr.ValueStart - 1]);
    FOutput.Append(FSource, LAttr.ValueStart, LAttr.ValueEnd);
    FOutput.Append(FSource[LAttr.ValueStart - 1]);
  end;
  if LItem.SelfClosing then
    FOutput.Append(Ord('/'));
  FOutput.Append(Ord('>'));
end;

procedure TXmlWriter.WriteEndTag(AIndex: Integer);
var
  LItem: TXmlItem;
begin
  LItem := FScanner.Items[AIndex];
  FOutput.Append(Ord('<'));
  FOutput.Append(Ord('/'));
  FOutput.Append(FSource, LItem.NameStart, LItem.NameEnd);
  FOutput.Append(Ord('>'));
end;

function TXmlWriter.HasStructuralChild(AIndex: Integer): Boolean;
var
  LChild: Integer;
begin
  Result := False;
  LChild := FScanner.Items[AIndex].FirstChild;
  while (LChild >= 0) and not Result do
  begin
    Result := not ((FScanner.Items[LChild].Kind = xkText) and FScanner.Items[LChild].Blank);
    LChild := FScanner.Items[LChild].NextSibling;
  end;
end;

function TXmlWriter.KeepsContentAsIs(AIndex: Integer): Boolean;
var
  LItem: TXmlItem;
begin
  LItem := FScanner.Items[AIndex];
  Result := LItem.Preserve or LItem.HasText or ((LItem.FirstChild >= 0) and not HasStructuralChild(AIndex));
end;

procedure TXmlWriter.WriteChildren(AIndex, ADepth: Integer);
var
  LChild: Integer;
  LItem: TXmlItem;
begin
  LChild := FScanner.Items[AIndex].FirstChild;
  while LChild >= 0 do
  begin
    LItem := FScanner.Items[LChild];
    if not ((LItem.Kind = xkText) and LItem.Blank) then
    begin
      NewLine(ADepth + 1);
      WriteItem(LChild, ADepth + 1);
    end;
    LChild := LItem.NextSibling;
  end;
  NewLine(ADepth);
end;

procedure TXmlWriter.WriteElement(AIndex, ADepth: Integer);
var
  LItem: TXmlItem;
begin
  LItem := FScanner.Items[AIndex];
  WriteStartTag(AIndex);
  if not LItem.SelfClosing then
  begin
    if KeepsContentAsIs(AIndex) then
      FOutput.Append(FSource, LItem.ContentStart, LItem.ContentEnd)
    else if LItem.FirstChild >= 0 then
      WriteChildren(AIndex, ADepth);
    WriteEndTag(AIndex);
  end;
end;

procedure TXmlWriter.WriteItem(AIndex, ADepth: Integer);
var
  LItem: TXmlItem;
begin
  LItem := FScanner.Items[AIndex];
  if LItem.Kind = xkElement then
    WriteElement(AIndex, ADepth)
  else
    FOutput.Append(FSource, LItem.StartPos, LItem.EndPos);
end;

procedure TXmlWriter.WriteTopLevel;
var
  LIndex: Integer;
  LFirst: Boolean;
begin
  LFirst := True;
  for LIndex := 0 to FScanner.ItemCount - 1 do
  begin
    if FScanner.Items[LIndex].Parent < 0 then
    begin
      if not LFirst then
        FOutput.Append(FEol);
      WriteItem(LIndex, 0);
      LFirst := False;
    end;
  end;
end;

function TXmlWriter.Run: TBytes;
begin
  if HasUtf8Bom(FSource) then
    FOutput.Append(FSource, 0, 3);
  WriteTopLevel;
  if EndsWithLineBreak(FSource) then
    FOutput.Append(FEol);
  Result := FOutput.ToBytes;
end;

{ TXmlProcessor }

function TXmlProcessor.Parse(const ASource: TBytes): TParseResult;
var
  LScanner: TXmlScanner;
begin
  LScanner := TXmlScanner.Create(ASource);
  try
    Result := LScanner.Run;
  finally
    LScanner.Free;
  end;
end;

function TXmlProcessor.Format(const ASource: TBytes; const AOptions: TFormatOptions): TFormatResult;
var
  LScanner: TXmlScanner;
  LWriter: TXmlWriter;
  LCheck: TParseResult;
begin
  Result := Default(TFormatResult);
  LScanner := TXmlScanner.Create(ASource);
  try
    LCheck := LScanner.Run;
    if not LCheck.Success then
      Result.Error := LCheck.Error
    else
    begin
      LWriter := TXmlWriter.Create(ASource, LScanner, AOptions);
      try
        Result.Output := LWriter.Run;
        Result.Success := True;
      finally
        LWriter.Free;
      end;
    end;
  finally
    LScanner.Free;
  end;
end;

end.
