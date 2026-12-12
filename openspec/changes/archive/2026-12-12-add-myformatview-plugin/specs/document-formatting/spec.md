## Purpose

Permite formatar, com uma única tecla, o documento JSON ou XML aberto no Notepad++, sem que o usuário precise informar o formato e sem alterar o conteúdo.

## ADDED Requirements

### Requirement: Formatação acionada por F8
O plugin SHALL formatar o documento ativo inteiro quando o usuário pressionar F8, independentemente de haver texto selecionado. O comando também SHALL estar no menu do plugin (`Formatar`), e o foco MUST permanecer no editor depois da formatação.

#### Scenario: JSON em uma única linha
- **WHEN** o documento ativo contém um JSON válido em uma única linha e o usuário pressiona F8
- **THEN** o documento passa a ter o JSON indentado, com um membro ou item por linha

#### Scenario: XML em uma única linha
- **WHEN** o documento ativo contém um XML bem formado em uma única linha e o usuário pressiona F8
- **THEN** o documento passa a ter o XML indentado conforme o aninhamento dos elementos

#### Scenario: Há texto selecionado
- **WHEN** há um trecho selecionado e o usuário pressiona F8
- **THEN** o documento inteiro é formatado, e não apenas a seleção

#### Scenario: Continuar editando depois do F8
- **WHEN** o usuário pressiona F8 pela primeira vez, o painel abre, e em seguida digita ou pressiona Ctrl+Z
- **THEN** a digitação e o desfazer atuam no documento, sem que o usuário precise clicar no editor

#### Scenario: F8 com o atalho nativo do Notepad++ no lugar
- **WHEN** o comando nativo `Focus on Another View` continua ligado ao F8 e o usuário pressiona F8 no editor
- **THEN** o documento é formatado, sem que o usuário precise liberar a tecla no Mapeador de atalhos

#### Scenario: F8 com o foco na árvore
- **WHEN** o foco está na árvore do painel e o usuário pressiona F8
- **THEN** o documento ativo é formatado

#### Scenario: F8 fora do editor
- **WHEN** o usuário pressiona F8 dentro de uma caixa de diálogo do Notepad++ (por exemplo, Localizar)
- **THEN** o documento não é formatado

#### Scenario: Atalho do plugin trocado pelo usuário
- **WHEN** o usuário troca a tecla do comando `Formatar` no Mapeador de atalhos e pressiona F8
- **THEN** o plugin não formata o documento e o F8 volta a ser tratado pelo Notepad++; a nova tecla formata

### Requirement: Detecção automática do formato
O plugin SHALL determinar o formato pelo conteúdo do documento, a partir do primeiro caractere que não seja espaço em branco: `{` ou `[` indicam JSON e `<` indica XML. A extensão do arquivo e a linguagem selecionada no editor MUST NOT influenciar a detecção.

#### Scenario: JSON em arquivo sem extensão .json
- **WHEN** um arquivo `.txt` começa com `{` e contém JSON válido e o usuário pressiona F8
- **THEN** o documento é formatado como JSON

#### Scenario: XML precedido de linhas em branco
- **WHEN** o documento começa com linhas em branco seguidas de `<?xml` e o usuário pressiona F8
- **THEN** o documento é formatado como XML

#### Scenario: Formato não reconhecido
- **WHEN** o documento está vazio ou começa com outro caractere e o usuário pressiona F8
- **THEN** o plugin informa que o formato não foi reconhecido e o texto permanece inalterado

### Requirement: Linguagem conforme o formato
Depois de formatar com sucesso, o plugin SHALL pôr o documento na linguagem do formato detectado: JSON para JSON e XML para XML, com o realce de sintaxe correspondente. A linguagem MUST NOT mudar quando a formatação não for concluída.

#### Scenario: JSON em arquivo de texto
- **WHEN** um arquivo `.txt` com JSON válido, na linguagem `Normal Text`, é formatado com F8
- **THEN** a linguagem do documento passa a ser JSON

#### Scenario: XML que o Notepad++ não reconhece sozinho
- **WHEN** um documento com XML sem a declaração `<?xml`, na linguagem `Normal Text`, é formatado com F8
- **THEN** a linguagem do documento passa a ser XML

#### Scenario: Documento que já estava formatado
- **WHEN** o usuário pressiona F8 em um JSON já formatado que está em `Normal Text`
- **THEN** a linguagem passa a ser JSON, ainda que o texto não mude

#### Scenario: Formatação não concluída
- **WHEN** o F8 termina por formato não reconhecido, documento inválido, somente leitura ou codificação não suportada
- **THEN** a linguagem do documento continua a mesma

### Requirement: Documentos inválidos não são alterados
O plugin MUST NOT modificar um documento que não possa ser interpretado por completo. Ele SHALL informar a linha e a coluna do primeiro erro encontrado.

#### Scenario: JSON com erro de sintaxe
- **WHEN** o documento contém uma vírgula sobrando antes de `}` e o usuário pressiona F8
- **THEN** o plugin exibe uma mensagem com a linha e a coluna do erro e o texto permanece inalterado

#### Scenario: XML com tag não fechada
- **WHEN** o documento XML tem um elemento sem a tag de fechamento e o usuário pressiona F8
- **THEN** o plugin exibe uma mensagem com a linha e a coluna do erro e o texto permanece inalterado

#### Scenario: Árvore existente após um erro
- **WHEN** o documento já tinha uma árvore, passou a ficar inválido e o usuário pressiona F8
- **THEN** a árvore anterior permanece como estava, marcada como desatualizada

### Requirement: Preservação do conteúdo
A formatação SHALL alterar somente espaços em branco sem significado. Os demais caracteres do documento MUST permanecer iguais e na mesma ordem.

#### Scenario: Literais JSON
- **WHEN** o JSON contém `1.0`, `1e10`, `é` e chaves repetidas
- **THEN** após o F8 esses literais e chaves aparecem exatamente como antes, na mesma ordem

#### Scenario: Construções XML
- **WHEN** o XML contém declaração, DOCTYPE, comentários, seções CDATA, instruções de processamento e atributos com aspas simples ou duplas
- **THEN** após o F8 todos permanecem com o mesmo texto e na mesma ordem

#### Scenario: Conteúdo XML com espaço significativo
- **WHEN** um elemento mistura texto e elementos filhos, ou declara `xml:space="preserve"`
- **THEN** o conteúdo interno desse elemento não é reindentado

#### Scenario: Texto acentuado
- **WHEN** um documento em UTF-8 ou ANSI contém acentos
- **THEN** os acentos permanecem corretos após o F8

#### Scenario: Formatação repetida
- **WHEN** o usuário pressiona F8 em um documento que o plugin acabou de formatar
- **THEN** o texto não muda

### Requirement: Estilo conforme o editor
A formatação SHALL usar a indentação (tabulação ou espaços e sua largura) e o fim de linha configurados no editor para o documento.

#### Scenario: Indentação com quatro espaços
- **WHEN** o editor está configurado para indentar com 4 espaços e o usuário pressiona F8
- **THEN** cada nível é indentado com 4 espaços

#### Scenario: Documento com fim de linha Unix
- **WHEN** o documento usa LF como fim de linha e o usuário pressiona F8
- **THEN** as novas linhas usam LF

### Requirement: Alteração reversível
A formatação SHALL poder ser desfeita com um único comando de desfazer, e MUST NOT marcar o documento como modificado quando o texto não mudar.

#### Scenario: Desfazer
- **WHEN** o usuário pressiona F8 e em seguida Ctrl+Z uma vez
- **THEN** o documento volta ao texto anterior à formatação

#### Scenario: Documento já formatado
- **WHEN** um documento salvo já está no formato que o plugin produziria e o usuário pressiona F8
- **THEN** o documento continua sem alterações pendentes e a árvore é atualizada

### Requirement: Falhas não comprometem o editor
O plugin MUST NOT encerrar o Notepad++ nem corromper o texto quando não conseguir processar um documento. Documentos somente leitura ou em codificação não suportada (diferente de UTF-8 e ANSI de um byte) SHALL ser deixados inalterados, com aviso.

#### Scenario: Aninhamento extremo
- **WHEN** o documento tem milhares de níveis de aninhamento e o usuário pressiona F8
- **THEN** o plugin formata o documento ou informa que não conseguiu, e o Notepad++ continua em execução

#### Scenario: Documento somente leitura
- **WHEN** o documento ativo é somente leitura, precisaria ser alterado e o usuário pressiona F8
- **THEN** o plugin informa que o documento é somente leitura e nada é alterado
