## Context

Motivação e escopo em `proposal.md`; comportamento em `specs/`. O projeto começa vazio.

Ambiente verificado:

- Notepad++ 8.8.1, 64 bits, em `C:\Program Files\Notepad++`.
- Delphi 11 (Studio 22.0). O `dcc64` 35.0 compila DLL Win64 por linha de comando.
- O DUnitX acompanha a instalação.
- F8 **não** está livre: o Notepad++ o usa por padrão em `Focus on Another View`. O `shortcuts.xml` do usuário só lista atalhos alterados, por isso a ausência de F8 ali não prova que a tecla está livre. O plugin assume a tecla com um hook de teclado (ver D13).

Template na tag `api-v5.5.6` (commit `d57f0ca`):

- Oferece `TNppPlugin`, `TNppForm` e `TNppDockingForm` (docagem à esquerda por padrão).
- Os fontes incluem arquivos por caminho relativo (`..\..\Include\`).
- O `BeNotified` base repassa apenas parte das notificações. `SCN_UPDATEUI` e `SCN_MODIFIED` chegam; `NPPN_READY` precisa ser tratado pelo plugin.
- Os fontes usam nomes de unit sem escopo (`Windows`, `SysUtils`), o que exige os namespaces no build.

## Goals / Non-Goals

**Goals:**

- Posições da árvore exatas, em bytes, iguais às do Scintilla.
- Lógica de detecção, parsing, formatação e localização testável fora do Notepad++.
- Nenhum componente a instalar na IDE.
- O painel tem a aparência do tema do editor (cores e fonte), claro ou escuro.

**Non-Goals:**

- Minificar, formatar só a seleção, atualizar a árvore automaticamente.
- JSON com comentários, JSON5 e JSON Lines.
- Validação por DTD ou XSD, busca na árvore, tela de configurações.
- Notepad++ 32 bits e codificações multibyte que não sejam UTF-8.

## Decisions

### D1. Estrutura de pastas

```
MyFormatView/
├── README.md
├── LICENSE                                    GPL v2 ou posterior
├── .gitignore
│
├── src/
│   ├── MyFormatView.dpr                       library: exporta as 6 funções do Notepad++
│   │                                          (sem .dproj: o build é por scripts\build.cmd)
│   │
│   ├── Core/                                  lógica pura: sem Notepad++, sem VCL
│   │   ├── MyFormatView.Core.Nodes.pas        modelo de nós e intervalos
│   │   ├── MyFormatView.Core.Parser.pas       contrato do parser, resultado e erros
│   │   ├── MyFormatView.Core.Detector.pas     JSON, XML ou desconhecido
│   │   ├── MyFormatView.Core.Json.pas         parser e escrita de JSON
│   │   ├── MyFormatView.Core.Xml.pas          parser e escrita de XML
│   │   ├── MyFormatView.Core.Locator.pas      posição no texto -> nó
│   │   ├── MyFormatView.Core.Service.pas      detecta, formata e devolve texto, árvore e erro
│   │   ├── MyFormatView.Core.Labels.pas       texto exibido para cada nó
│   │   └── MyFormatView.Core.Snapshot.pas     árvore + texto de referência de um documento
│   │
│   ├── Plugin/                                integração com Notepad++ e Scintilla
│   │   ├── MyFormatView.Plugin.DllExports.pas    adaptado de DLLExports.pas do template
│   │   ├── MyFormatView.Plugin.Main.pas       menu, notificações, painel que acompanha o documento
│   │   ├── MyFormatView.Plugin.Editor.pas     Scintilla de verdade, atrás de IDocumentEditor; lê o tema
│   │   ├── MyFormatView.Plugin.Session.pas    declara IDocumentEditor; árvore e texto por documento
│   │   ├── MyFormatView.Plugin.AltClick.pas   captura do Alt+Click nas duas visões
│   │   └── MyFormatView.Plugin.KeyHook.pas    F8 mesmo quando o Notepad++ já o usa
│   │
│   └── UI/
│       ├── MyFormatView.UI.Theme.pas          cores e fonte do tema, aritmética de cores (sem VCL)
│       ├── MyFormatView.UI.TreePanel.pas      painel docado
│       └── MyFormatView.UI.TreePanel.dfm
│
├── vendor/
│   └── delphiplugintemplate/                  cópia da tag api-v5.5.6, sem alterações
│       ├── LICENSE
│       ├── ORIGIN.md                          URL, tag e commit de origem
│       └── Source/
│           ├── Include/
│           ├── Units/Common/
│           └── Forms/Common/
│
├── tests/
│   ├── MyFormatView.Tests.dpr                 console DUnitX
│   ├── MyFormatView.Tests.Support.pas         auxiliares dos testes
│   ├── MyFormatView.Tests.Detector.pas
│   ├── MyFormatView.Tests.Json.pas
│   ├── MyFormatView.Tests.Xml.pas
│   ├── MyFormatView.Tests.Locator.pas
│   ├── MyFormatView.Tests.Labels.pas
│   ├── MyFormatView.Tests.Service.pas
│   ├── MyFormatView.Tests.Session.pas         usa um editor falso em memória
│   ├── MyFormatView.Tests.AltClick.pas        o gesto, sem janela
│   ├── MyFormatView.Tests.KeyHook.pas         regras da tecla e do texto do menu, sem janela
│   └── MyFormatView.Tests.Theme.pas           aritmética de cores
│
├── scripts/
│   ├── build.cmd                              compila a DLL e os testes
│   └── deploy.cmd                             copia a DLL para o Notepad++ (administrador)
│
├── bin/                                       saída do build (ignorada pelo git)
└── openspec/
```

Dependências apontam em um só sentido:

```
Plugin ──▶ UI ──▶ Core
  │                ▲
  └────────────────┘            vendor/ é usado por Plugin e UI, nunca por Core
```

A UI não fala com o Scintilla: ela dispara eventos (nó ativado) que o Plugin trata.

### D2. Template copiado em `vendor/`, sem alterações

Preserva o layout `Source/` exigido pelos includes e facilita trocar de tag depois. Só o `DLLExports.pas`, que precisa apontar para a nossa classe, é adaptado em `src/Plugin/`, mantendo o cabeçalho de licença.

Alternativas: a branch `default` exige Notepad++ 8.9.8 ou superior; submódulo git acrescenta um passo e o projeto ainda não é um repositório.

### D3. Parser próprio, operando sobre os bytes do documento

`System.JSON` e MSXML não informam a posição de cada nó e reescrevem literais. O parser lê os bytes do Scintilla, então as posições registradas já são posições do editor, sem conversão. Os caracteres estruturais de JSON e XML são ASCII, o que vale para UTF-8 e ANSI de um byte. Só os rótulos da árvore são decodificados, conforme a codificação do documento.

O parser usa pilha explícita em vez de recursão, para que aninhamento extremo não estoure a pilha do Notepad++.

### D4. Formatar e interpretar de novo o resultado

```
bytes ──▶ parser ──▶ escritor ──▶ bytes formatados ──▶ parser ──▶ nós (posições do texto novo)
```

Os nós ficam em uma lista plana na ordem do documento, cada um com: tipo, pai, intervalo completo, intervalo do identificador e intervalo do valor. O localizador faz busca binária pelo início e sobe pelos pais até achar o intervalo que contém a posição. O duplo clique seleciona o intervalo do identificador.

O plano inicial era registrar as posições novas durante a escrita, em um só passo. A implementação adotou a alternativa: o escritor só produz o texto, e o mesmo parser interpreta o resultado para obter os nós. O escritor fica sem a tarefa de mapear posições (menos chance de erro) e a árvore vem sempre do texto que de fato está no editor. Custo medido com 10 MB: 0,37 s para interpretar, formatar e interpretar de novo (`Core.Service`).

### D5. Regras de escrita

- JSON: literais copiados como estão; objeto e array vazios ficam em uma linha.
- XML: comentários, CDATA, DOCTYPE e instruções de processamento copiados como estão. Elemento com texto misturado a elementos, ou sob `xml:space="preserve"`, tem o conteúdo copiado sem reindentar. Atributos ficam na mesma linha da tag.
- Indentação e fim de linha vêm do editor. A quebra de linha final é mantida se existia.

### D6. Substituição do texto

Substituição do documento inteiro em uma única ação de desfazer. Se o resultado for idêntico ao texto atual, nada é substituído e apenas a árvore é atualizada.

### D7. Desatualização decidida por comparação de conteúdo

Cada documento guarda os bytes produzidos pelo último F8. Antes de navegar, o plugin compara tamanho e conteúdo com o texto atual. Isso cobre digitação, desfazer, recarga do disco e substituição em lote sem depender de interceptar cada caso. `SCN_MODIFIED` apenas marca que vale reavaliar o cabeçalho no próximo `SCN_UPDATEUI`. O título do painel é estreito (cerca de 200 px): ali aparece só a palavra `desatualizada`, e a mensagem completa, com a orientação de pressionar F8, fica em uma faixa no topo do painel.

Alternativa: um sinalizador ligado na primeira modificação. Continuaria marcado depois de desfazer e dependeria de não perder nenhuma notificação. Custo da opção escolhida: memória do tamanho do documento por aba formatada.

### D8. Árvore com `TTreeView` e carga sob demanda

Os filhos são criados ao expandir o nó. Alternativa: VirtualTreeView, descartado por ser dependência externa. A árvore mantém a seleção visível mesmo sem foco, para o Alt+Click.

Só a carga sob demanda não bastou: um array de 76 mil objetos tem 76 mil filhos diretos, e o `TTreeView` levou 27 s para criá-los (o interpretador e a troca do texto levaram menos de 0,5 s). Um nó com mais de 500 filhos passa a mostrar **grupos** `[0 … 499]`, `[500 … 999]`, ..., e cada grupo cria seus até 500 filhos ao ser expandido. O grupo existe só na tela e guarda o índice do primeiro filho que reúne; o duplo clique nele apenas expande. O Alt+Click calcula a posição do nó entre os irmãos para abrir o grupo certo. Com 10 MB: F8 em cerca de 0,5 s para JSON e XML.

### D9. Dois itens de menu, e o painel registrado no segundo

`Formatar` (F8) e `Mostrar árvore`. O Notepad++ restaura um painel que estava visível executando o comando associado a ele. Se fosse o comando de formatar, abrir o editor modificaria o documento. Confirmado no spike: o painel é registrado com o índice do segundo comando (`C_CMD_TREE = 1`) e, ao reabrir o Notepad++ com o painel visível, o documento continua como estava. A restauração só ocorre em sessão normal (não com `-nosession`).

### D10. Alt+Click por subclass das duas janelas do Scintilla

O Scintilla não notifica clique simples. O plugin registra o botão pressionado apenas com Alt (sem Ctrl nem Shift, o que também exclui o AltGr) e age quando o botão sobe sem arrasto. A mensagem sempre segue para o Scintilla, preservando a seleção em coluna. Clique fora do texto é ignorado. O subclass é removido no encerramento.

`SetWindowSubclass` e `DefSubclassProc` de `Winapi.CommCtrl` são encapsuladores preguiçosos que só funcionam depois de `InitComCtl`; numa DLL falham sem aviso. O plugin importa as três funções direto de `comctl32.dll` e usa como callback um método de classe `static`, que enxerga os membros privados do gancho. O construtor levanta `EAltClickHook` se o registro falhar. Verificado no Notepad++ 8.8.1: Alt+Click nas duas visões, Alt+arrasto continua selecionando em coluna, Ctrl+Click continua criando cursores e soltar o Alt não ativa o menu.

### D11. Estado por documento identificado pelo BufferID

A troca de aba usa `NPPN_BUFFERACTIVATED`. No fechamento, o plugin usa o BufferID que vem na própria notificação `NPPN_FILECLOSED`: o método `DoNppnFileClosed` da base obtém o ID do documento ativo, que pode ser outro.

### D12. Fronteiras seguras e padrões de código

Toda função chamada pelo Notepad++ (exports, comandos, procedimento de janela) captura exceções. O código próprio segue o guia Delphi instalado (prefixos `F`, `A`, `L`, `C_`; sem `with`, `Break` ou `Continue`), com a instância do plugin em `class var` em vez de variável global. Identificadores em inglês, como no template; textos da interface em português. O código de `vendor/` não é reformatado.

### D13. F8 assumido pelo plugin com um hook de teclado

O Notepad++ liga F8 a `Focus on Another View` (id 44072). Quando dois comandos têm a mesma tecla, vale o nativo: o `Formatar F8` aparece no menu, mas o F8 do teclado não chega ao plugin. Testado no 8.8.1 portátil: com o atalho nativo no lugar, o F8 do teclado não formatava (só o item de menu).

A primeira versão deixava isso para o usuário (liberar a tecla no Mapeador de atalhos). O usuário informou que o F8 não formatava, então o plugin passou a assumir a tecla. `Plugin.KeyHook` instala um hook `WH_GETMESSAGE` na thread do Notepad++ (em `NPPN_READY`, quando o comando já tem identificador; removido em `NPPN_SHUTDOWN`). Quando um `WM_KEYDOWN` de F8 sai da fila, antes de o Notepad++ consultar a tabela de aceleradores, o hook troca a mensagem por um `WM_COMMAND` do comando `Formatar` para a janela principal, o mesmo que o item de menu envia; assim o comando segue o caminho normal do Notepad++. Repetição automática (tecla segurada) vira `WM_NULL`: o comando roda uma vez.

O hook só age quando:

- a tecla vem sozinha, sem Ctrl, Alt, Shift nem Windows;
- a janela de destino é a principal ou está dentro dela (`IsChild`) e a principal está habilitada. Com uma caixa de mensagem modal a principal fica desabilitada, e diálogos soltos (Localizar, Preferências) não são filhos dela; nesses casos o F8 segue o caminho de sempre;
- o atalho do comando ainda é F8. A cada F8 o hook lê o texto do item de menu (`Formatar<TAB>F8`, que o Notepad++ atualiza quando o usuário muda o atalho) e confere o que vem depois da tabulação. Se o usuário trocar o atalho do `Formatar` no Mapeador de atalhos, o hook deixa de agir e o F8 volta ao Notepad++.

Custo: enquanto o `Formatar` for F8, o `Focus on Another View` não responde ao F8 (continua em `View` e aceita outra tecla no Mapeador). Verificado no 8.8.1, tema claro e modo escuro: F8 formata com o atalho nativo no lugar, com o foco no editor ou na árvore; dentro do diálogo Localizar o F8 não é interceptado; com o `Formatar` remapeado para F9, o F8 não formata e o F9 formata.

Alternativas descartadas: só documentar a liberação da tecla (foi a primeira versão, e o F8 não funcionava para o usuário); escolher outra tecla por padrão (contraria a escolha dele); editar o `shortcuts.xml` do usuário (arquivo do Notepad++, regravado por ele ao fechar). O hook usa `SetWindowsHookEx` com o `HInstance` da DLL e um método de classe `static` como callback, como o D10.

### D14. O foco volta ao editor depois de mostrar ou esconder o painel

Mostrar o painel leva o foco para ele, e Ctrl+Z e a digitação deixavam de chegar ao documento. `ShowPanel` guarda a janela com foco antes e a restaura no fim; vale também para o reaparecimento automático (D17). `HidePanel` devolve o foco ao editor se ele estava dentro do painel.

### D15. A linguagem do documento acompanha o formato

Depois de um F8 bem-sucedido, a sessão pede ao editor `ApplyLanguage(formato)`: JSON vira `L_JSON` e XML vira `L_XML`. O editor usa `NPPM_SETBUFFERLANGTYPE` com o BufferID do documento, e não a linguagem da visão ativa, e só envia se `NPPM_GETBUFFERLANGTYPE` mostrar outra linguagem, para o realce não reiniciar a cada F8. A linguagem não muda quando o F8 termina em erro, formato não reconhecido, documento somente leitura que precisaria mudar ou codificação recusada. A regra fica na `Session`, atrás de `IDocumentEditor`, e é testada com o editor falso. Um arquivo `.txt` com JSON passa a mostrar `JSON file` na barra de status e o realce do JSON; um XML sem declaração `<?xml` (que o Notepad++ não reconhece sozinho) passa a XML.

### D16. O painel segue o tema do editor

A aparência vem do estilo padrão do editor, e não do modo escuro do Notepad++, que só vale para a interface: um tema escuro do Configurador de estilos pode estar ativo com o modo escuro desligado. `Plugin.Editor` lê o texto e o fundo com `NPPM_GETEDITORDEFAULTFOREGROUNDCOLOR` e `NPPM_GETEDITORDEFAULTBACKGROUNDCOLOR`, e a fonte com `SCI_STYLEGETFONT` e `SCI_STYLEGETSIZE` do `STYLE_DEFAULT` da visão ativa (se as duas cores vierem iguais, como numa versão sem essas mensagens, vale o tema simples). O painel recebe um `TPanelTheme` e o aplica: fundo e texto na árvore, no texto de orientação e no painel; fonte herdada por `ParentFont`; linhas entre nós com 45% de mistura do texto no fundo; faixa de aviso com 28% de âmbar misturado ao fundo, legível em tema claro e escuro.

Se o fundo for mais escuro que o texto, a árvore recebe `SetWindowTheme('DarkMode_Explorer')`, o estilo que o Notepad++ usa nas suas listas (barras de rolagem, setas e realce da seleção escuros); no tema claro, o tema padrão do Windows. O tema é aplicado ao criar e a cada vez que o painel é mostrado, e de novo em `NPPN_WORDSTYLESUPDATED` e `NPPN_DARKMODECHANGED`. `SetWindowTheme` é importada direto de `uxtheme.dll`: a de `Winapi.UxTheme` é um ponteiro que só uma inicialização de temas preenche, e numa DLL ficaria vazio (mesmo motivo do D10). A mistura de cores e a luminosidade ficam em `UI.Theme`, sem VCL, e são testadas. Verificado no 8.8.1: tema claro padrão; Obsidian com modo escuro desligado; modo escuro com `DarkModeDefault`; troca de tema pelo Configurador de estilos com o painel aberto (a árvore repinta com as cores do novo tema).

### D17. O painel acompanha o documento ativo

Em `NPPN_BUFFERACTIVATED`, usando o BufferID da notificação:

- documento **sem** árvore: o painel é escondido;
- documento **com** árvore: o painel mostra a árvore dele, reaparecendo se tinha sido escondido pelo plugin;
- se o **usuário** fechou o painel (botão fechar do painel ou item de menu), ele só volta quando o usuário pedir (F8 ou menu). O plugin distingue o fechamento do usuário do seu: o painel dispara `OnHidden` em qualquer fechamento, e o plugin marca `FHidingPanel` enquanto chama `Hide`, de modo que só o fechamento sem a marca conta como do usuário. F8 e o item de menu limpam a marca.

Isso muda o D9 só em um ponto: reabrir o Notepad++ com o painel visível ainda o mostra (o comando de índice 1 é executado), mas na primeira troca para um documento sem árvore ele some. Abrir o painel pelo item de menu em um documento sem árvore mostra a orientação até a próxima troca de aba. Verificado no 8.8.1 com `NPPM_ACTIVATEDOC` e com cliques reais nas abas e no botão fechar do painel.

## Risks / Trade-offs

- [Soltar o Alt pode ativar a barra de menus] → Verificado no 8.8.1: não ativa. Se mudar em outra versão, trocar para Shift+Alt+Click e atualizar a spec.
- [Formulário VCL docado pode entrar em redesenho infinito, risco que o autor do template aponta] → Validar o painel vazio, docado e flutuante, antes de escrever o parser.
- [Parser próprio erra em casos de borda e altera conteúdo] → Testes com amostras variadas, verificando que a segunda formatação não muda nada e que os tokens são preservados.
- [Arquivos grandes consomem várias vezes o seu tamanho em memória] → Carga sob demanda e grupos na árvore (D8). Medido com 10 MB em uma linha: o Notepad++ vai de 162 MB (aberto) para 322 MB (formatado, pico de 438 MB) no JSON, e de 163 MB para 214 MB (pico de 394 MB) no XML.
- [Aninhamento extremo] → Os parsers de JSON e XML recusam mais de 1000 níveis (`C_MAX_DEPTH`) com erro posicionado, sem alterar o texto. No Notepad++, testado com arrays de 3000 e de 100 000 níveis.
- [Codificação] → O plugin lê o `SCI_GETCODEPAGE` do Scintilla: aceita 0 (ANSI de um byte) e 65001 (UTF-8) e recusa o resto com aviso. O Notepad++ converte UCS-2 e os conjuntos de caracteres do menu `Codificação` para UTF-8 dentro do editor, então esses documentos são formatados normalmente. A recusa só ocorre em Windows cuja página ANSI é multibyte (japonês, chinês, coreano), que não pôde ser reproduzido aqui; coberta por teste com editor falso.
- [O hook de teclado vê todas as mensagens da thread do Notepad++] → Ele só mexe em um `WM_KEYDOWN` de F8 sozinho, dentro da janela principal habilitada e com o atalho do comando ainda em F8 (D13); qualquer exceção é capturada e a mensagem segue sem alteração. É desfeito em `NPPN_SHUTDOWN` e no destrutor do plugin.
- [HTML começa com `<` e será tratado como XML] → Falha como XML inválido, sem alterar o texto.
- [Licença GPL herdada do template] → Registrar no `LICENSE` e no `README`.

## Migration Plan

Não há versão anterior. Para instalar: fechar o Notepad++ e executar `scripts/deploy.cmd` como administrador, que copia a DLL para `plugins\MyFormatView\`. Para reverter: apagar essa pasta.

Os testes manuais rodaram em um Notepad++ 8.8.1 portátil (`doLocalConf.xml`), com a DLL copiada à mão. O `deploy.cmd` só teve exercitado o caminho de recusa (terminal sem administrador); a cópia para `Program Files` não foi executada.
