# Roblox Game Template

Template reutilizável para experiências Roblox com arquitetura cliente-servidor autoritativa, tipagem estrita e uma toolchain reproduzível.

## O que vem pronto

- Rojo para sincronização e builds do DataModel.
- Rokit para fixar as versões das ferramentas.
- Wally com dependências bloqueadas por `wally.lock`.
- StyLua, Selene e Luau LSP para qualidade de código.
- API do Roblox fixada em `roblox.yml`, tornando o lint reproduzível e independente de downloads durante a CI.
- Bootstrap determinístico com ciclo de vida `Init`, `Start` e `Destroy`, em que um `Start` lento não trava os demais módulos.
- Networking baseado em `RemoteEvent` e `UnreliableRemoteEvent`, com direção, validação por schema e rate limiting obrigatórios em um único lugar.
- Biblioteca `Schema` de validadores estritos para payloads e dados salvos.
- Persistência server-side com o ProfileStore oficial, DataStore mockado no Studio e separação Production/Development.
- Replicação automática dos dados do jogador para o próprio cliente, com hook React `usePlayerData`.
- Compras de developer products idempotentes (concedidas uma vez e confirmadas só depois de salvas), game passes com cache e verificação de políticas (`PolicyService`).
- React Lua e ReactRoblox para interfaces declarativas no cliente, com hook `usePreferredInput`.
- Logger com níveis (`Debug`, `Info`, `Warn`, `Error`).
- Schema de dados versionado, validação e ponto explícito para migrações.
- Projetos Rojo separados para produção e testes.
- Testes TestEZ executáveis no motor real do Roblox Studio.
- CI que instala pacotes pelo lockfile, formata, faz lint, verifica tipos e valida os builds.

## Início rápido

Pré-requisitos: [Git](https://git-scm.com/), [Rokit](https://github.com/rojo-rbx/rokit) e o plugin do Rojo no Roblox Studio.

```bash
rokit install
wally install
rojo sourcemap default.project.json -o sourcemap.json
wally-package-types --sourcemap sourcemap.json Packages/
rojo serve default.project.json
```

No Studio, conecte o plugin do Rojo ao endereço exibido por `rojo serve` e aperte Play. O Output deve mostrar o bootstrap do servidor e do cliente, o uso do store mock e o round trip do exemplo de ping.

> No Windows, o Smart App Control pode bloquear o `wally-package-types` (os error 4551). Nesse caso, o restante funciona, mas o Luau LSP local não enxerga os tipos exportados pelos pacotes (por exemplo `Signal.Signal`). A CI no GitHub não é afetada.

## Personalizando para um jogo novo

Execute uma vez o inicializador, usando PascalCase para o projeto e o identificador Wally em minúsculas:

```powershell
.\scripts\InitializeProject.ps1 `
  -ProjectName "DungeonHeroes" `
  -PackageName "dsmn-studios/dungeon-heroes" `
  -ProductionPlaceIds 1234567890, 9876543210
```

`-ProductionPlaceIds` é obrigatório. Se o jogo ainda não foi publicado, passe `-ProductionPlaceIds @()` de forma explícita; o script avisa que todos os servidores usarão o store de desenvolvimento.

O script valida todas as substituições antes de gravar os dois projetos Rojo, `GameConfig`, `wally.toml` e o pacote raiz do lockfile, evitando uma inicialização parcial quando o formato do template mudar. Depois:

1. Defina os dados persistentes e migrações em `src/Shared/Data/DataSchema.luau`.
2. Substitua os remotes de exemplo em `src/Shared/Network/Definitions.luau`.
3. Remova o exemplo de ping: `PingService`, `PingController` e as definições `Ping`/`Pong`.
4. Cadastre produtos e game passes em `src/Server/Monetization`.
5. No Creator Hub, registre o template RTBF `Player_{UserId}` nos data stores de jogador (veja [Dados persistentes](#dados-persistentes)).
6. Execute `wally install` e todas as verificações locais.

O DataStore real nunca é usado no Studio com a configuração padrão. Fora do Studio, PlaceIds listados usam `<nome>_Production`; os demais usam `<nome>_Development`. Um servidor publicado com a lista vazia registra um aviso no Output.

## Arquitetura

```text
src/
├── Client/
│   ├── Controllers/       # dados replicados, input, câmera, UI e apresentação
│   ├── UI/                # componentes React, telas e hooks
│   └── ClientMain.client.luau
├── Server/
│   ├── Data/              # integração com ProfileStore e histórico de compras
│   ├── Monetization/      # catálogo de developer products e game passes
│   ├── Network/           # proteções server-side
│   ├── Services/          # regras autoritativas do jogo
│   └── ServerMain.server.luau
├── Shared/
│   ├── Config/            # valores que mudam entre projetos
│   ├── Data/              # schema, migrações e tipos dos dados do jogador
│   ├── Network/           # contrato dos remotes e cliente de rede
│   ├── Runtime/           # bootstrap e logging
│   └── Validation/        # validadores Schema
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
	-- Configuração síncrona. Fazer yield aqui interrompe o bootstrap com erro.
end

function ExampleService:Start()
	-- Conecte eventos e inicie tarefas depois que todos executaram Init.
	-- Pode fazer yield: os próximos módulos não esperam por ele.
end

function ExampleService:Destroy()
	-- Desconecte eventos e libere recursos. Pode fazer yield.
end

return ExampleService
```

`Order` menor inicializa primeiro; empates são resolvidos por `Name`. Cada `Start` roda em sua própria thread: um erro antes do primeiro yield interrompe o bootstrap e destrói todos os módulos em ordem inversa; um erro depois do yield é registrado com o nome do módulo. Registre o módulo novo na lista de `ServerMain` ou `ClientMain`.

Serviços já incluídos, na ordem de inicialização:

| Servidor | Função |
| --- | --- |
| `NetworkService` (10) | cria os remotes e aplica rate limit e schema antes dos handlers |
| `DataService` (20) | sessões ProfileStore, snapshots, `Update` validado e compras |
| `PlayerPolicyService` (20) | consulta e cache do `PolicyService` |
| `DataReplicationService` (30) | envia ao dono os dados após o load e a cada mudança |
| `PurchaseService` (40) | `ProcessReceipt` e posse de game passes |
| `PingService` (100) | exemplo removível |

| Cliente | Função |
| --- | --- |
| `DataController` (5) | cópia local dos dados do jogador |
| `UIController` (10) | raiz React |
| `PingController` (10) | exemplo removível |

## Interface do cliente

`UIController` cria um único `ScreenGui` e monta a raiz React em `src/Client/UI/App.luau`. Mantenha componentes e estado de apresentação no cliente, enquanto o servidor permanece a fonte de verdade para dados e ações do jogo.

Hooks disponíveis em `src/Client/UI/Hooks`:

```luau
local usePlayerData = require(script.Parent.Hooks.usePlayerData)
local usePreferredInput = require(script.Parent.Hooks.usePreferredInput)

local function CoinsLabel()
	local data = usePlayerData() -- nil enquanto o perfil carrega
	return React.createElement("TextLabel", {
		Text = if data then `Coins: {data.Coins}` else "Loading...",
	})
end

local function CollectHint()
	local input = usePreferredInput()
	return React.createElement("TextLabel", {
		Text = if input == Enum.PreferredInput.Touch
			then "Tap to collect"
			elseif input == Enum.PreferredInput.Gamepad then "Press X to collect"
			else "Press E to collect",
	})
end
```

Use `UserInputService.PreferredInput` (via `usePreferredInput`) para escolher prompts e layouts, em vez de `TouchEnabled`, que erra em dispositivos híbridos.

## Networking seguro

Todo remote precisa existir em `Definitions.luau`. Cada definição declara:

- `Direction`: `ClientToServer` ou `ServerToClient`;
- `Validate`: um validador `Schema` para o payload;
- `RateLimit`: obrigatório para chamadas do cliente (capacidade de rajada e recuperação por segundo);
- `Reliability` (opcional): `Unreliable` cria um `UnreliableRemoteEvent` para atualizações frequentes e descartáveis, com payload menor que ~900 bytes.

Definições incompletas falham no `require`, no servidor e no cliente. Cada chamada usa um único objeto tipado como payload. Isso torna a evolução do contrato explícita e evita listas frágeis de argumentos posicionais.

```luau
-- Shared/Network/Definitions.luau
export type BuyItemRequest = {
	ItemId: string,
	Quantity: number,
}

BuyItem = {
	Direction = "ClientToServer",
	RateLimit = { Capacity = 5, RefillPerSecond = 2 },
	Validate = Schema.object({
		ItemId = Schema.string(32, { Pattern = "^[%w_]+$" }),
		Quantity = Schema.integer(1, 99),
	}),
},
```

Validadores disponíveis: `number`, `integer`, `string` (limite de bytes obrigatório, UTF-8 válido), `boolean`, `literal`, `enumItem`, `vector3`, `instance`, `optional`, `array` (densa e limitada), `map` e `object` (rejeita campos desconhecidos).

Exemplo server-side:

```luau
NetworkService:Bind("BuyItem", function(player, payload: Definitions.BuyItemRequest)
	-- O formato e o rate limit já foram validados.
	-- Valide aqui contexto e permissão específicos do jogo.
end)
```

No cliente, `NetworkClient.FireServer` e `NetworkClient.On` nunca fazem yield: chamadas feitas antes de os remotes replicarem entram em fila e são enviadas em ordem. O servidor avisa no Output quando um remote `ClientToServer` não tem handler.

O cliente nunca deve enviar resultados autoritativos como saldo final, dano aplicado ou itens concedidos. Ele solicita uma ação; o servidor valida permissões, distância, cooldown, estado e calcula o resultado.

## Dados persistentes

`DataService` inicia uma sessão ProfileStore por jogador, associa o UserId para conformidade, aplica migrações, reconcilia o template e valida o resultado antes de expor os dados.

| API | Uso |
| --- | --- |
| `Loaded`, `Changed`, `Released` | sinais do ciclo de vida; snapshots são somente leitura |
| `ObserveLoaded(callback)` | chama para jogadores já carregados e futuros |
| `IsLoaded(player)` / `WaitForLoadedAsync(player, timeout?)` | disponibilidade dos dados |
| `GetSnapshot(player)` | cópia independente |
| `Update(player, mutate)` | única forma de escrita |
| `ProcessPurchaseAsync(player, purchaseId, grant)` | usado pelo `PurchaseService` |

```luau
local ok, reason = DataService:Update(player, function(data)
	data.Coins += 10
end)
```

O callback recebe um rascunho isolado e não pode fazer yield. O serviço valida o rascunho e confirma novamente a sessão antes de substituir os dados ativos, impedindo referências vazadas e commits parciais. Operações econômicas entre perfis ainda exigem coordenação específica do jogo.

Para adicionar um campo: inclua-o em `PlayerData`, `Template` e no validador de `DataSchema`, incremente `CURRENT_VERSION` e escreva a migração correspondente.

Todo o `PlayerData` é replicado para o próprio jogador. Não guarde segredos ali; outros jogadores nunca recebem esses dados. Para mostrar dados de um jogador a outros (nível, título), use atributos ou um remote específico.

**RTBF (direito ao esquecimento):** a chave `Player_{UserId}` e o `AddUserId` permitem que o Roblox apague os dados automaticamente depois que o template `Player_{UserId}` for registrado em Creator Hub → Data Stores Manager → RTBF Deletion para `<nome>_Production` e `<nome>_Development`.

## Monetização

Developer products ficam em `src/Server/Monetization/Products.luau`, indexados pelo ID do Creator Hub:

```luau
local Products: { [number]: Product } = {
	[1234567890] = {
		Name = "Coins100",
		Grant = function(data)
			data.Coins += 100
		end,
	},
}
```

O `PurchaseService` é o único dono do `MarketplaceService.ProcessReceipt`. Ele espera o perfil carregar, concede o produto uma única vez (o `PurchaseId` fica no histórico do perfil) e só responde `PurchaseGranted` depois que o ProfileStore confirma o save. Uma queda do servidor nunca perde nem duplica uma compra.

Game passes ficam em `GamePasses.luau` com um nome estável (`Vip = 1234567890`). Consulte a posse no servidor com `PurchaseService:OwnsGamePassAsync(player, "Vip")` e reaja a compras feitas durante a sessão com `PurchaseService.GamePassPurchased`.

O cliente pode abrir prompts diretamente (`MarketplaceService:PromptProductPurchase`), mas somente o servidor decide o que é concedido.

Itens aleatórios pagos (ovos, caixas, roletas) exigem `PlayerPolicyService:ArePaidRandomItemsRestrictedAsync(player)` no servidor, uma alternativa para jogadores restritos e a exibição das chances em porcentagem antes da compra. Veja `docs/SECURITY.md`.

## Verificações locais

No Windows, execute toda a suíte TestEZ no motor real do Roblox com:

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

Coloque lógica testável em ModuleScripts puros, com dependências injetadas (como o relógio do `RateLimiter` ou o histórico em `PurchaseHistory`), e escreva specs em `src/Tests`. O projeto de testes mapeia `Shared` e as pastas `Data`, `Monetization`, `Network` e `Services` do servidor, sem executar os entrypoints de produção. Como alternativa manual, faça `rojo serve test.project.json`, conecte uma cópia vazia do Studio e inicie um servidor de teste; o `TestRunner` reporta o resultado no Output.

Arquivos gerados (`Packages`, builds e sourcemap) não devem ser commitados.

## Regras do projeto

- Todo arquivo Luau começa com `--!strict`.
- Código importante fica no servidor; cliente é apresentação e intenção.
- Todo recurso com ciclo de vida deve ser limpo em `Destroy`.
- Nenhum merge com StyLua, Selene, Luau LSP ou build Rojo falhando.
- O type-check do Luau LSP cobre todo o código de produção; specs TestEZ são verificadas por Selene e pelo runner no Studio.
- Dependências novas devem atualizar e commitar o `wally.lock`.
- Nunca inclua `DevPackages` no projeto de produção.
