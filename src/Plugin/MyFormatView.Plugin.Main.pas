unit MyFormatView.Plugin.Main;

{ O plugin: monta o menu, trata os comandos e as notificações do Notepad++ e liga a sessão, o editor e o painel. }

interface

uses
  System.SysUtils,
  Winapi.Windows,
  NppPlugin,
  MyFormatView.Core.Snapshot,
  MyFormatView.Plugin.AltClick,
  MyFormatView.Plugin.CtrlClick,
  MyFormatView.Plugin.KeyHook,
  MyFormatView.Plugin.Session,
  MyFormatView.UI.TreePanel;

const
  { Posição de cada comando no menu. O painel é registrado com o índice do segundo comando, porque o Notepad++
    restaura um painel visível executando o comando de mesmo índice: assim, reabrir o editor não formata nada. }
  C_CMD_FORMAT = 0;
  C_CMD_TREE = 1;

type
  TMyFormatViewPlugin = class(TNppPlugin)
  strict private
    class var FCurrent: TMyFormatViewPlugin;
    FSession: TSession;
    FPanel: TTreePanel;
    FAltClick: TAltClickHook;
    FCtrlClick: TCtrlClickHook;
    FKeyHook: TCommandKeyHook;
    FHeaderOutdated: Boolean;
    { O usuário fechou o painel (botão fechar ou menu): ele só volta quando o usuário o pedir (F8 ou menu). }
    FPanelClosedByUser: Boolean;
    FHidingPanel: Boolean;
    function CreateEditor(AView: HWND): IDocumentEditor;
    function ActiveBufferId: NativeUInt;
    function PanelShown: Boolean;
    procedure Inform(const AText: string; AIcon: UINT);
    procedure ReportFormat(const AReport: TFormatReport);
    procedure ShowPanel;
    { Esconde o painel por decisão do plugin, sem contar como um fechamento do usuário. }
    procedure HidePanel;
    { Passa ao painel o tema da visão AView (0: a ativa): as cores do realce de sintaxe só valem se a linguagem do
      documento dela é a do formato da árvore que o painel mostra. }
    procedure ApplyPanelTheme(AView: HWND = 0);
    { Troca a árvore do painel; como o formato pode mudar, as cores do tema são lidas de novo. }
    procedure ShowSnapshotInPanel(AView: HWND; const ASnapshot: IDocumentSnapshot);
    { Faz o painel mostrar a árvore do documento (ou a orientação, se ele não tem árvore). }
    procedure SyncPanel(ABufferId: NativeUInt);
    { Atualiza o aviso de árvore desatualizada no cabeçalho do painel. }
    procedure RefreshHeader;
    { Seleciona na árvore o nó sob o ponto (coordenadas do cliente da visão AView); falso se não há nó ali, se o painel
      está oculto ou se a árvore do documento está desatualizada. }
    function LocateInTree(const AEditor: IDocumentEditor; AView: HWND; AX, AY: Integer): Boolean;
    procedure HandleAltClick(AView: HWND; AX, AY: Integer);
    { Verdadeiro quando o clique foi tratado aqui, e o editor não deve recebê-lo. }
    function HandleCtrlClick(AView: HWND; AX, AY: Integer): Boolean;
    procedure HandleNodeActivated(ASender: TObject; ANode: Integer);
    procedure HandlePanelHidden(ASender: TObject);
  public
    class procedure Attach;
    class procedure Detach;
    { Registra a falha no depurador e, se pedido, avisa o usuário. }
    class procedure ReportFailure(const AContext: string; AError: Exception; ANotifyUser: Boolean);
    class property Current: TMyFormatViewPlugin read FCurrent;

    constructor Create;
    destructor Destroy; override;
    procedure BeNotified(ANotification: PSciNotification); override;
    procedure DoNppnBufferActivated(const ABufferId: NativeUInt); override;
    procedure DoNppnShutdown; override;
    procedure DoModified(const AView: HWND; const AModificationType: Integer); override;
    procedure DoUpdateUI(const AView: HWND; const AUpdated: Integer); override;
    procedure FormatDocument;
    procedure ToggleTree;
  end;

{ Comandos do menu. O Notepad++ chama estes procedimentos; nenhuma exceção pode sair deles. }
procedure CommandFormat; cdecl;
procedure CommandToggleTree; cdecl;

implementation

uses
  MyFormatView.Core.Json,
  MyFormatView.Core.Nodes,
  MyFormatView.Core.Service,
  MyFormatView.Core.Xml,
  MyFormatView.Plugin.Editor;

resourcestring
  SMenuFormat = 'Formatar';
  SMenuTree = 'Mostrar árvore';
  SFailureText = 'Não foi possível concluir a operação (%s).';
  SUnrecognizedText = 'Formato não reconhecido. O documento precisa começar com { ou [ (JSON) ou < (XML).';
  SInvalidText = 'O documento não pôde ser interpretado e não foi alterado.' + sLineBreak + sLineBreak +
    'Linha %d, coluna %d: %s';
  SReadOnlyText = 'O documento é somente leitura e precisaria ser alterado. Nada foi modificado.';
  SEncodingText = 'Esta codificação não é suportada (use UTF-8 ou ANSI de um byte). Nada foi modificado.';

const
  C_PLUGIN_NAME = 'MyFormatView';
  { O nome da tecla do Formatar, como o Notepad++ a mostra no menu. }
  C_KEY_NAME = 'F8';

{ TMyFormatViewPlugin }

class procedure TMyFormatViewPlugin.Attach;
begin
  FCurrent := TMyFormatViewPlugin.Create;
end;

class procedure TMyFormatViewPlugin.Detach;
begin
  FreeAndNil(FCurrent);
end;

class procedure TMyFormatViewPlugin.ReportFailure(const AContext: string; AError: Exception; ANotifyUser: Boolean);
var
  LParent: HWND;
begin
  OutputDebugString(PChar(Format('%s> %s: %s: "%s"', [C_PLUGIN_NAME, AContext, AError.ClassName, AError.Message])));
  if ANotifyUser then
  begin
    LParent := 0;
    if FCurrent <> nil then
      LParent := FCurrent.NppData.NppHandle;
    MessageBoxW(LParent, PWideChar(Format(SFailureText, [AError.Message])), C_PLUGIN_NAME, MB_ICONERROR);
  end;
end;

constructor TMyFormatViewPlugin.Create;
begin
  inherited Create;
  PluginName := C_PLUGIN_NAME;
  FSession := TSession.Create(TDocumentService.Create(TJsonProcessor.Create, TXmlProcessor.Create));
  AddFuncItem(SMenuFormat, CommandFormat, MakeShortcutKey(False, False, False, VK_F8));
  AddFuncItem(SMenuTree, CommandToggleTree);
end;

destructor TMyFormatViewPlugin.Destroy;
begin
  FreeAndNil(FKeyHook);
  FreeAndNil(FCtrlClick);
  FreeAndNil(FAltClick);
  FreeAndNil(FPanel);
  FreeAndNil(FSession);
  inherited;
end;

function TMyFormatViewPlugin.CreateEditor(AView: HWND): IDocumentEditor;
begin
  Result := TScintillaEditor.Create(NppData, AView, HasMinimalReplacementApi);
end;

function TMyFormatViewPlugin.ActiveBufferId: NativeUInt;
begin
  Result := CreateEditor(CurrentScintilla).BufferId;
end;

function TMyFormatViewPlugin.PanelShown: Boolean;
begin
  Result := (FPanel <> nil) and FPanel.Shown;
end;

procedure TMyFormatViewPlugin.Inform(const AText: string; AIcon: UINT);
begin
  MessageBoxW(NppData.NppHandle, PWideChar(AText), C_PLUGIN_NAME, MB_OK or AIcon);
end;

procedure TMyFormatViewPlugin.ShowPanel;
var
  LFocus: HWND;
begin
  FPanelClosedByUser := False;
  { Mostrar o painel leva o foco para ele; quem aperta F8 continua no editor, para digitar ou desfazer. }
  LFocus := GetFocus;
  if FPanel = nil then
  begin
    FPanel := TTreePanel.Create(Self);
    FPanel.OnNodeActivated := HandleNodeActivated;
    FPanel.OnHidden := HandlePanelHidden;
    FPanel.Show(Self, C_CMD_TREE);
  end
  else if not FPanel.Shown then
    FPanel.Show;
  SyncPanel(ActiveBufferId);
  { Mesmo com a mesma árvore na tela, o painel recém-aberto ou reaberto ainda não tem o tema, ou pode ter um antigo. }
  ApplyPanelTheme;
  if IsWindow(LFocus) and (GetFocus <> LFocus) then
    SetFocus(LFocus);
end;

procedure TMyFormatViewPlugin.HidePanel;
var
  LFocus: HWND;
begin
  if not PanelShown then
    Exit;
  LFocus := GetFocus;
  FHidingPanel := True;
  try
    FPanel.Hide;
  finally
    FHidingPanel := False;
  end;
  { Se o foco estava dentro do painel, ele volta ao editor em vez de se perder. }
  if (LFocus <> 0) and not IsWindowVisible(LFocus) then
    SetFocus(CurrentScintilla);
end;

procedure TMyFormatViewPlugin.HandlePanelHidden(ASender: TObject);
begin
  if not FHidingPanel then
    FPanelClosedByUser := True;
end;

procedure TMyFormatViewPlugin.ApplyPanelTheme(AView: HWND);
var
  LFormat: TDocumentFormat;
begin
  if FPanel = nil then
    Exit;
  if AView = 0 then
    AView := CurrentScintilla;
  LFormat := dfUnknown;
  if FPanel.Snapshot <> nil then
    LFormat := FPanel.Snapshot.DocumentFormat;
  FPanel.ApplyTheme(ReadEditorTheme(NppData, AView, LFormat));
end;

procedure TMyFormatViewPlugin.ShowSnapshotInPanel(AView: HWND; const ASnapshot: IDocumentSnapshot);
begin
  if FPanel.Snapshot = ASnapshot then
    Exit;
  FPanel.ShowSnapshot(ASnapshot);
  ApplyPanelTheme(AView);
end;

procedure TMyFormatViewPlugin.SyncPanel(ABufferId: NativeUInt);
begin
  if not PanelShown then
    Exit;
  ShowSnapshotInPanel(CurrentScintilla, FSession.SnapshotOf(ABufferId));
  RefreshHeader;
end;

procedure TMyFormatViewPlugin.RefreshHeader;
var
  LEditor: IDocumentEditor;
begin
  FHeaderOutdated := False;
  if not PanelShown then
    Exit;
  LEditor := CreateEditor(CurrentScintilla);
  FPanel.MarkStale((FSession.SnapshotOf(LEditor.BufferId) <> nil) and not FSession.IsCurrent(LEditor));
end;

procedure TMyFormatViewPlugin.ReportFormat(const AReport: TFormatReport);
begin
  case AReport.Status of
    fsFormatted:
      ShowPanel;
    fsUnrecognized:
      Inform(SUnrecognizedText, MB_ICONINFORMATION);
    fsInvalid:
      begin
        SyncPanel(ActiveBufferId);
        Inform(Format(SInvalidText, [AReport.Error.Line, AReport.Error.Column, AReport.Error.Text]), MB_ICONWARNING);
      end;
    fsReadOnly:
      Inform(SReadOnlyText, MB_ICONINFORMATION);
    fsUnsupportedEncoding:
      Inform(SEncodingText, MB_ICONINFORMATION);
  end;
end;

procedure TMyFormatViewPlugin.FormatDocument;
begin
  ReportFormat(FSession.FormatDocument(CreateEditor(CurrentScintilla)));
end;

procedure TMyFormatViewPlugin.ToggleTree;
begin
  if PanelShown then
    FPanel.Hide
  else
    ShowPanel;
end;

procedure TMyFormatViewPlugin.BeNotified(ANotification: PSciNotification);
begin
  inherited BeNotified(ANotification);
  if HWND(ANotification^.nmhdr.hwndFrom) <> NppData.NppHandle then
    Exit;
  try
    case ANotification^.nmhdr.code of
      NPPN_READY:
        begin
          if FAltClick = nil then
            FAltClick := TAltClickHook.Create([NppData.ScintillaMainHandle, NppData.ScintillaSecondHandle],
              HandleAltClick);
          if FCtrlClick = nil then
            FCtrlClick := TCtrlClickHook.Create([NppData.ScintillaMainHandle, NppData.ScintillaSecondHandle],
              HandleCtrlClick);
          { O comando só tem identificador depois que o Notepad++ monta o menu; por isso o hook nasce aqui. }
          if FKeyHook = nil then
            FKeyHook := TCommandKeyHook.Create(NppData.NppHandle, VK_F8, C_KEY_NAME, CmdIdFromDlgId(C_CMD_FORMAT));
        end;
      { O usuário trocou o tema (Configurador de estilos) ou o modo escuro, ou a linguagem do documento: com ela mudam
        os estilos de realce de onde saem as cores da árvore. }
      NPPN_WORDSTYLESUPDATED, NPPN_DARKMODECHANGED, NPPN_LANGCHANGED:
        ApplyPanelTheme;
      { O BufferID do documento fechado vem na própria notificação; o que a classe base usaria é o do ativo. }
      NPPN_FILECLOSED:
        FSession.Discard(ANotification^.nmhdr.idFrom);
    end;
  except
    on LError: Exception do
      ReportFailure('BeNotified', LError, False);
  end;
end;

procedure TMyFormatViewPlugin.DoNppnBufferActivated(const ABufferId: NativeUInt);
begin
  if FPanel = nil then
    Exit;
  { O painel acompanha o documento ativo: some em um documento sem árvore e volta, se o usuário não o fechou, em um
    que tem. }
  if FSession.SnapshotOf(ABufferId) = nil then
    HidePanel
  else if PanelShown then
    SyncPanel(ABufferId)
  else if not FPanelClosedByUser then
    ShowPanel;
end;

procedure TMyFormatViewPlugin.DoNppnShutdown;
begin
  FreeAndNil(FKeyHook);
  FreeAndNil(FCtrlClick);
  FreeAndNil(FAltClick);
end;

procedure TMyFormatViewPlugin.DoModified(const AView: HWND; const AModificationType: Integer);
begin
  { Só marca: a comparação com o texto de referência acontece no próximo SCN_UPDATEUI. }
  FHeaderOutdated := True;
end;

procedure TMyFormatViewPlugin.DoUpdateUI(const AView: HWND; const AUpdated: Integer);
begin
  if FHeaderOutdated then
    RefreshHeader;
end;

function TMyFormatViewPlugin.LocateInTree(const AEditor: IDocumentEditor; AView: HWND; AX, AY: Integer): Boolean;
var
  LNode: Integer;
begin
  Result := False;
  if not PanelShown then
    Exit;
  LNode := FSession.FindNodeAtPoint(AEditor, AX, AY);
  if LNode < 0 then
    Exit;
  { O clique pode ter sido na visão que ainda não era a ativa: garante que o painel mostra o documento dela. }
  ShowSnapshotInPanel(AView, FSession.SnapshotOf(AEditor.BufferId));
  FPanel.SelectNode(LNode);
  Result := True;
end;

procedure TMyFormatViewPlugin.HandleAltClick(AView: HWND; AX, AY: Integer);
begin
  LocateInTree(CreateEditor(AView), AView, AX, AY);
end;

function TMyFormatViewPlugin.HandleCtrlClick(AView: HWND; AX, AY: Integer): Boolean;
var
  LEditor: IDocumentEditor;
begin
  LEditor := CreateEditor(AView);
  Result := LocateInTree(LEditor, AView, AX, AY);
  { O editor não verá este clique (com Ctrl ele criaria um cursor extra); o cursor vai para o ponto clicado e o foco
    para o editor, como num clique comum. }
  if Result then
    LEditor.MoveCaret(LEditor.PositionAtPoint(AX, AY));
end;

procedure TMyFormatViewPlugin.HandleNodeActivated(ASender: TObject; ANode: Integer);
var
  LEditor: IDocumentEditor;
begin
  LEditor := CreateEditor(CurrentScintilla);
  { Um nó só vale para a árvore do documento que o painel está mostrando. }
  if FSession.SnapshotOf(LEditor.BufferId) = FPanel.Snapshot then
    FSession.RevealNode(LEditor, ANode);
end;

procedure CommandFormat;
begin
  try
    TMyFormatViewPlugin.Current.FormatDocument;
  except
    on LError: Exception do
      TMyFormatViewPlugin.ReportFailure('Formatar', LError, True);
  end;
end;

procedure CommandToggleTree;
begin
  try
    TMyFormatViewPlugin.Current.ToggleTree;
  except
    on LError: Exception do
      TMyFormatViewPlugin.ReportFailure('Mostrar árvore', LError, True);
  end;
end;

end.
