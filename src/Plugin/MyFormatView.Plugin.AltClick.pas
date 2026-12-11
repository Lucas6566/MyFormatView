unit MyFormatView.Plugin.AltClick;

{ Reconhece o Alt+Click nas janelas do Scintilla. O Scintilla não notifica o clique simples, então o plugin
  observa as mensagens do mouse por subclass. A mensagem sempre segue para o Scintilla, que continua tratando
  Alt+arrasto como seleção em coluna. }

interface

uses
  System.SysUtils,
  Winapi.Windows;

type
  { Reconhece um clique com Alt, sem Ctrl nem Shift (o que também exclui o AltGr), sem arrasto. }
  TAltClickGesture = record
  strict private
    FPressed: Boolean;
    FX: Integer;
    FY: Integer;
  public
    procedure Press(AX, AY: Integer; AAlt, ACtrl, AShift: Boolean);
    { Os tamanhos são os de SM_CXDRAG e SM_CYDRAG: o mouse pode se afastar até a metade deles sem virar arrasto. }
    procedure Move(AX, AY, ADragWidth, ADragHeight: Integer);
    { Verdadeiro quando o botão subiu fechando um Alt+Click. }
    function Release: Boolean;
    procedure Cancel;
  end;

  TAltClickEvent = procedure(AEditor: HWND; AX, AY: Integer) of object;

  EAltClickHook = class(Exception);

  TAltClickHook = class
  strict private
    FEditors: TArray<HWND>;
    FOnAltClick: TAltClickEvent;
    FGesture: TAltClickGesture;
    FEditor: HWND;
    FReleaseX: Integer;
    FReleaseY: Integer;
    function Observe(AEditor: HWND; AMessage: UINT; ALParam: LPARAM): Boolean;
    procedure Fire;
    class function SubclassProc(AWnd: HWND; AMessage: UINT; AWParam: WPARAM; ALParam: LPARAM; AId: UINT_PTR;
      ARefData: DWORD_PTR): LRESULT; stdcall; static;
  public
    constructor Create(const AEditors: array of HWND; AOnAltClick: TAltClickEvent);
    { Tira o subclass das janelas que ainda existirem. }
    destructor Destroy; override;
  end;

implementation

uses
  Winapi.Messages;

const
  C_SUBCLASS_ID = 1;
  C_COMCTL32 = 'comctl32.dll';

type
  TSubclassProc = function(AWnd: HWND; AMessage: UINT; AWParam: WPARAM; ALParam: LPARAM; AId: UINT_PTR;
    ARefData: DWORD_PTR): LRESULT; stdcall;

{ Importadas direto da comctl32. Não use as de Winapi.CommCtrl: aquelas dependem de uma variável da RTL
  (ComCtl32DLL) que só um programa VCL inicializa, e numa DLL falham em silêncio (devolvem False e, no caso de
  DefSubclassProc, deixariam de repassar a mensagem ao Scintilla). }
function SetWindowSubclass(AWnd: HWND; AProc: TSubclassProc; AId: UINT_PTR; ARefData: DWORD_PTR): BOOL; stdcall;
  external C_COMCTL32 name 'SetWindowSubclass';
function RemoveWindowSubclass(AWnd: HWND; AProc: TSubclassProc; AId: UINT_PTR): BOOL; stdcall;
  external C_COMCTL32 name 'RemoveWindowSubclass';
function DefSubclassProc(AWnd: HWND; AMessage: UINT; AWParam: WPARAM; ALParam: LPARAM): LRESULT; stdcall;
  external C_COMCTL32 name 'DefSubclassProc';

{ TAltClickGesture }

procedure TAltClickGesture.Press(AX, AY: Integer; AAlt, ACtrl, AShift: Boolean);
begin
  FPressed := AAlt and not ACtrl and not AShift;
  FX := AX;
  FY := AY;
end;

procedure TAltClickGesture.Move(AX, AY, ADragWidth, ADragHeight: Integer);
begin
  if FPressed and ((Abs(AX - FX) > ADragWidth div 2) or (Abs(AY - FY) > ADragHeight div 2)) then
    FPressed := False;
end;

function TAltClickGesture.Release: Boolean;
begin
  Result := FPressed;
  FPressed := False;
end;

procedure TAltClickGesture.Cancel;
begin
  FPressed := False;
end;

{ TAltClickHook }

class function TAltClickHook.SubclassProc(AWnd: HWND; AMessage: UINT; AWParam: WPARAM; ALParam: LPARAM; AId: UINT_PTR;
  ARefData: DWORD_PTR): LRESULT;
var
  LHook: TAltClickHook;
  LClicked: Boolean;
begin
  LHook := TAltClickHook(ARefData);
  LClicked := False;
  try
    LClicked := LHook.Observe(AWnd, AMessage, ALParam);
  except
    on LError: Exception do
      OutputDebugString(PChar('MyFormatView> AltClick: ' + LError.Message));
  end;
  if AMessage = WM_NCDESTROY then
    RemoveWindowSubclass(AWnd, TAltClickHook.SubclassProc, AId);
  Result := DefSubclassProc(AWnd, AMessage, AWParam, ALParam);
  if LClicked then
  try
    LHook.Fire;
  except
    on LError: Exception do
      OutputDebugString(PChar('MyFormatView> AltClick: ' + LError.Message));
  end;
end;

constructor TAltClickHook.Create(const AEditors: array of HWND; AOnAltClick: TAltClickEvent);
var
  LIndex: Integer;
begin
  inherited Create;
  FOnAltClick := AOnAltClick;
  SetLength(FEditors, Length(AEditors));
  for LIndex := 0 to High(AEditors) do
    FEditors[LIndex] := AEditors[LIndex];
  { Se alguma janela falhar, o destrutor (chamado pela exceção) desfaz as que já foram feitas. }
  for LIndex := 0 to High(FEditors) do
    if not SetWindowSubclass(FEditors[LIndex], TAltClickHook.SubclassProc, C_SUBCLASS_ID, DWORD_PTR(Self)) then
      raise EAltClickHook.CreateFmt('Não foi possível observar a janela do editor (%d).', [FEditors[LIndex]]);
end;

destructor TAltClickHook.Destroy;
var
  LEditor: HWND;
begin
  for LEditor in FEditors do
    RemoveWindowSubclass(LEditor, TAltClickHook.SubclassProc, C_SUBCLASS_ID);
  inherited;
end;

function TAltClickHook.Observe(AEditor: HWND; AMessage: UINT; ALParam: LPARAM): Boolean;
var
  LX: Integer;
  LY: Integer;
begin
  Result := False;
  LX := SmallInt(ALParam and $FFFF);
  LY := SmallInt((ALParam shr 16) and $FFFF);
  case AMessage of
    WM_LBUTTONDOWN:
      begin
        FEditor := AEditor;
        FGesture.Press(LX, LY, GetKeyState(VK_MENU) < 0, GetKeyState(VK_CONTROL) < 0, GetKeyState(VK_SHIFT) < 0);
      end;
    WM_MOUSEMOVE:
      FGesture.Move(LX, LY, GetSystemMetrics(SM_CXDRAG), GetSystemMetrics(SM_CYDRAG));
    WM_LBUTTONUP:
      begin
        FReleaseX := LX;
        FReleaseY := LY;
        Result := (AEditor = FEditor) and FGesture.Release;
      end;
    WM_CANCELMODE, WM_CAPTURECHANGED:
      FGesture.Cancel;
  end;
end;

procedure TAltClickHook.Fire;
begin
  if Assigned(FOnAltClick) then
    FOnAltClick(FEditor, FReleaseX, FReleaseY);
end;

end.
