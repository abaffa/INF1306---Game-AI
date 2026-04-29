# Projeto introdutório de HPA* + MAPF + local avoidance em Godot

Este projeto evolui o exemplo anterior para unir três camadas de navegação:

- **HPA***: decomposição hierárquica do grid em clusters;
- **MAPF**: planejamento multiagente com reservas de vértice e aresta em espaço-tempo;
- **Local avoidance**: correção reativa contínua inspirada em ORCA, para mostrar a diferença entre coordenação global e ajuste local.

## O que ele demonstra

- grid 2D com obstáculos;
- clusters 5x4 para o nível abstrato;
- rota abstrata por clusters para o agente selecionado;
- caminhos refinados para 3 agentes;
- repulsão local recíproca entre agentes durante a execução.

## Controles

- **TAB**: seleciona o agente ativo;
- **Clique esquerdo**: define uma nova meta para o agente selecionado;
- **Clique direito**: adiciona/remove obstáculo;
- **ESPAÇO**: inicia/pausa a simulação;
- **R**: restaura a configuração demonstrativa;
- **C**: limpa obstáculos.

## Leitura didática

- **ciano**: fronteiras dos clusters;
- **roxo**: rota abstrata do agente selecionado;
- **cores dos agentes**: planos refinados MAPF;
- **vetores amarelos**: repulsão local.

## Observação importante

A camada local é **inspirada em ORCA**, mas **não implementa ORCA completo**. O objetivo é didático: mostrar como um plano global multiagente pode ser combinado com correção reativa local.

Se quiser evoluir depois, os próximos passos naturais são:

- substituir a repulsão heurística por **ORCA/RVO real**;
- trocar o MAPF por **CBS**;
- adicionar portas/portais explícitos na abstração HPA*.
