## Purpose

Liga a árvore de estrutura ao texto nos dois sentidos, para localizar um campo no arquivo a partir da árvore e o nó da árvore a partir do arquivo.

## Requirements

### Requirement: Duplo clique localiza o campo no texto
Ao dar duplo clique em um nó da árvore atualizada, o plugin SHALL rolar o editor até o campo, selecionar o seu identificador e levar o foco ao editor.

#### Scenario: Chave JSON
- **WHEN** o usuário dá duplo clique no nó de uma chave
- **THEN** o nome dessa chave fica selecionado e visível no editor

#### Scenario: Item de array
- **WHEN** o usuário dá duplo clique no nó `[1]`
- **THEN** o valor do segundo item é selecionado, ou o caractere de abertura quando o item é um objeto ou array

#### Scenario: Elemento ou atributo XML
- **WHEN** o usuário dá duplo clique no nó de um elemento ou de um atributo
- **THEN** o nome do elemento ou do atributo fica selecionado e visível

#### Scenario: Campos com o mesmo nome
- **WHEN** vários campos têm o mesmo nome e o usuário dá duplo clique em um deles na árvore
- **THEN** o editor vai exatamente à ocorrência correspondente àquele nó

#### Scenario: Trecho recolhido
- **WHEN** o campo está dentro de um bloco recolhido no editor
- **THEN** o bloco é expandido e o campo fica visível

### Requirement: Ctrl+Click localiza o nó na árvore
Ao clicar com o botão esquerdo segurando apenas Ctrl (sem Alt nem Shift) sobre o texto de um documento com árvore atualizada e painel visível, o plugin SHALL selecionar na árvore o nó mais interno que contém a posição clicada, expandindo os ancestrais, e SHALL tratar o clique no lugar do editor: o cursor vai para o ponto clicado, sem seleção nem cursores extras, e o foco fica no editor. O editor MUST NOT receber esse clique, para que ele não acrescente um cursor (edição em vários pontos).

#### Scenario: Clique em um valor
- **WHEN** o usuário faz Ctrl+Click sobre o valor de uma chave aninhada
- **THEN** o nó dessa chave fica selecionado e visível na árvore, o cursor fica no ponto clicado e o documento continua com um único cursor

#### Scenario: Clique na outra visão do editor
- **WHEN** o editor está dividido em duas visões e o usuário faz Ctrl+Click na segunda
- **THEN** o nó correspondente ao documento daquela visão é selecionado

#### Scenario: Clique em área sem texto
- **WHEN** o usuário faz Ctrl+Click em uma área vazia, fora do texto, ou na margem
- **THEN** a seleção da árvore não muda e o editor trata o clique como sempre

#### Scenario: Painel oculto
- **WHEN** o painel está oculto e o usuário faz Ctrl+Click no texto
- **THEN** o painel continua oculto e o editor trata o clique como sempre

#### Scenario: Cliques rápidos em sequência
- **WHEN** o usuário faz dois Ctrl+Click em sequência rápida sobre o texto
- **THEN** o segundo também localiza o nó e nenhum deles cria cursor extra

### Requirement: Alt+Click localiza o nó na árvore
Ao clicar com o botão esquerdo segurando Alt sobre o texto de um documento com árvore atualizada e painel visível, o plugin SHALL selecionar na árvore o nó mais interno que contém a posição clicada, expandindo os ancestrais. O foco MUST permanecer no editor. O clique segue para o editor, que o trata como sempre.

#### Scenario: Clique em um valor
- **WHEN** o usuário faz Alt+Click sobre o valor de uma chave aninhada
- **THEN** o nó dessa chave fica selecionado e visível na árvore

#### Scenario: Clique em área sem texto
- **WHEN** o usuário faz Alt+Click em uma área vazia, fora do texto
- **THEN** a seleção da árvore não muda

#### Scenario: Painel oculto
- **WHEN** o painel está oculto e o usuário faz Alt+Click no texto
- **THEN** o painel continua oculto e nada mais acontece além do comportamento normal do editor

### Requirement: Gestos do editor preservados
O plugin MUST NOT alterar o comportamento dos demais gestos de mouse do Notepad++.

#### Scenario: Seleção em coluna
- **WHEN** o usuário arrasta o mouse segurando Alt
- **THEN** o editor faz a seleção em coluna e a árvore não muda

#### Scenario: Múltiplos cursores sem árvore a localizar
- **WHEN** o usuário faz Ctrl+Click no texto com o painel oculto, com a árvore desatualizada, fora do texto ou em um documento sem árvore
- **THEN** o editor se comporta como sem o plugin (acrescenta um cursor) e a árvore não muda

#### Scenario: Ctrl com outras teclas
- **WHEN** o usuário faz Ctrl+Shift+Click, Ctrl+Alt+Click (AltGr) ou Ctrl+arrasto
- **THEN** o editor se comporta como sem o plugin e a árvore não muda

### Requirement: Árvore desatualizada não navega
Enquanto a árvore estiver desatualizada, o duplo clique, o Ctrl+Click e o Alt+Click MUST NOT mudar o nó selecionado pela navegação; o duplo clique MUST NOT mover o cursor, alterar a seleção do editor nem rolar o texto, e o Ctrl+Click e o Alt+Click ficam com o comportamento normal do editor.

#### Scenario: Duplo clique após editar
- **WHEN** o usuário edita o documento depois do F8 e dá duplo clique em um nó
- **THEN** o cursor, a seleção e a rolagem do editor permanecem como estavam, sem mensagem

#### Scenario: Alt+Click e Ctrl+Click após editar
- **WHEN** o usuário edita o documento depois do F8 e faz Alt+Click ou Ctrl+Click no texto
- **THEN** a seleção da árvore não muda e o editor trata o clique como sempre

#### Scenario: Navegação restabelecida
- **WHEN** o usuário pressiona F8 em um documento desatualizado e ele é válido
- **THEN** o duplo clique, o Ctrl+Click e o Alt+Click voltam a funcionar
