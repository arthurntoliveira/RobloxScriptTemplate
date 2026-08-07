# 🚀 Roblox Script Template (DSMN-Studios)

Bem-vindo ao template padrão oficial para projetos e jogos no Roblox da **DSMN-Studios**. Este repositório fornece uma base sólida, moderna e escalável, utilizando as ferramentas mais avançadas da comunidade do Roblox.

A adoção desta estrutura garante que o código permaneça sustentável a longo prazo, seja tipado e validado, evite vazamentos de memória (memory leaks) e possua as bibliotecas certas para resolver os problemas mais comuns no ecossistema da engine.

---

## 🛠️ Ferramentas da Toolchain (Gerenciadas pelo Rokit)

Nós abandonamos a instalação manual de ferramentas em prol do **Rokit**, o que garante que qualquer desenvolvedor no projeto estará rodando exatamente a mesma versão de cada CLI. As ferramentas estão declaradas no `rokit.toml`:

### 1. Rojo (`rojo-rbx/rojo`)
O **Rojo** é a peça central do fluxo de trabalho. Ele nos liberta de programar dentro do Roblox Studio, permitindo que usemos o VSCode (com Git, Copilot, etc) e sincronizando todos os scripts, pastas e configurações diretamente para dentro do DataModel do jogo em tempo real.
- **Arquivo de Configuração:** `default.project.json` (dita para onde cada arquivo local vai no Studio).

### 2. Wally (`UpliftGames/wally`)
Desenvolvido pelos criadores do *Adopt Me*, o **Wally** é o nosso gerenciador de pacotes. Assim como o NPM para JavaScript ou o Cargo para Rust, o Wally permite instalar bibliotecas da comunidade versionadas semanticamente através do arquivo `wally.toml`, sem a necessidade de baixar arquivos `.rbxm` e arrastá-los manualmente para o projeto.

### 3. Wally Package Types (`JohnnyMorganz/wally-package-types`)
Os pacotes instalados via Wally vêm puros, o que quebra a integração com o intellisense/autocompletar do Luau. Essa ferramenta injeta arquivos de declaração de tipos (`.d.luau`) nas bibliotecas, habilitando 100% de inferência e type-checking no VSCode.

### 4. Selene (`Kampfkarren/selene`)
Um Linter hiper rápido escrito em Rust. Ele lê nossos arquivos Luau enquanto programamos e aponta más práticas (como uso de variáveis globais não intencionais, sombras de variáveis, etc), impedindo que códigos errados sequer sejam testados.
- **Arquivo de Configuração:** `selene.toml`.

### 5. StyLua (`JohnnyMorganz/StyLua`)
Ferramenta opinativa de formatação de código. Garante que todo o time siga rigorosamente o mesmo estilo de indentação, uso de aspas e espaçamento, evitando conflitos de Git causados apenas por estilos de escrita diferentes.
- **Arquivo de Configuração:** `.stylua.toml`.

---

## 📦 Bibliotecas Instaladas (Ecossistema Wally)

O template já vem com um canivete suíço de soluções para o desenvolvimento diário.

### Compartilhadas (Utilizadas em Client e Server)
Estas ficam na pasta `Packages` e são sincronizadas para `ReplicatedStorage`.

*   **[Promise](https://eryn.io/roblox-lua-promise/):**
    O Roblox Lua é síncrono, mas jogos requerem chamadas assíncronas (ex: `GetAsync`, requisições HTTP, animações). O Promise encapsula valores que serão resolvidos no futuro.
    *Por que usar?* Para evitar o clássico "Callback Hell" e ter controle nativo sobre erros via `.catch()`.

*   **[Trove](https://sleitnick.github.io/RbxUtil/api/Trove/):**
    Uma evolução do clássico *Maid*. O Trove anexa *Instances* físicas (como Parts e UIs), Conexões (como `RunService.RenderStepped`) e até mesmos outros objetos do código e, com uma única chamada `:Clean()`, destrói tudo corretamente, impedindo **vazamentos de memória (Memory Leaks)**. Essencial para criar Componentes que são criados e destruídos a todo momento.

*   **[Signal](https://sleitnick.github.io/RbxUtil/api/Signal/):**
    Implementação em código do objeto `BindableEvent` nativo do Roblox, porém drasticamente mais rápido e sem *overhead* de serialização entre a engine em C++ e o Lua. Usamos Signals sempre que queremos que dois scripts locais (ou dois server-scripts) se comuniquem através de eventos.

*   **[Fusion](https://elttob.uk/Fusion/):**
    Framework declarativo para criação de Interface de Usuário (UI). Em vez de desenhar a UI no Studio, criamos interfaces responsivas e extremamente performáticas escrevendo código. O Fusion utiliza *States* (Estados Reativos) - ou seja, quando uma variável muda, a interface vinculada a ela se atualiza sozinha, sem precisarmos gerenciar a UI manualmente.

### Servidor (Somente Server)
Estas ficam na pasta `ServerPackages` e são sincronizadas para `ServerScriptService`.

*   **[ProfileService](https://madstudioroblox.github.io/ProfileService/):**
    O "padrão ouro" para salvar dados no DataStore do Roblox. A engine original é falha e frequentemente causa perda ou reversão (rollback) de dados de jogadores devido a lentidão ou quedas de servidores. O ProfileService implementa um conceito chamado *Session Locking*, garantindo 100% de integridade e segurança de que um perfil de jogador só pode ser carregado e salvo por um servidor por vez, impossibilitando duplicação de itens ou perdas de inventário.

### Testes (Dev-Dependencies)
*   **[TestEZ](https://roblox.github.io/testez/):**
    Ferramenta oficial da Roblox para testes unitários BDD. Permite escrever arquivos terminados em `.spec.luau` descrevendo comportamentos que funções cruciais (como fórmulas de XP ou cálculos de dano) devem ter, executando-os rapidamente antes de um release oficial da atualização.

---

## 🚀 Guia de Inicialização do Zero

Caso seja o seu primeiro dia no projeto, siga estas etapas rigorosamente para montar o seu ambiente de desenvolvimento:

### 1. Instalar a Ferramenta Base
Certifique-se de que o **[Rokit](https://github.com/rojo-rbx/rokit?tab=readme-ov-file#installation)** e o **[Git](https://git-scm.com/)** estão instalados em seu computador.
*O Rokit é vital porque ele servirá para baixar o resto dos programas.*

### 2. Baixar e Ativar o Toolchain
Abra a pasta do projeto no VSCode (Terminal) e rode:
```bash
rokit install
```
*(Esse comando irá ler o arquivo `rokit.toml` e baixar as versões exatas do Rojo, Wally, Selene e StyLua configuradas para este projeto).*

### 3. Instalar os Pacotes do Jogo
Para preencher as pastas do projeto com as bibliotecas que os scripts vão usar (`Packages` e `ServerPackages`), rode:
```bash
wally install
```

### 4. Gerar o Mapa de Tipos (Autocompletar)
Seu VSCode não vai reconhecer as funções do ProfileService ou do Trove automaticamente se deixarmos como está. Para termos Autocompletar completo e Type-Checking, precisamos gerar os tipos nativos do Luau. Siga a ordem exata abaixo:
```bash
# Passo A: Cria um arquivo 'sourcemap.json' contendo toda a árvore de scripts para as ferramentas entenderem onde tudo fica.
rojo sourcemap default.project.json -o sourcemap.json

# Passo B: Analisa o mapa recém criado e gera os arquivos .d.luau para todas as bibliotecas.
wally-package-types --sourcemap sourcemap.json Packages/
```
*Dica: Você deve repetir o Passo 4 toda vez que instalar ou atualizar um pacote novo no `wally.toml`.*

### 5. Iniciar a Sincronização Local e Desenvolver
Com as dependências e ferramentas instaladas, inicie o servidor local do Rojo:
```bash
rojo serve
```
- Abra o seu local de desenvolvimento vazio no **Roblox Studio**.
- Clique na aba **Plugins** no topo.
- Selecione o plugin do **Rojo** e pressione o botão verde **Connect**.
- Você verá que o conteúdo da pasta `src/` e `Packages/` será injetado magicamente dentro das partições corretas do jogo.

**⚠️ Atenção: A partir de agora, o Rojo substitui seu código. Não crie e não edite mais nenhum script por dentro do Roblox Studio. Toda alteração de código, criação de pastas, etc, deve ser feita de dentro do VSCode. Apenas as construções (Builds, Models) e testes de Play Mode são feitos no Studio.**

---

## 📂 Arquitetura e Padrões de Código

A pasta raiz de todo o nosso trabalho em Luau encontra-se em `src/`. Mantenha a seguinte estrutura organizacional:

### `src/Client/` 
- **Destino Final:** `StarterPlayer/StarterPlayerScripts/Client`
- **Finalidade:** Lógica que rege a câmera do jogador, captação de Inputs (teclado/mouse/mobile via UserInputService), renderização de interfaces em Fusion, efeitos visuais puramente cosméticos (VFX e sons locais).
- **Regra de Ouro:** *Never trust the client* (Nunca confie no cliente). Qualquer ação importante deve ser validada por eventos no Servidor.

### `src/Server/`
- **Destino Final:** `ServerScriptService/Server`
- **Finalidade:** O "cérebro" e juiz definitivo do jogo. Lida com regras de negócio, verificação de pontuação/vida, registro de hits (hit registration e dano), inventário e carregamento/salvamento via ProfileService (Datastores).
- **Regra de Ouro:** Scripts no Server não se importam com a câmera ou interface (UI) dos jogadores, eles processam puramente a matemática, os dados de estado físico e mandam o veredito para o Cliente através de remotes.

### `src/Shared/`
- **Destino Final:** `ReplicatedStorage/Shared`
- **Finalidade:** A ponte de dados e utilitários que tanto o Servidor quanto o Cliente compartilham e podem ler e executar.
- **O que colocar aqui?**
  - *Constantes e Configurações:* Tabelas de preço de itens, balanceamento de danos, configurações gerais.
  - *Módulos Utilitários/Puros:* Funções estáticas matemáticas, formatadores de texto (ex: transformar `1000` em `"1k"`), e calculadoras de experiência (XP), que ambos os lados precisam realizar o mesmo cálculo.
  - *Remotes:* Declarações de RemoteEvents/RemoteFunctions usadas pela rede.

### 📜 Padrões Rigorosos da Base de Código
1. **Tipagem Estrita (Strict Typing):** **TODO** e qualquer script, sem exceção, deve começar com a flag `--!strict` na linha 1.
2. **Luau-LSP e Selene:** Nós não subimos commits para produção se o linter Selene estiver reportando avisos ou erros.
3. **Estilo Formatado:** Antes de salvar ou realizar commit, o código deve ser padronizado através do **StyLua** (recomenda-se ativar `Format on Save` no editor).
