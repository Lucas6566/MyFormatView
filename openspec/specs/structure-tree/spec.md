## Purpose

Mostra, em um painel ao lado do texto, a estrutura de campos do documento JSON ou XML formatado, para que o usuário a percorra sem ler o arquivo inteiro.

## Requirements

### Requirement: Painel docado à esquerda
O plugin SHALL exibir a árvore em um painel docável do Notepad++, posicionado por padrão à esquerda do editor.

#### Scenario: Primeiro F8
- **WHEN** o usuário pressiona F8 em um documento válido pela primeira vez
- **THEN** o painel abre à esquerda do editor com a árvore do documento

#### Scenario: Painel fechado pelo usuário
- **WHEN** o usuário fecha o painel e depois pressiona F8
- **THEN** o painel é exibido novamente com a árvore atualizada

### Requirement: Aparência do tema do editor
O painel SHALL usar as cores de fundo e de texto e a fonte (nome e tamanho) do estilo padrão do tema selecionado no editor, para a árvore, o texto de orientação e a faixa de aviso, e SHALL acompanhar a troca de tema enquanto estiver aberto. Quando a linguagem do documento é a do formato da árvore (JSON ou XML), os trechos de cada nó SHALL ser pintados com as cores que o tema dá, no editor, ao elemento equivalente do realce de sintaxe (JSON: nome da chave, string, número, true/false/null, delimitadores; XML: tag, atributo, valor de atributo, texto); em outra linguagem, a árvore usa a cor de texto do tema. Em tema escuro, as barras de rolagem, as setas e o realce da seleção da árvore MUST ser escuros.

#### Scenario: Tema claro padrão
- **WHEN** o painel é aberto com o tema padrão do Notepad++
- **THEN** a árvore tem o fundo e o texto do editor, e a fonte do editor

#### Scenario: Tema escuro
- **WHEN** o painel é aberto com um tema de fundo escuro, com o modo escuro do Notepad++ ligado ou desligado
- **THEN** a árvore tem o fundo e o texto do tema, sem área branca, e a faixa de aviso e o texto de orientação continuam legíveis

#### Scenario: Cores do realce de sintaxe
- **WHEN** o painel mostra a árvore de um documento JSON em um tema em que, no editor, as chaves são ciano, os números laranja e `true`/`false` verdes
- **THEN** na árvore o nome de cada chave é ciano, os números laranja e `true`/`false` verdes, igual ao editor

#### Scenario: Linguagem do documento trocada
- **WHEN** o usuário muda a linguagem do documento para texto normal depois do F8
- **THEN** a árvore passa a usar uma só cor, a do texto do tema, e volta às cores do realce quando a linguagem volta a ser JSON

#### Scenario: Nó selecionado
- **WHEN** um nó está selecionado
- **THEN** ele é desenhado com o realce de seleção do tema do Windows, e os demais nós seguem com as cores do realce de sintaxe

#### Scenario: Troca de tema com o painel aberto
- **WHEN** o usuário seleciona outro tema no Configurador de estilos
- **THEN** o painel passa a mostrar as cores do novo tema sem ser reaberto

### Requirement: Mostrar ou ocultar sem formatar
O plugin SHALL oferecer um item de menu que mostra ou oculta o painel sem alterar o documento.

#### Scenario: Alternar pelo menu
- **WHEN** o usuário aciona o item de menu para mostrar a árvore
- **THEN** o painel aparece e o texto do documento não é alterado

#### Scenario: Reabrir o Notepad++ com o painel visível
- **WHEN** o Notepad++ foi fechado com o painel visível e é aberto novamente
- **THEN** o painel reaparece e nenhum documento é formatado ou modificado

#### Scenario: Painel aberto pelo menu em documento sem árvore
- **WHEN** o usuário aciona o item de menu em um documento no qual não pressionou F8
- **THEN** o painel aparece vazio, com a orientação de pressionar F8, até o usuário mudar de documento

### Requirement: Conteúdo da árvore JSON
Para JSON, a árvore SHALL conter todas as chaves em qualquer profundidade, inclusive as de objetos dentro de arrays, e os itens de array identificados pelo índice. Valores simples SHALL ser exibidos ao lado do nome.

#### Scenario: Array de objetos
- **WHEN** o documento é `{"itens":[{"id":1},{"id":2}]}`
- **THEN** a árvore mostra `itens`, abaixo dele `[0]` e `[1]`, e abaixo de cada um a chave `id` com seu valor

#### Scenario: Array de valores simples
- **WHEN** o documento é `{"tags":["a","b"]}`
- **THEN** a árvore mostra `tags` com os itens `[0]` e `[1]` e seus valores

### Requirement: Conteúdo da árvore XML
Para XML, a árvore SHALL conter os elementos conforme o aninhamento e os atributos de cada elemento como nós filhos distinguíveis dos elementos. O texto de um elemento sem elementos filhos SHALL ser exibido ao lado do nome. Comentários e instruções de processamento não aparecem na árvore.

#### Scenario: Elemento com atributo e texto
- **WHEN** o documento é `<cliente codigo="7"><nome>Ana</nome></cliente>`
- **THEN** a árvore mostra `cliente`, abaixo dele o atributo `@codigo` com valor `7` e o elemento `nome` com o texto `Ana`

### Requirement: Nós com muitos filhos
Um nó com mais de 500 filhos SHALL mostrar os filhos em grupos de 500, rotulados com a posição do primeiro e do último (`[0 … 499]`), e cada grupo SHALL criar seus filhos somente ao ser expandido. A formatação e a abertura da árvore de um documento de cerca de 10 MB MUST NOT deixar o Notepad++ sem resposta por mais de alguns segundos.

#### Scenario: Array com milhares de itens
- **WHEN** o documento é um array com 76 mil objetos e o usuário pressiona F8
- **THEN** a raiz mostra cerca de 150 grupos, e expandir um grupo mostra seus itens

#### Scenario: Ctrl+Click ou Alt+Click em um item de um grupo
- **WHEN** o usuário faz Ctrl+Click ou Alt+Click sobre um valor dentro de um item que está em um grupo
- **THEN** o grupo é expandido e o nó fica selecionado e visível

#### Scenario: Duplo clique em um grupo
- **WHEN** o usuário dá duplo clique em um grupo
- **THEN** o grupo é expandido ou recolhido e o editor não se move

### Requirement: Atualização somente por F8
O conteúdo da árvore SHALL mudar somente quando o usuário pressionar F8 no documento.

#### Scenario: Edição após o F8
- **WHEN** o usuário acrescenta um campo ao texto depois do F8
- **THEN** a árvore continua igual

#### Scenario: Novo F8
- **WHEN** o usuário pressiona F8 após editar o documento e ele continua válido
- **THEN** a árvore é reconstruída com o conteúdo atual

### Requirement: Indicação de árvore desatualizada
A árvore SHALL ser considerada desatualizada quando o texto do documento diferir do texto produzido pelo último F8, e o painel SHALL indicar essa condição no cabeçalho.

#### Scenario: Texto alterado
- **WHEN** o usuário edita o documento depois do F8
- **THEN** o cabeçalho do painel traz a palavra "desatualizada" e uma faixa no topo do painel informa que a árvore está desatualizada e que F8 a atualiza

#### Scenario: Alteração desfeita
- **WHEN** o usuário desfaz as edições até o texto voltar ao do último F8
- **THEN** a indicação de desatualizada desaparece

### Requirement: Árvore por documento
Cada documento aberto SHALL ter sua própria árvore, e o painel SHALL acompanhar o documento ativo: mostrar a árvore dele quando existir e ser fechado quando não existir. Um painel que o próprio usuário fechou MUST NOT reaparecer por troca de documento.

#### Scenario: Troca de aba
- **WHEN** o usuário formata o documento A, formata o documento B e volta para A
- **THEN** o painel mostra a árvore de A

#### Scenario: Documento sem árvore
- **WHEN** o usuário formata o documento A, com o painel aberto, e ativa um documento no qual ainda não pressionou F8
- **THEN** o painel é fechado

#### Scenario: Volta a um documento com árvore
- **WHEN** o painel foi fechado por uma troca para um documento sem árvore e o usuário volta ao documento A, que tem árvore
- **THEN** o painel reaparece com a árvore de A, e o foco continua no editor

#### Scenario: Painel fechado pelo usuário
- **WHEN** o usuário fecha o painel pelo botão de fechar ou pelo item de menu e depois troca para um documento que tem árvore
- **THEN** o painel continua fechado até o usuário pressionar F8 ou acionar o item de menu

#### Scenario: Documento fechado
- **WHEN** o usuário fecha um documento que não é o ativo
- **THEN** a árvore desse documento é descartada e a do documento ativo permanece
