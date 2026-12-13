# Decisões de arquitetura

## Autoridade do servidor

O cliente comunica intenções. O servidor valida o formato do payload na definição compartilhada de rede, aplica limites de frequência no `NetworkService`, valida permissão e contexto específicos do jogo em um serviço e calcula o resultado autoritativo.

## Ciclo de vida

Os entrypoints listam explicitamente os módulos com ciclo de vida. O bootstrap ordena por `Order` e depois por `Name`, executa todos os `Init` antes de qualquer `Start` e destrói os módulos inicializados na ordem inversa. Isso garante uma inicialização determinística sem impor um framework de serviços.

`Init` é reservado para configuração síncrona, e o bootstrap rejeita um `Init` que faça yield. `Start` roda em uma thread própria por módulo: falhas antes do primeiro yield abortam a inicialização, enquanto um `Start` que espera algo (por exemplo um `WaitForChild`) não bloqueia os módulos seguintes. `Destroy` deve ser idempotente e pode fazer yield durante o desligamento.

## Rede

`Shared/Network/Definitions.luau` é a fonte única dos remotes. `Contract.luau` verifica no `require` que cada definição tem direção, validador e, para chamadas do cliente, rate limit. O servidor cria os remotes antes de qualquer `Start`; o cliente os resolve sob demanda e enfileira chamadas feitas antes da replicação, por isso `NetworkClient` nunca faz yield nem usa timeouts fixos.

Os validadores de `Shared/Validation/Schema.luau` são estritos por padrão: números finitos, strings UTF-8 com limite de bytes, arrays densos e limitados e objetos sem campos desconhecidos.

## Persistência

Somente o `DataService` controla as sessões do ProfileStore. Leituras retornam snapshots, e mutações operam sobre rascunhos isolados que só são confirmados depois da validação. A tabela persistida possui uma versão de schema. Todo incremento de versão exige uma migração sequencial e a atualização da validação.

O schema fica em `Shared/Data` para que cliente e servidor compartilhem o tipo `PlayerData`. O `DataReplicationService` envia ao dono um snapshot completo após o load e após mudanças, agrupando várias atualizações do mesmo frame em uma mensagem. Snapshots completos são simples e corretos; se o perfil crescer a ponto de pesar na banda, substitua-os por patches nesse serviço sem mudar a API do `DataController`.

O Studio usa `ProfileStore.Mock` por padrão, impedindo que testes locais sobrescrevam dados de produção acidentalmente. Fora do Studio, PlaceIds configurados para produção usam o store `Production`; todos os demais usam um store `Development` isolado. Os nomes dos stores permanecem estáveis enquanto a versão evolui dentro do perfil.

## Compras

Developer products seguem o padrão recomendado pelo ProfileStore: o `PurchaseId` é gravado no próprio perfil junto com a concessão, em um único `Update`, e a resposta `PurchaseGranted` só é enviada quando `Profile.LastSavedData` contém aquele `PurchaseId`. O histórico guarda os últimos `PurchaseHistorySize` recibos. Assim, retentativas do Roblox não duplicam concessões e uma queda antes do save não perde a compra.

## Builds

`default.project.json` representa o grafo de produção e exclui dependências e testes de desenvolvimento. `test.project.json` mapeia os módulos de servidor sem os entrypoints de produção e adiciona TestEZ, especificações e runners. Places geradas e pacotes Wally instalados são artefatos descartáveis.

## APIs recomendadas do Roblox

Ao implementar sistemas de gameplay, prefira as APIs atuais da engine:

| Área | Use | Em vez de |
| --- | --- | --- |
| Input | Input Action System (`InputContext`, `InputAction`, `InputBinding`) | `ContextActionService:BindAction`, `UserInputService.InputBegan` para gameplay |
| Prompts e layout por dispositivo | `UserInputService.PreferredInput` (`usePreferredInput`) | `TouchEnabled`, `LastInputType` |
| Áudio | `AudioPlayer`, `AudioEmitter`, `AudioListener`, `Wire` | `Sound`, `SoundGroup`, `SoundEffect` |
| Anti-cheat de movimento e física | Server Authority (`Workspace.AuthorityMode`) | `SetNetworkOwner` e checagens manuais de velocidade |
| Movimento de personagem | Character Controller Library | ajustes de `WalkSpeed`/`JumpPower` e `ChangeState` |
| Animação | Animation Graphs | mistura manual com `AdjustWeight` |
| Câmera 2D/isométrica | câmera ortográfica | `FieldOfView` mínimo com a câmera afastada |
| Rankings | leaderboards de amigos/globais com `OrderedDataStore` registrado no Creator Hub | backends próprios |
| Configuração ao vivo | `ConfigService` (feature flags, testes A/B) | republicar a place para mudar valores |

## Limites do template

O template deliberadamente não escolhe arquitetura de gameplay, replicação de estado do mundo, analytics, matchmaking ou design de UI. Essas decisões dependem de cada jogo. Uma infraestrutura compartilhada entre projetos só deve entrar no template quando estabelecer uma garantia de segurança, conformidade ou qualidade.
