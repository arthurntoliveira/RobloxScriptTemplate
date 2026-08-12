# Checklist de segurança

Antes de expor uma nova ação do cliente para o servidor:

1. Declare-a em `Shared/Network/Definitions.luau`.
2. Aceite o menor payload possível como um único objeto tipado.
3. Valide tipo, intervalo, comprimento e finitude de cada valor.
4. Configure um limite de frequência apropriado ao uso normal.
5. Valide a permissão do jogador e o contexto atual do jogo no handler do servidor.
6. Calcule recompensas, preços, dano, alterações de inventário e propriedade no servidor.
7. Evite yield entre a verificação do estado autoritativo e a aplicação de uma mutação crítica.
8. Registre solicitações rejeitadas sem incluir segredos ou payloads grandes controlados pelo usuário.
9. Prefira consequências reversíveis; nunca aplique banimento com base em uma única chamada malformada.
10. Teste a ação sob latência, solicitações duplicadas, reordenação, respawn, teleporte e desconexão.

Nunca armazene segredos no `ReplicatedStorage`, em scripts de cliente, remotes, atributos ou arquivos do repositório. Tudo que for replicado para um cliente deve ser tratado como público.
