# Projeto Godot - Boids (Fish Schooling)

Projeto introdutório em Godot 4 para explicar **boids** usando **30 agentes** simulando **fish schooling**.

## Conceitos mostrados
- **Separação**: evita colisões locais.
- **Alinhamento**: aproxima a direção/velocidade média dos vizinhos.
- **Coesão**: puxa o agente para o centro do grupo.
- **Borda suave**: ajuda a manter o cardume dentro da área.

## Estrutura
- `scenes/Main.tscn`: cena principal.
- `scripts/Main.gd`: cria os 30 peixes e atualiza HUD.
- `scripts/Fish.gd`: implementação do comportamento boid.

## Como usar
1. Abra o projeto no **Godot 4.x**.
2. Execute a cena principal.
3. Observe o cardume emergindo a partir das três regras locais.

## Controles
- `Espaço`: pausa/continua.
- `R`: recria o cardume.

## Sugestões didáticas
- Aumente `separation_weight` para mostrar dispersão.
- Aumente `cohesion_weight` para mostrar agrupamento forte.
- Aumente `alignment_weight` para mostrar movimento mais sincronizado.
- Reduza `neighbor_radius` para mostrar cardumes mais fragmentados.

## Próximas extensões
- Obstáculos estáticos.
- Predador perseguindo o cardume.
- Correnteza como campo vetorial.
- Vários cardumes com parâmetros diferentes.
