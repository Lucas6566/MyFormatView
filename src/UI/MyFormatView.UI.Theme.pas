unit MyFormatView.UI.Theme;

{ As cores e a fonte do tema do editor, e a aritmética de cores que o painel usa para derivar as demais. Não conhece
  o Notepad++: quem lê o tema do editor entrega um TPanelTheme pronto. Cores são COLORREF ($00BBGGRR). }

interface

uses
  MyFormatView.Core.Labels;

type
  TPanelTheme = record
    Background: Integer;
    Foreground: Integer;
    { Vazio ou tamanho 0: o painel mantém a fonte que já tem. O tamanho é em pontos. }
    FontName: string;
    FontSize: Integer;
    { Verdadeiro quando RoleColors traz as cores do realce de sintaxe do editor para o formato do documento. Sem
      elas, todo o texto da árvore usa Foreground. }
    HasRoleColors: Boolean;
    RoleColors: array[TLabelRole] of Integer;
    { Texto preto sobre fundo branco e sem fonte própria: o que vale quando o tema não pôde ser lido. }
    class function Plain: TPanelTheme; static;
    { Fundo escuro: o texto do tema é mais claro que o fundo. }
    function IsDark: Boolean;
    { A cor do texto de um trecho de rótulo com o papel indicado. }
    function ColorOf(ARole: TLabelRole): Integer;
  end;

  TColorMath = record
    { Brilho percebido, de 0 (preto) a 255 (branco). }
    class function Luminance(AColor: Integer): Integer; static;
    { APercent por cento de ATo misturados em AFrom (0 devolve AFrom, 100 devolve ATo). }
    class function Blend(AFrom, ATo, APercent: Integer): Integer; static;
  end;

implementation

const
  C_WHITE = $00FFFFFF;
  C_BLACK = $00000000;

function RedOf(AColor: Integer): Integer;
begin
  Result := AColor and $FF;
end;

function GreenOf(AColor: Integer): Integer;
begin
  Result := (AColor shr 8) and $FF;
end;

function BlueOf(AColor: Integer): Integer;
begin
  Result := (AColor shr 16) and $FF;
end;

function Mix(AFrom, ATo, APercent: Integer): Integer;
begin
  Result := AFrom + (ATo - AFrom) * APercent div 100;
end;

{ TPanelTheme }

class function TPanelTheme.Plain: TPanelTheme;
begin
  Result := Default(TPanelTheme);
  Result.Background := C_WHITE;
  Result.Foreground := C_BLACK;
end;

function TPanelTheme.IsDark: Boolean;
begin
  Result := TColorMath.Luminance(Background) < TColorMath.Luminance(Foreground);
end;

function TPanelTheme.ColorOf(ARole: TLabelRole): Integer;
begin
  if HasRoleColors then
    Result := RoleColors[ARole]
  else
    Result := Foreground;
end;

{ TColorMath }

class function TColorMath.Luminance(AColor: Integer): Integer;
begin
  Result := (RedOf(AColor) * 299 + GreenOf(AColor) * 587 + BlueOf(AColor) * 114) div 1000;
end;

class function TColorMath.Blend(AFrom, ATo, APercent: Integer): Integer;
begin
  if APercent < 0 then
    APercent := 0;
  if APercent > 100 then
    APercent := 100;
  Result := Mix(RedOf(AFrom), RedOf(ATo), APercent) or (Mix(GreenOf(AFrom), GreenOf(ATo), APercent) shl 8) or
    (Mix(BlueOf(AFrom), BlueOf(ATo), APercent) shl 16);
end;

end.
