unit MyFormatView.Plugin.CtrlClick;

{ Reconhece o Ctrl+Click nas janelas do Scintilla. Diferente do Alt+Click, que só observa, aqui o plugin pode ficar com
  o clique: quando ele o trata (localiza o campo na árvore), o Scintilla não o recebe, porque com Ctrl ele acrescentaria
  um cursor extra (edição em vários pontos) a cada clique. Quando o plugin não o trata, a mensagem segue para o
  Scintilla e nada muda. }

interface

uses
  System.SysUtils,
  Winapi.Windows;

type
  { Acompanha um clique com o botão esquerdo para que o botão que sobe tenha o mesmo destino do que desceu: se o plugin
    ficou com o clique, o Scintilla também não deve ver o fim dele. }
  TCtrlClickFilter = record
  strict private
    FSwallowing: Boolean;
  public
    { Só o Ctrl, sem Alt nem Shift. Ctrl+Alt é também o AltGr de vários teclados. }
    class function IsCtrlClick(ACtrl, AAlt, AShift: Boolean): Boolean; static;
    { Registra o botão pressionado; ASwallowed diz se o plugin ficou com o clique. }
    procedure Press(ASwallowed: Boolean);
    { Verdadeiro quando o botão subiu fechando um clique de que o plugin ficou. Vale uma vez por clique. }
    function Release: Boolean;
    procedure Cancel;
  end;

  { Verdadeiro quando o plugin tratou o clique e o Scintilla não deve recebê-lo. As coordenadas são do cliente da janela
    AEditor. }
  TCtrlClickEvent = function(AEditor: HWND; AX, AY: Integer): Boolean of object;

  ECtrlClickHook = class(Exception);

  TCtrlClickHook = class
  strict private
    FEditors: TArray<HWND>;
    FOnCtrlClick: TCtrlClickEvent;
    FFilter: TCtrlClickFilter;
    { Verdadeiro quando a mensagem não deve seguir para o Scintilla. }
    function Intercepts(AEditor: HWND; AMessage: UINT; ALParam: LPARAM): Boolean;
    class function SubclassProc(AWnd: HWND; AMessage: UINT; AWParam: WPARAM; ALParam: LPARAM; AId: UINT_PTR;
      ARefData: DWORD_PTR): LRESULT; stdcall; static;
  public
    constructor Create(const AEditors: array of HWND; AOnCtrlClick: TCtrlClickEvent);
    { Tira o subclass das janelas que ainda existirem. }
    destructor Destroy; override;
  end;

implementation

uses
  Winapi.Messages;

const
  { Diferente do identificador do Alt+Click: os dois subclasses convivem na mesma janela. }
  C_SUBCLASS_ID = 2;
  C_COMCTL32 = 'comctl32.dll';

type
  TSubclassProc = function(AWnd: HWND; AMessage: UINT; AWParam: WPARAM; ALParam: LPARAM; AId: UINT_PTR;
    ARefData: DWORD_PTR): LRESULT; stdcall;

{ Importadas direto da comctl32, pelo mesmo motivo do Alt+Click: as de Winapi.CommCtrl dependem de uma variável da RTL
  que só um programa VCL inicializa, e numa DLL falhariam em silêncio. }
function SetWindowSubclass(AWnd: HWND; AProc: TSubclassProc; AId: UINT_PTR; ARefData: DWORD_PTR): BOOL; stdcall;
  external C_COMCTL32 name 'SetWindowSubclass';
function RemoveWindowSubclass(AWnd: HWND; AProc: TSubclassProc; AId: UINT_PTR): BOOL; stdcall;
  external C_COMCTL32 name 'RemoveWindowSubclass';
function DefSubclassProc(AWnd: HWND; AMessage: UINT; AWParam: WPARAM; ALParam: LPARAM): LRESULT; stdcall;
  external C_COMCTL32 name 'DefSubclassProc';

{ TCtrlClickFilter }

class function TCtrlClickFilter.IsCtrlClick(ACtrl, AAlt, AShift: Boolean): Boolean;
begin
  Result := ACtrl and not AAlt and not AShift;
end;

procedure TCtrlClickFilter.Press(ASwallowed: Boolean);
begin
  FSwallowing := ASwallowed;
end;

function TCtrlClickFilter.Release: Boolean;
begin
  Result := FSwallowing;
  FSwallowing := False;
end;

procedure TCtrlClickFilter.Cancel;
begin
  FSwallowing := False;
end;

{ TCtrlClickHook }

class function TCtrlClickHook.SubclassProc(AWnd: HWND; AMessage: UINT; AWParam: WPARAM; ALParam: LPARAM; AId: UINT_PTR;
  ARefData: DWORD_PTR): LRESULT;
var
  LHook: TCtrlClickHook;
  LIntercepted: Boolean;
begin
  LHook := TCtrlClickHook(ARefData);
  LIntercepted := False;
  try
    LIntercepted := LHook.Intercepts(AWnd, AMessage, ALParam);
  except
    on LError: Exception do
      OutputDebugString(PChar('MyFormatView> CtrlClick: ' + LError.Message));
  end;
  if AMessage = WM_NCDESTROY then
    RemoveWindowSubclass(AWnd, TCtrlClickHook.SubclassProc, AId);
  if LIntercepted then
    Result := 0
  else
    Result := DefSubclassProc(AWnd, AMessage, AWParam, ALParam);
end;

constructor TCtrlClickHook.Create(const AEditors: array of HWND; AOnCtrlClick: TCtrlClickEvent);
var
  LIndex: Integer;
begin
  inherited Create;
  FOnCtrlClick := AOnCtrlClick;
  SetLength(FEditors, Length(AEditors));
  for LIndex := 0 to High(AEditors) do
    FEditors[LIndex] := AEditors[LIndex];
  { Se alguma janela falhar, o destrutor (chamado pela exceção) desfaz as que já foram feitas. }
  for LIndex := 0 to High(FEditors) do
    if not SetWindowSubclass(FEditors[LIndex], TCtrlClickHook.SubclassProc, C_SUBCLASS_ID, DWORD_PTR(Self)) then
      raise ECtrlClickHook.CreateFmt('Não foi possível observar a janela do editor (%d).', [FEditors[LIndex]]);
end;

destructor TCtrlClickHook.Destroy;
var
  LEditor: HWND;
begin
  for LEditor in FEditors do
    RemoveWindowSubclass(LEditor, TCtrlClickHook.SubclassProc, C_SUBCLASS_ID);
  inherited;
end;

function TCtrlClickHook.Intercepts(AEditor: HWND; AMessage: UINT; ALParam: LPARAM): Boolean;
var
  LTreated: Boolean;
begin
  Result := False;
  case AMessage of
    { O segundo de dois cliques rápidos chega como duplo clique, não como WM_LBUTTONDOWN. }
    WM_LBUTTONDOWN, WM_LBUTTONDBLCLK:
      begin
        LTreated := Assigned(FOnCtrlClick) and
          TCtrlClickFilter.IsCtrlClick(GetKeyState(VK_CONTROL) < 0, GetKeyState(VK_MENU) < 0,
            GetKeyState(VK_SHIFT) < 0) and
          FOnCtrlClick(AEditor, SmallInt(ALParam and $FFFF), SmallInt((ALParam shr 16) and $FFFF));
        FFilter.Press(LTreated);
        Result := LTreated;
      end;
    WM_LBUTTONUP:
      Result := FFilter.Release;
    WM_CANCELMODE, WM_CAPTURECHANGED:
      FFilter.Cancel;
  end;
end;

end.
