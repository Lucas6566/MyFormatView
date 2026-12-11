## Why

Trabalhar com JSON e XML no Notepad++ hoje pede ferramentas diferentes: o plugin JsonTools cobre só JSON, e editores como o Firstobject XML Editor são programas à parte. Queremos um único plugin que, com uma tecla, reconheça o formato, formate o arquivo e ofereça uma árvore ligada ao texto nos dois sentidos.

## What Changes

- Novo plugin `MyFormatView.dll` (Delphi 11, Win64) para Notepad++ 8.8.1, construído sobre o [delphiplugintemplate](https://github.com/rdipardo/delphiplugintemplate) fixado na tag `api-v5.5.6`.
- **F8** reconhece pelo conteúdo se o documento é JSON ou XML e formata o arquivo inteiro. O plugin assume o F8 mesmo com o atalho nativo `Focus on Another View` ligado a ele.
- Depois de formatar, a linguagem do documento passa a ser JSON ou XML, conforme o formato.
- Painel docado à esquerda com a árvore da estrutura: chaves JSON (inclusive dentro de arrays) e elementos e atributos XML.
- O painel usa as cores e a fonte do tema do editor, claro ou escuro.
- O painel acompanha o documento ativo: some ao ir para um documento sem árvore e volta ao retornar a um que tem.
- **Duplo clique** em um nó da árvore localiza o campo no texto.
- **Alt+Click** no texto localiza o nó correspondente na árvore.
- A árvore só é atualizada pelo F8. Se o texto mudou desde o último F8, o duplo clique e o Alt+Click não fazem nada.
- Item de menu para mostrar ou ocultar a árvore sem formatar o documento.

## Capabilities

### New Capabilities

- `document-formatting`: acionamento por F8, detecção de formato, formatação de JSON e XML preservando o conteúdo, e tratamento de documentos inválidos.
- `structure-tree`: painel docado à esquerda, conteúdo da árvore, atualização somente por F8 e árvore por documento aberto.
- `editor-navigation`: navegação árvore → texto (duplo clique), texto → árvore (Alt+Click) e comportamento com a árvore desatualizada.

### Modified Capabilities

Nenhuma. O projeto ainda não tem specs.

## Impact

- **Código:** projeto novo. Não existe código anterior.
- **Dependências:** cópia do template dentro do repositório (`vendor/`). Nenhum componente de terceiros a instalar na IDE.
- **Licença:** o template é GPL v2 ou posterior, portanto o plugin também fica sob GPL se for distribuído.
- **Ambiente:** a instalação copia a DLL para `C:\Program Files\Notepad++\plugins\MyFormatView\`, o que exige privilégio de administrador e Notepad++ fechado.
- **Notepad++:** o plugin passa a usar a tecla F8, o Alt+Click no editor, a linguagem do documento formatado e a fila de mensagens da janela principal (hook de teclado, ver D13 em `design.md`). O F8 já é o atalho nativo de `Focus on Another View`; enquanto o `Formatar` for F8, o plugin responde primeiro e esse comando nativo não responde ao F8 (continua no menu e aceita outra tecla). Se o usuário trocar o atalho do `Formatar`, o F8 volta a ser do Notepad++.
