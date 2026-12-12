unit MyFormatView.UI.TreePanel;

{ Painel docável com a árvore de estrutura. Não fala com o Scintilla: mostra a árvore recebida e avisa o plugin
  quando o usuário dá duplo clique em um nó. Os filhos de cada nó só são criados quando ele é expandido. }

interface

uses
  System.Classes,
  System.SysUtils,
  Vcl.ComCtrls,
  Vcl.Controls,
  Vcl.Forms,
  Vcl.Graphics,
  Vcl.StdCtrls,
  MyFormatView.Core.Snapshot,
  MyFormatView.UI.Theme,
  NppDockingForms;

type
  TNodeActivatedEvent = procedure(ASender: TObject; ANode: Integer) of object;

  TTreePanel = class(TNppDockingForm)
    tvStructure: TTreeView;
    lblHint: TLabel;
    lblStale: TLabel;
    procedure FormCreate(Sender: TObject);
    procedure FormHide(Sender: TObject);
    procedure FormShow(Sender: TObject);
    procedure tvStructureAdvancedCustomDrawItem(Sender: TCustomTreeView; Node: TTreeNode; State: TCustomDrawState;
      Stage: TCustomDrawStage; var PaintImages, DefaultDraw: Boolean);
    procedure tvStructureDblClick(Sender: TObject);
    procedure tvStructureExpanding(Sender: TObject; Node: TTreeNode; var AllowExpansion: Boolean);
  strict private
    FShown: Boolean;
    FStale: Boolean;
    FTheme: TPanelTheme;
    FSnapshot: IDocumentSnapshot;
    FOnNodeActivated: TNodeActivatedEvent;
    FOnHidden: TNotifyEvent;
    procedure HandleDock(ASender: TObject);
    procedure HandleFloat(ASender: TObject);
    procedure MarkMenuItem(AChecked: Boolean);
    function IsGroup(ATreeNode: TTreeNode): Boolean;
    { Índice do nó na árvore do documento; para um grupo, o do primeiro nó que ele reúne. }
    function NodeIndexOf(ATreeNode: TTreeNode): Integer;
    function AddNode(AParent: TTreeNode; ANode: Integer): TTreeNode;
    procedure AddRange(AParent: TTreeNode; AFirst: Integer);
    procedure AddGroups(AParent: TTreeNode; AFirst: Integer);
    procedure LoadChildren(AParent: TTreeNode);
    function FindChild(AParent: TTreeNode; ANode: Integer): TTreeNode;
    procedure SetHintVisible(AVisible: Boolean);
    { Verdadeiro quando o rótulo do nó é desenhado por trechos coloridos, e não pelo texto único do controle. }
    function PaintsColoredLabel(ATreeNode: TTreeNode; AState: TCustomDrawState): Boolean;
    procedure DrawColoredLabel(ATreeNode: TTreeNode; ACanvas: TCanvas);
  public
    { Mostra a árvore do snapshot. Se for o mesmo que já está na tela, não reconstrói. }
    procedure ShowSnapshot(const ASnapshot: IDocumentSnapshot);
    procedure ClearSnapshot;
    { Seleciona o nó e o torna visível, expandindo os ancestrais. Não muda o foco. }
    procedure SelectNode(ANode: Integer);
    { Indica no cabeçalho do painel que a árvore não corresponde mais ao texto. }
    procedure MarkStale(AStale: Boolean);
    { Passa a cor e a fonte do tema do editor para a árvore, o texto de orientação e a faixa de aviso. }
    procedure ApplyTheme(const ATheme: TPanelTheme);
    { Verdadeiro entre o Show e o Hide chamados pelo Notepad++ ou pelo plugin. }
    property Shown: Boolean read FShown;
    property Snapshot: IDocumentSnapshot read FSnapshot;
    property OnNodeActivated: TNodeActivatedEvent read FOnNodeActivated write FOnNodeActivated;
    { Disparado quando o painel some, por qualquer caminho (botão fechar, menu ou o próprio plugin). }
    property OnHidden: TNotifyEvent read FOnHidden write FOnHidden;
  end;

implementation

{$R *.dfm}

uses
  System.Generics.Collections,
  System.Types,
  Winapi.CommCtrl,
  Winapi.Windows,
  MyFormatView.Core.Labels,
  MyFormatView.Core.Nodes,
  NppPlugin;

{ Importada direto da uxtheme: a de Winapi.UxTheme é um ponteiro que só uma biblioteca de temas inicializada preenche,
  e numa DLL ficaria vazia. }
function SetWindowTheme(AWnd: HWND; ASubAppName, ASubIdList: PWideChar): HRESULT; stdcall;
  external 'uxtheme.dll' name 'SetWindowTheme';

const
  { Estilos visuais do TreeView: o claro é o do Windows; o escuro, o que o Notepad++ usa nas suas listas. }
  C_THEME_DARK = 'DarkMode_Explorer';
  C_AMBER = $0007C1FF;
  { Quanto do âmbar entra no fundo do aviso, e quanto do texto entra nas linhas que ligam os nós. }
  C_BANNER_AMBER_PERCENT = 28;
  C_LINE_TEXT_PERCENT = 45;
  { Um nó com mais filhos que isto mostra grupos de C_PAGE_SIZE filhos: o TreeView fica lento ao receber dezenas de
    milhares de irmãos de uma vez. O grupo é um nó da tela sem correspondente no documento; guarda o índice do
    primeiro filho que reúne, marcado pelo bit C_GROUP_FLAG. }
  C_PAGE_SIZE = 500;
  C_GROUP_FLAG = NativeInt(1) shl 40;

resourcestring
  SPanelHint = 'Pressione F8 para formatar o documento e ver a sua estrutura.';
  SGroupLabel = '[%d … %d]';
  { O título do painel é estreito: ali só cabe a palavra; a mensagem completa fica na faixa do topo. }
  SStaleInfo = 'desatualizada';
  SStaleBanner = 'Árvore desatualizada: o texto mudou depois do último F8. Pressione F8 para atualizá-la.';

procedure TTreePanel.FormCreate(Sender: TObject);
begin
  NppDefaultDockingMask := DWS_DF_CONT_LEFT;
  OnDock := HandleDock;
  OnFloat := HandleFloat;
  lblHint.Caption := SPanelHint;
  lblStale.Caption := SStaleBanner;
  SetHintVisible(True);
end;

procedure TTreePanel.SetHintVisible(AVisible: Boolean);
begin
  lblHint.Visible := AVisible;
  tvStructure.Visible := not AVisible;
end;

procedure TTreePanel.MarkMenuItem(AChecked: Boolean);
begin
  if AChecked then
    SafeSendMessage(Npp.NppData.NppHandle, NPPM_SETMENUITEMCHECK, CmdId, 1)
  else
    SafeSendMessage(Npp.NppData.NppHandle, NPPM_SETMENUITEMCHECK, CmdId, 0);
end;

procedure TTreePanel.FormShow(Sender: TObject);
begin
  FShown := True;
  MarkMenuItem(True);
end;

procedure TTreePanel.FormHide(Sender: TObject);
begin
  FShown := False;
  MarkMenuItem(False);
  if Assigned(FOnHidden) then
    FOnHidden(Self);
end;

procedure TTreePanel.ApplyTheme(const ATheme: TPanelTheme);
begin
  FTheme := ATheme;
  Color := ATheme.Background;
  if ATheme.FontName <> '' then
    Font.Name := ATheme.FontName;
  if ATheme.FontSize > 0 then
    Font.Size := ATheme.FontSize;
  { A árvore e o texto de orientação herdam a fonte do painel (ParentFont). }
  Font.Color := ATheme.Foreground;
  tvStructure.Color := ATheme.Background;
  { A faixa de aviso mistura âmbar ao fundo do tema: legível em tema claro e em tema escuro. }
  lblStale.Color := TColorMath.Blend(ATheme.Background, C_AMBER, C_BANNER_AMBER_PERCENT);
  lblStale.Font.Color := ATheme.Foreground;
  tvStructure.HandleNeeded;
  tvStructure.Perform(TVM_SETLINECOLOR, 0, TColorMath.Blend(ATheme.Background, ATheme.Foreground, C_LINE_TEXT_PERCENT));
  { Barras de rolagem, realce da seleção e setas no estilo escuro do Notepad++; no tema claro, o padrão do Windows. }
  if ATheme.IsDark then
    SetWindowTheme(tvStructure.Handle, C_THEME_DARK, nil)
  else
    SetWindowTheme(tvStructure.Handle, nil, nil);
  tvStructure.Invalidate;
end;

function TTreePanel.PaintsColoredLabel(ATreeNode: TTreeNode; AState: TCustomDrawState): Boolean;
begin
  { O nó selecionado fica com o desenho do controle, para manter o realce do tema do Windows. }
  Result := FTheme.HasRoleColors and (FSnapshot <> nil) and not IsGroup(ATreeNode) and not (cdsSelected in AState);
end;

{ Desenha o rótulo por cima do texto que o controle já pôs (na cor do fundo, portanto invisível), um trecho por vez, na
  cor que o tema do editor dá ao papel dele. }
procedure TTreePanel.DrawColoredLabel(ATreeNode: TTreeNode; ACanvas: TCanvas);
var
  LRuns: TLabelRuns;
  LRun: TLabelRun;
  LRect: TRect;
  LWidth: Integer;
  LX: Integer;
  LY: Integer;
begin
  LRuns := FSnapshot.RunsOf(NodeIndexOf(ATreeNode));
  LWidth := 0;
  for LRun in LRuns do
    Inc(LWidth, ACanvas.TextWidth(LRun.Text));
  { O controle centra o texto no retângulo do rótulo, com a mesma folga nos dois lados. }
  LRect := ATreeNode.DisplayRect(True);
  LX := LRect.Left + (LRect.Width - LWidth) div 2;
  LY := LRect.Top + (LRect.Height - ACanvas.TextHeight('Wg')) div 2;
  ACanvas.Brush.Style := bsClear;
  for LRun in LRuns do
  begin
    ACanvas.Font.Color := FTheme.ColorOf(LRun.Role);
    ACanvas.TextOut(LX, LY, LRun.Text);
    Inc(LX, ACanvas.TextWidth(LRun.Text));
  end;
end;

procedure TTreePanel.tvStructureAdvancedCustomDrawItem(Sender: TCustomTreeView; Node: TTreeNode; State: TCustomDrawState;
  Stage: TCustomDrawStage; var PaintImages, DefaultDraw: Boolean);
begin
  if not PaintsColoredLabel(Node, State) then
    Exit;
  case Stage of
    cdPrePaint:
      begin
        Sender.Canvas.Font.Color := tvStructure.Color;
        Sender.Canvas.Brush.Color := tvStructure.Color;
      end;
    cdPostPaint:
      try
        DrawColoredLabel(Node, Sender.Canvas);
      except
        { Esta rotina roda dentro do laço de mensagens do Notepad++: nenhuma exceção pode sair dela. }
        on LError: Exception do
          OutputDebugString(PChar('MyFormatView> DrawColoredLabel: ' + LError.Message));
      end;
  end;
end;

procedure TTreePanel.HandleDock(ASender: TObject);
begin
  MarkMenuItem(True);
end;

procedure TTreePanel.HandleFloat(ASender: TObject);
begin
  MarkMenuItem(True);
end;

function TTreePanel.IsGroup(ATreeNode: TTreeNode): Boolean;
begin
  Result := (NativeInt(ATreeNode.Data) and C_GROUP_FLAG) <> 0;
end;

function TTreePanel.NodeIndexOf(ATreeNode: TTreeNode): Integer;
begin
  Result := Integer(NativeInt(ATreeNode.Data) and not C_GROUP_FLAG);
end;

function TTreePanel.AddNode(AParent: TTreeNode; ANode: Integer): TTreeNode;
begin
  Result := tvStructure.Items.AddChild(AParent, FSnapshot.LabelOf(ANode));
  Result.Data := Pointer(NativeInt(ANode));
  Result.HasChildren := FSnapshot.Tree[ANode].ChildCount > 0;
end;

{ Cria até C_PAGE_SIZE nós, a partir de AFirst e seguindo os irmãos. }
procedure TTreePanel.AddRange(AParent: TTreeNode; AFirst: Integer);
var
  LTree: TDocTree;
  LChild: Integer;
  LCount: Integer;
begin
  LTree := FSnapshot.Tree;
  LChild := AFirst;
  LCount := 0;
  while (LChild >= 0) and (LCount < C_PAGE_SIZE) do
  begin
    AddNode(AParent, LChild);
    LChild := LTree.Ref(LChild)^.NextSibling;
    Inc(LCount);
  end;
end;

{ Reúne os irmãos a partir de AFirst em grupos de C_PAGE_SIZE, rotulados com a posição do primeiro e do último. }
procedure TTreePanel.AddGroups(AParent: TTreeNode; AFirst: Integer);
var
  LTree: TDocTree;
  LChild: Integer;
  LGroupFirst: Integer;
  LStart: Integer;
  LCount: Integer;
  LGroup: TTreeNode;
begin
  LTree := FSnapshot.Tree;
  LChild := AFirst;
  LStart := 0;
  while LChild >= 0 do
  begin
    LGroupFirst := LChild;
    LCount := 0;
    while (LChild >= 0) and (LCount < C_PAGE_SIZE) do
    begin
      LChild := LTree.Ref(LChild)^.NextSibling;
      Inc(LCount);
    end;
    LGroup := tvStructure.Items.AddChild(AParent, Format(SGroupLabel, [LStart, LStart + LCount - 1]));
    LGroup.Data := Pointer(C_GROUP_FLAG or LGroupFirst);
    LGroup.HasChildren := True;
    Inc(LStart, LCount);
  end;
end;

procedure TTreePanel.LoadChildren(AParent: TTreeNode);
var
  LNode: TDocNode;
begin
  if (FSnapshot = nil) or (AParent.Count > 0) then
    Exit;
  tvStructure.Items.BeginUpdate;
  try
    if IsGroup(AParent) then
      AddRange(AParent, NodeIndexOf(AParent))
    else
    begin
      LNode := FSnapshot.Tree[NodeIndexOf(AParent)];
      if LNode.ChildCount > C_PAGE_SIZE then
        AddGroups(AParent, LNode.FirstChild)
      else
        AddRange(AParent, LNode.FirstChild);
    end;
  finally
    tvStructure.Items.EndUpdate;
  end;
end;

{ Procura entre os filhos de AParent, já carregados; se estiverem em grupos, abre o grupo que contém o nó. }
function TTreePanel.FindChild(AParent: TTreeNode; ANode: Integer): TTreeNode;
var
  LTree: TDocTree;
  LChild: Integer;
  LOrdinal: Integer;
begin
  Result := AParent.GetFirstChild;
  if (Result <> nil) and IsGroup(Result) then
  begin
    LTree := FSnapshot.Tree;
    LChild := LTree.Ref(NodeIndexOf(AParent))^.FirstChild;
    LOrdinal := 0;
    while (LChild >= 0) and (LChild <> ANode) do
    begin
      LChild := LTree.Ref(LChild)^.NextSibling;
      Inc(LOrdinal);
    end;
    if LChild < 0 then
      Result := nil
    else
    begin
      Result := AParent.Item[LOrdinal div C_PAGE_SIZE];
      Result.Expand(False);
      Result := Result.GetFirstChild;
    end;
  end;
  while (Result <> nil) and (NodeIndexOf(Result) <> ANode) do
    Result := Result.GetNextSibling;
end;

procedure TTreePanel.ShowSnapshot(const ASnapshot: IDocumentSnapshot);
var
  LRoot: TTreeNode;
begin
  if ASnapshot = FSnapshot then
    Exit;
  FSnapshot := ASnapshot;
  MarkStale(False);
  tvStructure.Items.BeginUpdate;
  try
    tvStructure.Items.Clear;
    if FSnapshot <> nil then
    begin
      LRoot := AddNode(nil, 0);
      LRoot.Expand(False);
    end;
  finally
    tvStructure.Items.EndUpdate;
  end;
  SetHintVisible(FSnapshot = nil);
end;

procedure TTreePanel.ClearSnapshot;
begin
  ShowSnapshot(nil);
end;

procedure TTreePanel.SelectNode(ANode: Integer);
var
  LTree: TDocTree;
  LPath: TList<Integer>;
  LCurrent: TTreeNode;
  LStep: Integer;
begin
  if (FSnapshot = nil) or (tvStructure.Items.Count = 0) then
    Exit;
  LTree := FSnapshot.Tree;
  if (ANode < 0) or (ANode >= LTree.Count) then
    Exit;
  LPath := TList<Integer>.Create;
  try
    { Do nó até a raiz, e depois invertido: a raiz fica na posição 0. }
    while ANode >= 0 do
    begin
      LPath.Insert(0, ANode);
      ANode := LTree[ANode].Parent;
    end;
    LCurrent := tvStructure.Items.GetFirstNode;
    for LStep := 1 to LPath.Count - 1 do
    begin
      if LCurrent <> nil then
      begin
        LCurrent.Expand(False);
        LCurrent := FindChild(LCurrent, LPath[LStep]);
      end;
    end;
  finally
    LPath.Free;
  end;
  if LCurrent <> nil then
  begin
    tvStructure.Selected := LCurrent;
    LCurrent.MakeVisible;
  end;
end;

procedure TTreePanel.MarkStale(AStale: Boolean);
begin
  if AStale = FStale then
    Exit;
  FStale := AStale;
  lblStale.Visible := AStale;
  if AStale then
    UpdateDisplayInfo(SStaleInfo)
  else
    UpdateDisplayInfo('');
end;

procedure TTreePanel.tvStructureExpanding(Sender: TObject; Node: TTreeNode; var AllowExpansion: Boolean);
begin
  LoadChildren(Node);
end;

procedure TTreePanel.tvStructureDblClick(Sender: TObject);
var
  LPoint: TPoint;
  LNode: TTreeNode;
begin
  { Só vale o nó sob o cursor: em área vazia, Selected ainda aponta para o clique anterior. }
  LPoint := tvStructure.ScreenToClient(Mouse.CursorPos);
  LNode := tvStructure.GetNodeAt(LPoint.X, LPoint.Y);
  { Um grupo não existe no documento: o duplo clique só o expande ou recolhe. }
  if (LNode = nil) or IsGroup(LNode) then
    Exit;
  { Um clique à direita de um rótulo curto acha o nó, mas o controle não o seleciona: o realce acompanha o destino. }
  if tvStructure.Selected <> LNode then
    tvStructure.Selected := LNode;
  if Assigned(FOnNodeActivated) then
    FOnNodeActivated(Self, NodeIndexOf(LNode));
end;

end.
