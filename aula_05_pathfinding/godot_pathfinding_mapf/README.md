# Projeto introdutório de MAPF em Godot

Este projeto evolui o exemplo de pathfinding para um caso de **MAPF (Multi-Agent Pathfinding)**.

## O que ele demonstra

- grid 2D com obstáculos;
- **3 agentes** planejando ao mesmo tempo;
- **prioritized planning**: os agentes são planejados em sequência;
- **A* em espaço-tempo**;
- **reserva de vértice** para evitar dois agentes na mesma célula no mesmo instante;
- **reserva de aresta** para evitar troca simultânea de posições.

## Controles

- **TAB**: seleciona o agente ativo;
- **Clique esquerdo**: define uma nova meta para o agente selecionado;
- **Clique direito**: adiciona/remove obstáculo;
- **ESPAÇO**: inicia/pausa a simulação;
- **R**: restaura a configuração demonstrativa;
- **C**: limpa obstáculos.

## Leitura didática

- cada cor representa um agente;
- o caminho de cada agente aparece com sua própria cor;
- as metas dos agentes são mostradas como células coloridas transparentes;
- a solução evita colisões de vértice e de aresta usando reservas temporais.

## Limitações

Esta é uma implementação **didática e introdutória**. Ela não implementa algoritmos ótimos como CBS nem trata todas as variantes clássicas de MAPF. O foco é mostrar, de forma clara, a transição de pathfinding de agente único para coordenação multiagente.
