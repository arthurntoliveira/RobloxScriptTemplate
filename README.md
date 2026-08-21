# Roblox Game Template

Template enxuto e reutilizável para experiências Roblox com arquitetura cliente-servidor, tipagem estrita e uma toolchain reproduzível.

## O que vem pronto

- Rojo para sincronização e builds do DataModel.
- Rokit para fixar as versões das ferramentas.
- Wally com dependências bloqueadas por `wally.lock`.
- StyLua, Selene e Luau LSP para qualidade de código.
- API do Roblox fixada em `roblox.yml`, tornando o lint reproduzível e independente de downloads durante a CI.
- Bootstrap determinístico com ciclo de vida `Init`, `Start` e `Destroy`.
- Networking baseado em `RemoteEvent`, com direção, validação e rate limiting definidos em um único lugar.
- Persistência server-side com o ProfileStore oficial e DataStore mockado no Studio por padrão.
- React Lua e ReactRoblox para interfaces declarativas no cliente.
- Dependências mínimas: somente Signal, ProfileStore e TestEZ, todos utilizados pela base.
- Schema de dados versionado, validação e ponto explícito para migrações.
- Projetos Rojo separados para produção e testes.
- Testes TestEZ executáveis no Roblox Studio.
- CI que instala pacotes pelo lockfile, formata, faz lint e valida os builds.

## Início rápido

Pré-requisitos: [Git](https://git-scm.com/), [Rokit](https://github.com/rojo-rbx/rokit) e o plugin do Rojo no Roblox Studio.

```bash
rokit install
wally install
rojo sourcemap default.project.json -o sourcemap.json
wally-package-types --sourcemap sourcemap.json Packages/
rojo serve default.project.json
```

No Studio, conecte o plugin do Rojo ao endereço exibido por `rojo serve`.

## Personalizando para um jogo novo

Execute uma vez o inicializador, usando PascalCase para o projeto e o identificador Wally em minúsculas:

```powershell
.\scripts\InitializeProject.ps1 `
  -ProjectName "DungeonHeroes" `
  -PackageName "dsmn-studios/dungeon-heroes" `
  -ProductionPlaceIds 1234567890, 9876543210
```

O script valida todas as substituições antes de gravar os dois projetos Rojo, `GameConfig`, `wally.toml` e o pacote raiz do lockfile, evitando uma inicialização parcial quando o formato do template mudar. Depois:

1. Defina os dados persistentes e migrações em `src/Server/Data/DataSchema.luau`.
2. Substitua os remotes de exemplo em `src/Shared/Network/Definitions.luau`.
3. Remova ou adapte `PingController` e o handler de ping do `NetworkService`.
4. Execute `wally install` e todas as verificações locais.

O DataStore real nunca é usado no Studio com a configuração padrão. Fora do Studio, PlaceIds listados usam `<nome>_Production`; os demais usam `<nome>_Development`. Isso mantém ambientes publicados de desenvolvimento isolados sem trocar o nome a cada versão do schema.

## Arquitetura

```text
src/
├── Client/
│   ├── Controllers/       # input, câmera, UI e apresentação
│   ├── UI/                # componentes React e telas do cliente
│   └── ClientMain.client.luau
├── Server/
│   ├── Data/              # schema, migrações e persistência
│   ├── Network/           # proteções server-side
│   ├── Services/          # regras autoritativas do jogo
│   └── ServerMain.server.luau
├── Shared/
│   ├── Config/            # valores que mudam entre projetos
│   ├── Network/           # contrato dos remotes e cliente de rede
│   └── Runtime/           # bootstrap e logging
└── Tests/                 # especificações TestEZ
```

Módulos iniciados pelo bootstrap podem implementar:

```luau
--!strict

local ExampleService = {
	Name = "ExampleService",
	Order = 100,
}

function ExampleService:Init()
	-- Configuração síncrona. Não faça yield aqui.
end

function ExampleService:Start()
	-- Conecte eventos e inicie tarefas depois que todos executaram Init.
end

function ExampleService:Destroy()
	-- Desconecte eventos e libere recursos.
end

return ExampleService
```

`Order` menor inicializa primeiro. Nomes duplicados e falhas no ciclo de vida interrompem o bootstrap com traceback; módulos já iniciados são destruídos em ordem inversa.

## Interface do cliente

`UIController` cria um único `ScreenGui` e monta uma raiz React vazia. Mantenha componentes e estado de apresentação no cliente, enquanto o servidor permanece a fonte de verdade para dados e ações do jogo.

Para uma tela nova, componha-a sob `src/Client/UI` e a renderize a partir da raiz React. O controller desmonta a raiz e destrói o `ScreenGui` no ciclo de vida `Destroy`.

## Networking seguro

Todo remote precisa existir em `Definitions.luau`. Cada definição declara:

- direção permitida;
- validação do payload;
- capacidade e recuperação do rate limit para chamadas do cliente.

Cada chamada usa um único objeto tipado como payload. Isso torna a evolução do contrato explícita e evita listas frágeis de argumentos posicionais.

O cliente nunca deve enviar resultados autoritativos como saldo final, dano aplicado ou itens concedidos. Ele solicita uma ação; o servidor valida permissões, distância, cooldown, estado e calcula o resultado.

Exemplo server-side:

```luau
NetworkService:Bind("RequestAction", function(player, payload)
	-- O formato e o rate limit já foram validados.
	-- Valide aqui contexto e permissão específicos do jogo.
end)
```

## Dados persistentes

`DataService` inicia uma sessão ProfileStore por jogador, associa o UserId para conformidade, aplica migrações, reconcilia o template e valida o resultado antes de expor os dados.

`DataService.Loaded` e `DataService.Released` notificam outros serviços sobre o ciclo de vida dos dados. `DataService:IsLoaded(player)` consulta a disponibilidade e `DataService:GetSnapshot(player)` retorna uma cópia independente; toda escrita deve passar por `Update`.

Para mutações:

```luau
local ok, reason = DataService:Update(player, function(data)
	data.Coins += 10
end)
```

O callback recebe um rascunho isolado e não pode fazer yield. O serviço valida o rascunho e confirma novamente a sessão antes de substituir os dados ativos, impedindo referências vazadas e commits parciais. Operações econômicas entre perfis ainda exigem coordenação específica do jogo.

## Verificações locais

No Windows, depois de inicializar um projeto derivado do template, execute toda a suíte TestEZ no motor real do Roblox com:

```powershell
.\scripts\RunTests.ps1
```

O comando instala as dependências bloqueadas, confirma que `wally.lock` permaneceu estável, gera uma place temporária por meio de `test.project.json`, executa os testes em uma instância isolada do Roblox Studio e remove os artefatos ao terminar. Ele não altera a place que estiver aberta. O timeout padrão é de 120 segundos; use `-TimeoutSeconds` para ajustá-lo ou `-SkipDependencyInstall` quando as dependências locais já estiverem atualizadas.

```bash
stylua --check src tests
selene src tests
wally install
git diff --exit-code -- wally.lock
rojo sourcemap default.project.json -o sourcemap.json
wally-package-types --sourcemap sourcemap.json Packages/
find src -type f -name '*.luau' ! -path 'src/Tests/*' -print0 | xargs -0 luau-lsp analyze --platform roblox --definitions=types/roblox.d.luau --sourcemap=sourcemap.json
rojo build default.project.json -o build.rbxl
rojo build test.project.json -o test.rbxl
```

O runner depende de `scripts/RunTests.ps1`, `tests/RunTests.cli.luau`, `test.project.json` e da dependência de desenvolvimento TestEZ em `wally.toml`; todos já fazem parte do template e serão replicados em novos jogos. Como alternativa manual, faça `rojo serve test.project.json`, conecte uma cópia vazia do Studio e inicie um servidor de teste. Esse projeto disponibiliza os módulos sem executar os entrypoints de produção, e o `TestRunner` reporta o resultado no Output.

Arquivos gerados (`Packages`, builds e sourcemap) não devem ser commitados.

## Regras do projeto

- Todo arquivo Luau começa com `--!strict`.
- Código importante fica no servidor; cliente é apresentação e intenção.
- Todo recurso com ciclo de vida deve ser limpo em `Destroy`.
- Nenhum merge com StyLua, Selene ou build Rojo falhando.
- O type-check do Luau LSP cobre todo o código de produção; specs TestEZ são verificadas por Selene e pelo runner no Studio.
- Dependências novas devem atualizar e commitar o `wally.lock`.
- Nunca inclua `DevPackages` no projeto de produção.
