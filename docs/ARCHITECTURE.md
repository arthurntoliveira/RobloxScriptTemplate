# Decisões de arquitetura

## Autoridade do servidor

O cliente comunica intenções. O servidor valida o formato do payload na definição compartilhada de rede, aplica limites de frequência no `NetworkService`, valida permissão e contexto específicos do jogo em um serviço e calcula o resultado autoritativo.

## Ciclo de vida

Os entrypoints listam explicitamente os módulos com ciclo de vida. O bootstrap ordena por `Order` e depois por `Name`, executa todos os `Init` antes de qualquer `Start` e destrói os módulos inicializados na ordem inversa. Isso garante uma inicialização determinística sem impor um framework de serviços.

`Init` é reservado para configuração síncrona. `Start` conecta eventos e inicia trabalhos assíncronos. `Destroy` deve ser idempotente.

## Persistência

Somente o `DataService` controla as sessões do ProfileStore. Leituras retornam snapshots, e mutações operam sobre rascunhos isolados que só são confirmados depois da validação. A tabela persistida possui uma versão de schema. Todo incremento de versão exige uma migração sequencial e a atualização da validação.

O Studio usa `ProfileStore.Mock` por padrão, impedindo que testes locais sobrescrevam dados de produção acidentalmente. Fora do Studio, PlaceIds configurados para produção usam o store `Production`; todos os demais usam um store `Development` isolado. Os nomes dos stores permanecem estáveis enquanto a versão evolui dentro do perfil.

## Builds

`default.project.json` representa o grafo de produção e exclui dependências e testes de desenvolvimento. `test.project.json` mapeia os módulos de servidor sem os entrypoints de produção e adiciona TestEZ, especificações e runners. Places geradas e pacotes Wally instalados são artefatos descartáveis.

## Limites do template

O template deliberadamente não escolhe arquitetura de gameplay, replicação de estado, analytics, monetização, matchmaking ou design de UI. Essas decisões dependem de cada jogo. Uma infraestrutura compartilhada entre projetos só deve entrar no template quando estabelecer uma garantia de segurança ou qualidade.
