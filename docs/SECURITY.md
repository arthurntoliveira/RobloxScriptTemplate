# Checklist de segurança

Antes de expor uma nova ação do cliente para o servidor:

1. Declare-a em `Shared/Network/Definitions.luau`.
2. Aceite o menor payload possível como um único objeto tipado.
3. Valide tipo, intervalo, comprimento e finitude de cada valor com `Schema` (strings e arrays sempre com limite).
4. Configure um limite de frequência apropriado ao uso normal (obrigatório; a definição falha sem ele).
5. Valide a permissão do jogador e o contexto atual do jogo no handler do servidor.
6. Calcule recompensas, preços, dano, alterações de inventário e propriedade no servidor.
7. Evite yield entre a verificação do estado autoritativo e a aplicação de uma mutação crítica.
8. Registre solicitações rejeitadas sem incluir segredos ou payloads grandes controlados pelo usuário.
9. Prefira consequências reversíveis; nunca aplique banimento com base em uma única chamada malformada.
10. Teste a ação sob latência, solicitações duplicadas, reordenação, respawn, teleporte e desconexão.

Nunca armazene segredos no `ReplicatedStorage`, em scripts de cliente, remotes, atributos ou arquivos do repositório. Tudo que for replicado para um cliente deve ser tratado como público.

## Instâncias recebidas do cliente

`Schema.instance` só garante a classe. Antes de agir sobre uma instância enviada pelo cliente, confirme no servidor que ela ainda existe no lugar esperado (`IsDescendantOf`), que pertence ou está acessível ao jogador e que está dentro da distância permitida.

## Dados do jogador

- Escreva apenas via `DataService:Update`; o rascunho é validado antes do commit.
- Todo o `PlayerData` é replicado ao próprio jogador. Não guarde segredos, flags de moderação ou dados de outros jogadores no perfil.
- Moeda deve ser inteira e não negativa; valide limites máximos de cada campo no `DataSchema`.
- Registre o template RTBF `Player_{UserId}` no Creator Hub antes do lançamento.

## Compras e conformidade

- Só o `PurchaseService` define `MarketplaceService.ProcessReceipt`. Nunca conceda produtos a partir de um remote ou de `PromptProductPurchaseFinished`.
- `Grant` deve ser determinístico e sem yield; ele roda uma única vez por recibo.
- `OwnsGamePassAsync` retorna `false` quando o Roblox está indisponível: nunca remova itens pagos com base nesse resultado.
- Itens aleatórios pagos (ovos, caixas, roletas, boosts de sorte comprados com Robux ou com moeda comprada com Robux):
  1. consulte `PlayerPolicyService:ArePaidRandomItemsRestrictedAsync(player)` no servidor e ofereça uma alternativa direta ou gratuita aos jogadores restritos;
  2. mostre a chance de cada resultado em porcentagem (somando 100%) antes da compra, atualizada por boosts;
  3. só permita trocar itens pagos quando `IsPaidItemTradingAllowedAsync` for verdadeiro;
  4. teste no Player Emulator do Studio e declare no questionário de maturidade.
