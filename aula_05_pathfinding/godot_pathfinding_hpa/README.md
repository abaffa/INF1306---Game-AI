# Projeto introdutório de Pathfinding em Godot com HPA*

Este projeto demonstra quatro representações/estratégias didáticas de navegação em Godot 4.x:

- **Grid** com `AStarGrid2D`
- **Grafo** com `AStar2D`
- **NavMesh** com `NavigationServer2D`
- **HPA*** (Hierarchical Pathfinding A*) sobre o grid

## Controles gerais

- **G**: alterna entre os modos
- **R**: restaura o cenário do modo atual
- **C**: limpa bloqueios no Grid/HPA* ou no Grafo

## Controles por modo

### Grid
- Clique esquerdo: define destino
- Clique direito: adiciona/remove obstáculo

### Grafo
- Clique esquerdo sobre um nó: define destino
- Clique direito sobre um nó: desabilita/habilita nó

### NavMesh
- Clique esquerdo: define destino contínuo dentro das regiões navegáveis

### HPA*
- Clique esquerdo: define destino
- Clique direito: adiciona/remove obstáculo

## O que o modo HPA* mostra

O modo HPA* foi incluído para aula e demonstra:

1. **decomposição do grid em clusters**;
2. **busca abstrata entre regiões**;
3. **refinamento local** entre portais e destino final.

Visualmente:
- **linhas ciano**: fronteiras dos clusters;
- **linhas/bolhas roxas**: caminho abstrato entre clusters;
- **linha amarela**: caminho refinado executado pelo agente.

## Observação

A implementação de HPA* aqui é **didática e simplificada**, pensada para introdução em aula. Ela não cobre todas as otimizações de um HPA* completo, mas já evidencia:

- redução do espaço de busca abstrato;
- uso de portais entre regiões;
- diferença entre planejamento hierárquico e busca plana no grid.
