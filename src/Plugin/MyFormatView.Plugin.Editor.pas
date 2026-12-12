unit MyFormatView.Plugin.Editor;

{ O editor de verdade: implementa IDocumentEditor sobre uma das duas janelas do Scintilla do Notepad++. }

interface

uses
  Winapi.Windows,
  System.SysUtils,
  NppPlugin,
  MyFormatView.Core.Labels,
  MyFormatView.Core.Nodes,
  MyFormatView.Core.Parser,
  MyFormatView.Plugin.Session,
  MyFormatView.UI.Theme;

type
  TScintillaEditor = class(TInterfacedObject, IDocumentEditor)
  strict private
    FNpp: HWND;
    FView: HWND;
    FViewIndex: Integer;
    FMinimalReplace: Boolean;
    function Call(AMessage: UINT; AWParam: WPARAM = 0; ALParam: LPARAM = 0): LRESULT;
  public
    { AView é a janela do Scintilla da visão principal ou da segunda.
      AMinimalReplace pede ao Scintilla que troque só o trecho que mudou, quando a versão oferece. }
    constructor Create(const AData: TNppData; AView: HWND; AMinimalReplace: Boolean);
    function BufferId: NativeUInt;
    function TextLength: NativeInt;
    function ReadText: TBytes;
    function CodePage: Integer;
    function IsReadOnly: Boolean;
    function FormatOptions: TFormatOptions;
    procedure ReplaceText(const AText: TBytes);
    procedure ApplyLanguage(AFormat: TDocumentFormat);
    function PositionAtPoint(AX, AY: Integer): NativeInt;
    procedure Select(AStart, AEnd: NativeInt);
    procedure MoveCaret(APosition: NativeInt);
  end;

{ O tema do editor na visão AView: cores e fonte do texto, e, se a linguagem do documento da visão é a do formato
  AFormat, também as cores do realce de sintaxe (nome da chave, número, string...). }
function ReadEditorTheme(const AData: TNppData; AView: HWND; AFormat: TDocumentFormat): TPanelTheme;

implementation

type
  TRoleStyles = array[TLabelRole] of Integer;

const
  { Estilo de texto comum nos lexers json e xml (SCE_JSON_DEFAULT e SCE_H_DEFAULT). Na falta de um estilo próprio, os
    papéis usam ele. }
  C_LEXER_DEFAULT_STYLE = 0;
  { Estilo de cada papel de rótulo, na ordem de TLabelRole. JSON: SCE_JSON_DEFAULT, PROPERTYNAME, PROPERTYNAME (não há
    atributo), STRING, NUMBER, KEYWORD e OPERATOR. XML (SCE_H_*): DEFAULT, TAG, ATTRIBUTE e DOUBLESTRING; o resto usa o
    estilo padrão, pois fora das tags o XML não destaca números, palavras-chave nem operadores. }
  C_JSON_ROLE_STYLES: TRoleStyles = (0, 4, 4, 2, 1, 11, 8);
  C_XML_ROLE_STYLES: TRoleStyles = (0, 1, 3, 6, 0, 0, 0);

function ColorOfStyle(AView: HWND; AStyle: Integer): Integer;
begin
  Result := Integer(SendMessageW(AView, SCI_STYLEGETFORE, AStyle, 0)) and $FFFFFF;
end;

function FontNameOfStyle(AView: HWND; AStyle: Integer): string;
var
  LLength: LRESULT;
  LName: TBytes;
begin
  Result := '';
  { Sem destino, SCI_STYLEGETFONT só devolve o tamanho do nome (em bytes UTF-8). }
  LLength := SendMessageW(AView, SCI_STYLEGETFONT, AStyle, 0);
  if LLength > 0 then
  begin
    SetLength(LName, LLength + 1);
    SendMessageW(AView, SCI_STYLEGETFONT, AStyle, LPARAM(@LName[0]));
    Result := TEncoding.UTF8.GetString(LName, 0, LLength);
  end;
end;

{ Verdadeiro quando o documento da visão está na linguagem cujo lexer o ApplyLanguage escolhe para AFormat. Só então os
  números de estilo de C_JSON_ROLE_STYLES e C_XML_ROLE_STYLES valem para o que a visão mostra. }
function ViewUsesLexerOf(const AData: TNppData; AView: HWND; AFormat: TDocumentFormat): Boolean;
var
  LEditor: IDocumentEditor;
  LBuffer: NativeUInt;
  LLanguage: LRESULT;
begin
  Result := False;
  LEditor := TScintillaEditor.Create(AData, AView, False);
  LBuffer := LEditor.BufferId;
  if LBuffer = 0 then
    Exit;
  LLanguage := SendMessageW(AData.NppHandle, NPPM_GETBUFFERLANGTYPE, WPARAM(LBuffer), 0);
  case AFormat of
    dfJson:
      Result := (LLanguage = Ord(L_JSON)) or (LLanguage = Ord(L_JSON5));
    dfXml:
      Result := LLanguage = Ord(L_XML);
  end;
end;

function ReadEditorTheme(const AData: TNppData; AView: HWND; AFormat: TDocumentFormat): TPanelTheme;
var
  LStyles: TRoleStyles;
  LRole: TLabelRole;
  LBase: Integer;
  LForeground: Integer;
  LBackground: Integer;
  LName: string;
begin
  Result := TPanelTheme.Plain;
  Result.Foreground := Integer(SendMessageW(AData.NppHandle, NPPM_GETEDITORDEFAULTFOREGROUNDCOLOR, 0, 0)) and $FFFFFF;
  Result.Background := Integer(SendMessageW(AData.NppHandle, NPPM_GETEDITORDEFAULTBACKGROUNDCOLOR, 0, 0)) and $FFFFFF;
  { Versões que não conhecem as mensagens devolvem 0 nas duas: texto preto sobre preto. }
  if Result.Foreground = Result.Background then
    Exit(TPanelTheme.Plain);
  LBase := STYLE_DEFAULT;
  if (AFormat <> dfUnknown) and ViewUsesLexerOf(AData, AView, AFormat) then
  begin
    { O texto do documento aparece no estilo padrão da linguagem, que o tema pode ter colorido de outra forma que o
      estilo padrão global. }
    LForeground := ColorOfStyle(AView, C_LEXER_DEFAULT_STYLE);
    LBackground := Integer(SendMessageW(AView, SCI_STYLEGETBACK, C_LEXER_DEFAULT_STYLE, 0)) and $FFFFFF;
    if LForeground <> LBackground then
    begin
      LBase := C_LEXER_DEFAULT_STYLE;
      Result.Foreground := LForeground;
      Result.Background := LBackground;
      if AFormat = dfJson then
        LStyles := C_JSON_ROLE_STYLES
      else
        LStyles := C_XML_ROLE_STYLES;
      Result.HasRoleColors := True;
      for LRole := Low(TLabelRole) to High(TLabelRole) do
        Result.RoleColors[LRole] := ColorOfStyle(AView, LStyles[LRole]);
    end;
  end;
  Result.FontSize := SendMessageW(AView, SCI_STYLEGETSIZE, LBase, 0);
  LName := FontNameOfStyle(AView, LBase);
  if (LName = '') and (LBase <> STYLE_DEFAULT) then
    LName := FontNameOfStyle(AView, STYLE_DEFAULT);
  Result.FontName := LName;
end;

constructor TScintillaEditor.Create(const AData: TNppData; AView: HWND; AMinimalReplace: Boolean);
begin
  inherited Create;
  FNpp := AData.NppHandle;
  FView := AView;
  if AView = AData.ScintillaMainHandle then
    FViewIndex := MAIN_VIEW
  else
    FViewIndex := SUB_VIEW;
  FMinimalReplace := AMinimalReplace;
end;

function TScintillaEditor.Call(AMessage: UINT; AWParam: WPARAM; ALParam: LPARAM): LRESULT;
begin
  Result := SendMessageW(FView, AMessage, AWParam, ALParam);
end;

function TScintillaEditor.BufferId: NativeUInt;
var
  LIndex: LRESULT;
begin
  LIndex := SendMessageW(FNpp, NPPM_GETCURRENTDOCINDEX, 0, FViewIndex);
  if LIndex < 0 then
    Result := 0
  else
    Result := NativeUInt(SendMessageW(FNpp, NPPM_GETBUFFERIDFROMPOS, WPARAM(LIndex), FViewIndex));
end;

function TScintillaEditor.TextLength: NativeInt;
begin
  Result := Call(SCI_GETLENGTH);
end;

function TScintillaEditor.ReadText: TBytes;
var
  LLength: NativeInt;
  LSource: Pointer;
begin
  LLength := TextLength;
  SetLength(Result, LLength);
  if LLength > 0 then
  begin
    { O ponteiro vale até a próxima modificação do documento; a cópia acontece antes disso. }
    LSource := Pointer(Call(SCI_GETCHARACTERPOINTER));
    if LSource = nil then
      raise EOutOfMemory.Create('O editor não forneceu o texto do documento.');
    Move(LSource^, Result[0], LLength);
  end;
end;

function TScintillaEditor.CodePage: Integer;
begin
  Result := Call(SCI_GETCODEPAGE);
end;

function TScintillaEditor.IsReadOnly: Boolean;
begin
  Result := Call(SCI_GETREADONLY) <> 0;
end;

function TScintillaEditor.FormatOptions: TFormatOptions;
var
  LWidth: Integer;
begin
  Result := TFormatOptions.Standard;
  Result.UseTabs := Call(SCI_GETUSETABS) <> 0;
  { Largura de indentação 0 significa "igual à largura da tabulação". }
  LWidth := Call(SCI_GETINDENT);
  if LWidth <= 0 then
    LWidth := Call(SCI_GETTABWIDTH);
  if LWidth > 0 then
    Result.IndentWidth := LWidth;
  { SC_EOL_CRLF = 0, SC_EOL_CR = 1, SC_EOL_LF = 2, na mesma ordem de TEolStyle. }
  Result.EolStyle := TEolStyle(Call(SCI_GETEOLMODE));
end;

procedure TScintillaEditor.ReplaceText(const AText: TBytes);
begin
  Call(SCI_BEGINUNDOACTION);
  try
    Call(SCI_TARGETWHOLEDOCUMENT);
    if FMinimalReplace then
      Call(SCI_REPLACETARGETMINIMAL, Length(AText), LPARAM(@AText[0]))
    else
      Call(SCI_REPLACETARGET, Length(AText), LPARAM(@AText[0]));
  finally
    Call(SCI_ENDUNDOACTION);
  end;
end;

procedure TScintillaEditor.ApplyLanguage(AFormat: TDocumentFormat);
var
  LBuffer: NativeUInt;
  LLanguage: TNppLang;
begin
  case AFormat of
    dfJson:
      LLanguage := L_JSON;
    dfXml:
      LLanguage := L_XML;
  else
    Exit;
  end;
  { Pelo identificador do documento, e não pela visão ativa: vale para o documento mesmo que o foco esteja na outra. }
  LBuffer := BufferId;
  if (LBuffer <> 0) and (SendMessageW(FNpp, NPPM_GETBUFFERLANGTYPE, WPARAM(LBuffer), 0) <> Ord(LLanguage)) then
    SendMessageW(FNpp, NPPM_SETBUFFERLANGTYPE, WPARAM(LBuffer), LPARAM(Ord(LLanguage)));
end;

function TScintillaEditor.PositionAtPoint(AX, AY: Integer): NativeInt;
begin
  Result := Call(SCI_POSITIONFROMPOINTCLOSE, WPARAM(AX), LPARAM(AY));
end;

procedure TScintillaEditor.Select(AStart, AEnd: NativeInt);
begin
  { Antes de selecionar, expande o bloco recolhido que contenha o trecho. }
  Call(SCI_ENSUREVISIBLEENFORCEPOLICY, WPARAM(Call(SCI_LINEFROMPOSITION, WPARAM(AStart))));
  Call(SCI_SETSEL, WPARAM(AStart), LPARAM(AEnd));
  Call(SCI_SCROLLCARET);
  Call(SCI_GRABFOCUS);
end;

procedure TScintillaEditor.MoveCaret(APosition: NativeInt);
begin
  { Como um clique comum: o cursor vai para o ponto, sem seleção e sem os cursores extras que houver. }
  Call(SCI_SETEMPTYSELECTION, WPARAM(APosition));
  Call(SCI_GRABFOCUS);
end;

end.
