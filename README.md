# MyFormatView

Plugin para Notepad++ (Delphi 11, Win64) que formata JSON e XML com uma tecla e mostra a estrutura do documento em uma árvore à esquerda, ligada ao texto nos dois sentidos.

## O que faz

- **Formatar (F8):** reconhece pelo conteúdo se o documento é JSON ou XML e formata o arquivo inteiro, mesmo que haja um trecho selecionado. A extensão do arquivo e a linguagem escolhida no editor não contam. Só espaços sem significado mudam; literais, chaves repetidas, comentários, CDATA, DOCTYPE e acentos ficam como estavam. A indentação (tabulação ou espaços e a largura) e o fim de linha são os do editor. Um único Ctrl+Z desfaz a formatação.
- **Linguagem do documento:** depois de formatar, o Notepad++ passa a tratar o documento como JSON ou XML (realce de sintaxe e barra de status), mesmo em um arquivo `.txt` ou sem nome. Se a formatação não for concluída, a linguagem não muda.
- **Árvore de estrutura:** painel docado à esquerda. Para JSON mostra todas as chaves em qualquer profundidade, inclusive dentro de arrays (`[0]`, `[1]`...). Para XML mostra os elementos e os atributos (`@codigo`). Valores simples aparecem ao lado do nome. O painel usa o fundo, a fonte e as cores do tema do editor, claro ou escuro, e acompanha a troca de tema. Os trechos de cada linha levam as mesmas cores do realce de sintaxe do tema: em JSON, o nome da chave, o número, a string, `true`/`false`/`null` e os colchetes e chaves; em XML, a tag, o atributo e o valor do atributo. Se a linguagem do documento deixar de ser JSON ou XML (menu Linguagem), a árvore passa a usar uma cor só até ela voltar.
- **Duplo clique** em um nó da árvore seleciona o campo no texto, expande o bloco recolhido que o contém e leva o foco ao editor. Campos com o mesmo nome vão para a ocorrência certa.
- **Ctrl+Click** no texto seleciona na árvore o nó mais interno daquela posição, expandindo os ancestrais. O cursor vai para o ponto clicado e o foco fica no editor. Quando o plugin localiza o nó, o Notepad++ não recebe o clique, então não nasce um cursor extra (edição em vários pontos). Funciona nas duas visões do editor. Nos demais casos (painel oculto, árvore desatualizada, clique fora do texto ou na margem) o Ctrl+Click é o de sempre.
- **Alt+Click** faz o mesmo, mas o clique segue para o editor (o cursor também vai para o ponto). Alt+arrasto (seleção em coluna) continua como sempre.
- **Documentos inválidos** não são alterados: o plugin informa a linha e a coluna do primeiro erro. A árvore anterior, se havia, continua na tela, marcada como desatualizada.

### A árvore só muda no F8

Se você editar o texto depois do F8, a árvore **não** acompanha: o painel mostra a palavra "desatualizada" no título e uma faixa amarela no topo. Enquanto ela estiver assim, duplo clique, Ctrl+Click e Alt+Click não fazem nada (o Ctrl+Click volta a ser o do editor), porque as posições da árvore já não valem. Desfazer as edições até o texto voltar ao do último F8 tira o aviso; um novo F8 reconstrói a árvore. Cada documento aberto tem a sua árvore, e o painel acompanha o documento ativo: ao ir para uma aba que ainda não foi formatada, o painel é fechado; ao voltar a uma aba que tem árvore, ele reaparece. Se você fechar o painel (botão fechar ou menu), ele só volta com F8 ou com `Plugins > MyFormatView > Mostrar árvore`.

### Arquivos grandes

Um nó com mais de 500 filhos mostra grupos `[0 … 499]`, `[500 … 999]`... que criam seus itens ao serem expandidos. Com um JSON de 10 MB em uma linha (76 mil objetos), o F8 leva cerca de 0,5 s; o Notepad++ passa de 162 MB para uns 320 MB de memória (pico de 440 MB).

### Limites

- JSON ou XML com mais de 1000 níveis de aninhamento é recusado com mensagem; o texto não é alterado.
- Documentos somente leitura que precisariam mudar são deixados como estão, com aviso.
- O plugin aceita o editor em UTF-8 ou ANSI de um byte. O Notepad++ converte UCS-2 e os conjuntos de caracteres do menu Codificação para UTF-8 dentro do editor, então esses documentos também são formatados.
- JSON com comentários, JSON5, JSON Lines e validação por DTD/XSD não são suportados. HTML começa com `<` e será lido como XML (falha como XML inválido, sem alterar o texto).

## Requisitos

- Notepad++ **8.8.1, 64 bits** (a API do plugin é a da tag `api-v5.5.6` do template).
- Para compilar: Delphi 11 (RAD Studio 22.0), com `dcc64` e `rsvars.bat`. Não há componente de terceiros para instalar na IDE.

## F8

O Notepad++ já liga o F8 a **Focus on Another View**, e nesses casos o comando dele costuma vencer o de um plugin. O MyFormatView assume o F8: enquanto o atalho do `Formatar` for F8, apertar a tecla no editor (ou na árvore) formata o documento, sem nenhuma configuração. Isso é feito com um hook de teclado que troca o F8 pelo comando `Formatar` antes de o Notepad++ procurar o atalho. O F8 não é interceptado dentro de caixas de diálogo (Localizar, Preferências...) nem com Ctrl, Alt, Shift ou Windows.

- O `Focus on Another View` continua no menu `View` e deixa de responder ao F8. Se você usa esse comando, dê outra tecla a ele em `Settings > Shortcut Mapper` (`Configurações > Mapeador de atalhos`), aba **Main menu**.
- Para usar outra tecla no formatador, troque o atalho de `Formatar` na aba **Plugin commands** do mesmo Mapeador. A partir daí o F8 volta a ser do Notepad++ e a tecla nova formata.
- `Mostrar árvore` (menu `Plugins > MyFormatView`) mostra ou oculta o painel sem alterar o documento.

## Build

```
scripts\build.cmd            compila a DLL e roda os testes
scripts\build.cmd plugin     só a DLL  -> bin\MyFormatView.dll
scripts\build.cmd tests      só os testes
```

O log fica em `bin\build_log.txt`. A suíte tem 231 testes DUnitX da lógica pura (detecção, JSON, XML, localizador, rótulos e os papéis dos seus trechos, sessão por documento, linguagem, o gesto do Alt+Click, o filtro do Ctrl+Click, as regras da tecla F8 e as cores do tema).

## Instalação

### Requisitos para instalar

- Notepad++ **8.8.1, 64 bits**.
- A DLL `bin\MyFormatView.dll` (gerada com `scripts\build.cmd plugin` ou recuperada do repositório).
- Permissão de administrador, apenas para o script automático.

### Opção 1: script automático (recomendada)

1. Feche o Notepad++ por completo. O script recusa a instalação se ele estiver aberto.
2. Abra o **Prompt de Comando** como administrador: tecle `Win`, digite `cmd`, clique com o botão direito em **Prompt de Comando** e escolha **Executar como administrador**.
3. Vá até a pasta do projeto e execute o script:
   ```
   cd "C:\Caminho\Para\MyFormatView"
   scripts\deploy.cmd
   ```
4. Quando aparecer `Instalado em C:\Program Files\Notepad++\plugins\MyFormatView`, a instalação terminou.

O script copia `bin\MyFormatView.dll` para `C:\Program Files\Notepad++\plugins\MyFormatView\MyFormatView.dll`.

### Opção 2: cópia manual

Use esta opção se o Notepad++ estiver em outra pasta, se for uma instalação portátil, ou se você não quiser usar o terminal como administrador.

1. Feche o Notepad++.
2. Localize a pasta `plugins` da instalação. Na instalação comum é `C:\Program Files\Notepad++\plugins`. Em uma instalação portátil, é a pasta `plugins` ao lado de `notepad++.exe`.
3. Crie uma pasta chamada `MyFormatView` dentro de `plugins`.
4. Copie `bin\MyFormatView.dll` para dentro dela. O caminho final deve ser `...\Notepad++\plugins\MyFormatView\MyFormatView.dll`.

Na instalação comum, copiar para `Program Files` exige permissão de administrador.

### Verificar a instalação

1. Abra o Notepad++.
2. Confira se existe o menu **Plugins > MyFormatView**, com `Formatar` e `Mostrar árvore`.
3. Abra um arquivo JSON ou XML e tecle **F8**. O documento deve ser formatado e a árvore deve aparecer à esquerda.

### Desinstalar

1. Feche o Notepad++.
2. Apague a pasta `plugins\MyFormatView`.

### Problemas comuns

- **`ERRO: abra o terminal como Administrador`**: abra o terminal com **Executar como administrador** e rode o script de novo.
- **`ERRO: feche o Notepad++ antes de instalar`**: feche todas as janelas do Notepad++ (confira também no Gerenciador de Tarefas) e rode o script de novo.
- **`ERRO: ... nao existe. Rode scripts\build.cmd plugin antes`**: a DLL não está em `bin`. Gere-a com `scripts\build.cmd plugin` ou recupere-a do repositório.
- **O menu MyFormatView não aparece**: confira se o Notepad++ é de 64 bits e na versão 8.8.1, e se o arquivo está em `plugins\MyFormatView\MyFormatView.dll`, e não em outra subpasta.
- **O F8 abre outra função do Notepad++**: veja a seção "F8" acima.

## Estrutura

```
src/       código do plugin (Core = lógica pura, Plugin = Notepad++/Scintilla/teclado, UI = painel e tema)
vendor/    cópia do template rdipardo/delphiplugintemplate, tag api-v5.5.6 (ver ORIGIN.md)
tests/     testes DUnitX da lógica pura
scripts/   build.cmd e deploy.cmd
bin/       saída do build (versionada, inclusive a DLL instalável)
openspec/  proposta, decisões de projeto e especificações
```

O comportamento esperado e as decisões de projeto estão em `openspec/changes/add-myformatview-plugin/`.

## Licença

GNU GPL v2 ou posterior, herdada do template. Ver `LICENSE`.
