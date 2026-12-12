## 1. Estrutura do projeto

- [x] 1.1 Criar as pastas da decisão D1 do `design.md`, com `.gitignore` (bin, dcu, arquivos locais da IDE), `LICENSE` (GPL) e `README.md`
- [x] 1.2 Copiar `Include`, `Units/Common`, `Forms/Common` e `LICENSE` do template na tag `api-v5.5.6` para `vendor/delphiplugintemplate/`, sem alterações, e registrar URL, tag e commit em `ORIGIN.md`
- [x] 1.3 Criar `scripts/build.cmd` (rsvars, `dcc64`, namespaces, saída em `bin/`) e `scripts/deploy.cmd` (copia a DLL para `plugins\MyFormatView\`)

## 2. Spike do esqueleto (validar riscos antes do parser)

- [x] 2.1 Criar `MyFormatView.dpr`, `Plugin.DllExports` e `Plugin.Main` com os itens `Formatar` (F8) e `Mostrar árvore`, e compilar a DLL Win64 com `build.cmd`
- [x] 2.2 Instalar no Notepad++ 8.8.1 e confirmar que o plugin carrega, aparece no menu e responde ao F8
- [x] 2.3 Criar o painel vazio docado à esquerda, ligado a `Mostrar árvore`, e testar docar, flutuar, fechar e reabrir sem travamentos
- [x] 2.4 Confirmar que reabrir o Notepad++ com o painel visível o restaura sem executar o comando de formatar
- [x] 2.5 Testar a captura do Alt+Click nas duas visões: Alt+arrasto continua selecionando em coluna e soltar o Alt não ativa o menu. Se falhar, decidir outro atalho e atualizar specs e design

## 3. Núcleo: modelo, detecção e localização

- [x] 3.1 Criar `Core.Nodes` e `Core.Parser` (lista plana de nós com intervalos, resultado e erro com linha e coluna)
- [x] 3.2 Criar o projeto de testes DUnitX e incluí-lo no `build.cmd`
- [x] 3.3 Implementar `Core.Detector` com testes (JSON, XML, vazio, desconhecido, espaços iniciais)
- [x] 3.4 Implementar `Core.Locator` com testes (nó mais interno, indentação, limites, posição fora do documento)

## 4. Núcleo: JSON

- [x] 4.1 Implementar o parser JSON sem recursão, com erros posicionados, e testes de documentos válidos, inválidos e de aninhamento extremo
- [x] 4.2 Implementar a escrita formatada registrando as posições novas, com indentação e fim de linha parametrizados
- [x] 4.3 Testar preservação de literais, escapes, chaves repetidas e acentos, e que formatar duas vezes não muda o resultado

## 5. Núcleo: XML

- [x] 5.1 Implementar o parser XML sem recursão (elementos, atributos, texto, comentários, CDATA, DOCTYPE, instruções de processamento), com erros posicionados e testes
- [x] 5.2 Implementar a escrita formatada registrando posições, respeitando conteúdo misto e `xml:space="preserve"`
- [x] 5.3 Testar preservação das construções, acentos e que formatar duas vezes não muda o resultado

## 6. Formatação no editor (spec `document-formatting`)

- [x] 6.1 Implementar `Plugin.Editor` (ler texto, codificação, somente leitura, indentação, fim de linha, substituir em uma ação de desfazer)
- [x] 6.2 Ligar o F8 ao detector, parser e escritor, com mensagens para formato não reconhecido, documento inválido, somente leitura e codificação não suportada
- [x] 6.3 Capturar exceções em todas as funções chamadas pelo Notepad++
- [x] 6.4 Verificar no Notepad++ os cenários da spec `document-formatting`

## 7. Árvore (spec `structure-tree`)

- [x] 7.1 Implementar `UI.TreePanel` com carga sob demanda, rótulos de JSON e XML e orientação quando vazio
- [x] 7.2 Implementar `Plugin.Session` (nós e texto de referência por BufferID, comparação de conteúdo) com testes
- [x] 7.3 Tratar troca e fechamento de aba, usando o BufferID da própria notificação
- [x] 7.4 Mostrar no cabeçalho do painel a condição de árvore desatualizada e retirá-la quando o texto voltar ao de referência
- [x] 7.5 Verificar no Notepad++ os cenários da spec `structure-tree`

## 8. Navegação (spec `editor-navigation`)

- [x] 8.1 Implementar o duplo clique: expandir bloco recolhido, selecionar o identificador, rolar e focar o editor
- [x] 8.2 Implementar `Plugin.AltClick`: posição clicada, localizar o nó, expandir ancestrais e selecionar sem tirar o foco do editor
- [x] 8.3 Ignorar duplo clique e Alt+Click quando a árvore estiver desatualizada, com teste na `Session`
- [x] 8.4 Verificar no Notepad++ os cenários da spec `editor-navigation`

## 9. Fechamento

- [x] 9.1 Testar com um JSON e um XML de cerca de 10 MB, observando tempo, memória e resposta da árvore
- [x] 9.2 Completar o `README.md` com requisitos, build, instalação, atalhos e licença

## 10. Correções do primeiro uso

- [x] 10.1 F8 com o atalho nativo no lugar: `Plugin.KeyHook` (hook `WH_GETMESSAGE`, só F8 sozinho, só na janela principal habilitada, só enquanto o atalho do comando for F8), com testes das regras e verificação no Notepad++ (atalho nativo presente, foco na árvore, diálogo Localizar, atalho remapeado)
- [x] 10.2 Pôr o documento na linguagem JSON ou XML depois de formatar (`ApplyLanguage` em `IDocumentEditor`), com testes na `Session` e verificação no Notepad++
- [x] 10.3 Aplicar ao painel as cores e a fonte do tema do editor (`UI.Theme`, `ReadEditorTheme`, `ApplyTheme`), com estilo escuro da árvore e reaplicação em `NPPN_WORDSTYLESUPDATED` e `NPPN_DARKMODECHANGED`; verificar tema claro, tema escuro com modo escuro desligado, modo escuro e troca de tema com o painel aberto
- [x] 10.4 Fazer o painel acompanhar o documento ativo (esconder sem árvore, reaparecer com árvore, respeitar o fechamento do usuário) e manter o foco no editor; verificar com cliques reais nas abas e no botão fechar
- [x] 10.5 Atualizar `README.md`, `proposal.md`, `design.md` (D13 a D17) e as specs
