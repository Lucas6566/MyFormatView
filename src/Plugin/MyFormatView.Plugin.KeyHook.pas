unit MyFormatView.Plugin.KeyHook;

{ Faz uma tecla chamar um comando do plugin mesmo quando o Notepad++ já a usa em outro comando (o F8 é, de fábrica,
  "Focus on Another View"). O Notepad++ resolve os atalhos depois de tirar a mensagem da fila, e os comandos dele
  vencem os dos plugins; por isso o plugin observa a fila com um hook WH_GETMESSAGE e, no lugar do WM_KEYDOWN, deixa
  passar o WM_COMMAND do próprio comando, como se o item de menu tivesse sido escolhido. }

interface

uses
  System.SysUtils,
  Winapi.Messages,
  Winapi.Windows;

type
  { As decisões sobre uma tecla, sem tocar no Windows. }
  TKeyRule = record
    { Verdadeiro para a tecla esperada apertada sozinha, sem Ctrl, Alt, Shift nem Windows. }
    class function IsPlain(AKey, AExpected: WPARAM; ACtrl, AAlt, AShift, AWin: Boolean): Boolean; static;
    { Bit 30 do lParam de WM_KEYDOWN: a tecla já estava apertada (repetição automática). }
    class function IsAutoRepeat(ALParam: LPARAM): Boolean; static;
    { O Notepad++ escreve o item de menu como "Nome<TAB>Atalho". Verdadeiro se o atalho é AShortcut. }
    class function MenuTextEndsWith(const AMenuText, AShortcut: string): Boolean; static;
  end;

  TCommandKeyHook = class
  strict private
    class var FInstance: TCommandKeyHook;
    FHook: HHOOK;
    FMainWindow: HWND;
    FKey: Word;
    FShortcut: string;
    FCommandId: Integer;
    class function HookProc(ACode: Integer; AWParam: WPARAM; ALParam: LPARAM): LRESULT; stdcall; static;
    { Só a janela principal e o que há dentro dela: com uma caixa de diálogo modal aberta o Notepad++ fica desabilitado
      e, em diálogos soltos (Localizar, Preferências), a tecla é deles. }
    function IsInsideEditor(AWindow: HWND): Boolean;
    { O usuário pode trocar o atalho do comando no Mapeador de atalhos; então a tecla deixa de ser do plugin. }
    function ShortcutStillBound: Boolean;
    procedure Redirect(var AMessage: TMsg);
    procedure Inspect(var AMessage: TMsg);
  public
    { AShortcut é o nome da tecla como o Notepad++ a mostra no menu (por exemplo, F8). Só um hook por vez. }
    constructor Create(AMainWindow: HWND; AKey: Word; const AShortcut: string; ACommandId: Integer);
    { Desfaz o hook. }
    destructor Destroy; override;
  end;

  EKeyHook = class(Exception);

implementation

{ TKeyRule }

class function TKeyRule.IsPlain(AKey, AExpected: WPARAM; ACtrl, AAlt, AShift, AWin: Boolean): Boolean;
begin
  Result := (AKey = AExpected) and not ACtrl and not AAlt and not AShift and not AWin;
end;

class function TKeyRule.IsAutoRepeat(ALParam: LPARAM): Boolean;
begin
  Result := (ALParam and (LPARAM(1) shl 30)) <> 0;
end;

class function TKeyRule.MenuTextEndsWith(const AMenuText, AShortcut: string): Boolean;
var
  LTab: Integer;
begin
  LTab := AMenuText.LastIndexOf(#9);
  Result := (LTab >= 0) and SameText(Trim(AMenuText.Substring(LTab + 1)), AShortcut);
end;

{ Procura o item de comando AId no menu e nos submenus; devolve o texto dele. }
function FindMenuText(AMenu: HMENU; AId: UINT; out AText: string): Boolean;
var
  LCount: Integer;
  LIndex: Integer;
  LSub: HMENU;
  LBuffer: array [0 .. 255] of Char;
begin
  Result := False;
  LCount := GetMenuItemCount(AMenu);
  LIndex := 0;
  while not Result and (LIndex < LCount) do
  begin
    LSub := GetSubMenu(AMenu, LIndex);
    if LSub <> 0 then
      Result := FindMenuText(LSub, AId, AText)
    else if GetMenuItemID(AMenu, LIndex) = AId then
    begin
      SetString(AText, PChar(@LBuffer[0]), GetMenuString(AMenu, LIndex, @LBuffer[0], Length(LBuffer), MF_BYPOSITION));
      Result := True;
    end;
    Inc(LIndex);
  end;
end;

{ TCommandKeyHook }

constructor TCommandKeyHook.Create(AMainWindow: HWND; AKey: Word; const AShortcut: string; ACommandId: Integer);
begin
  inherited Create;
  if FInstance <> nil then
    raise EKeyHook.Create('Já existe um hook de tecla ativo.');
  FMainWindow := AMainWindow;
  FKey := AKey;
  FShortcut := AShortcut;
  FCommandId := ACommandId;
  { O hook vale para a thread que lê a fila do Notepad++, a mesma que carrega o plugin. }
  FHook := SetWindowsHookEx(WH_GETMESSAGE, @TCommandKeyHook.HookProc, HInstance, GetCurrentThreadId);
  if FHook = 0 then
    raise EKeyHook.CreateFmt('Não foi possível observar o teclado (erro %d).', [GetLastError]);
  FInstance := Self;
end;

destructor TCommandKeyHook.Destroy;
begin
  if FHook <> 0 then
    UnhookWindowsHookEx(FHook);
  if FInstance = Self then
    FInstance := nil;
  inherited;
end;

class function TCommandKeyHook.HookProc(ACode: Integer; AWParam: WPARAM; ALParam: LPARAM): LRESULT;
var
  LMessage: PMsg;
begin
  { PM_REMOVE: a mensagem está saindo da fila para ser entregue (e não só espiada por PeekMessage). }
  if (ACode = HC_ACTION) and (AWParam = PM_REMOVE) and (FInstance <> nil) then
  try
    LMessage := PMsg(ALParam);
    if LMessage^.message = WM_KEYDOWN then
      FInstance.Inspect(LMessage^);
  except
    on LError: Exception do
      OutputDebugString(PChar('MyFormatView> KeyHook: ' + LError.Message));
  end;
  Result := CallNextHookEx(0, ACode, AWParam, ALParam);
end;

function TCommandKeyHook.IsInsideEditor(AWindow: HWND): Boolean;
begin
  Result := IsWindowEnabled(FMainWindow) and ((AWindow = FMainWindow) or IsChild(FMainWindow, AWindow));
end;

function TCommandKeyHook.ShortcutStillBound: Boolean;
var
  LText: string;
begin
  Result := FindMenuText(GetMenu(FMainWindow), FCommandId, LText) and TKeyRule.MenuTextEndsWith(LText, FShortcut);
end;

procedure TCommandKeyHook.Inspect(var AMessage: TMsg);
begin
  if TKeyRule.IsPlain(AMessage.wParam, FKey, GetKeyState(VK_CONTROL) < 0, GetKeyState(VK_MENU) < 0,
    GetKeyState(VK_SHIFT) < 0, (GetKeyState(VK_LWIN) < 0) or (GetKeyState(VK_RWIN) < 0)) and
    IsInsideEditor(AMessage.hwnd) and ShortcutStillBound then
    Redirect(AMessage);
end;

procedure TCommandKeyHook.Redirect(var AMessage: TMsg);
begin
  if TKeyRule.IsAutoRepeat(AMessage.lParam) then
  begin
    { Segurar a tecla não repete o comando: a mensagem some. }
    AMessage.message := WM_NULL;
    AMessage.wParam := 0;
  end
  else
  begin
    AMessage.hwnd := FMainWindow;
    AMessage.message := WM_COMMAND;
    AMessage.wParam := MakeWParam(Word(FCommandId), 0);
  end;
  AMessage.lParam := 0;
end;

end.
