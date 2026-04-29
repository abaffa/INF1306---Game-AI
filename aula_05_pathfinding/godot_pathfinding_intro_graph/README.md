# Projeto introdutório de Pathfinding em Godot

Este projeto foi feito para apoiar uma aula introdutória de **Navegação e Pathfinding** em Game AI.

## O que ele demonstra

- representação do espaço por **grid**;
- busca de caminho com **A*** em grid;
- representação por **grafos de navegação** com nós e arestas;
- visualização do caminho calculado;
- efeito de **obstáculos estáticos** e de **bloqueios em nós**;
- comparação entre uma representação concreta (grid) e uma abstrata (grafo).

## Como usar

1. Abra a pasta no **Godot 4.x**.
2. Execute a cena principal.
3. Use **G** para alternar entre os dois modos:
   - **Grid**: AStarGrid2D com heurística Manhattan.
   - **Grafo**: AStar2D com nós e arestas ponderadas.

### Controles no modo Grid
- **Clique esquerdo:** define um novo destino.
- **Clique direito:** adiciona/remove obstáculo.
- **R:** restaura o cenário demonstrativo.
- **C:** limpa todos os obstáculos.

### Controles no modo Grafo
- **Clique esquerdo sobre um nó:** define um novo destino.
- **Clique direito sobre um nó:** desabilita/habilita o nó.
- **R:** restaura o grafo demonstrativo.
- **C:** limpa os bloqueios de nós.

## Relação com a aula

Este projeto agora permite discutir dois pontos centrais da disciplina:

- **Grid-based navigation**: o espaço é discretizado em células.
- **Grafos de navegação**: o espaço é abstraído em **nós e arestas**, destacando custo, conectividade e redução do espaço de busca.

## Sugestões didáticas

- Mostrar que o grid representa o ambiente inteiro, enquanto o grafo representa apenas pontos relevantes.
- Discutir por que o grafo pode ser mais leve e flexível.
- Relacionar o modo grafo com waypoints, roadmaps e navegação hierárquica.

## Extensões sugeridas

- permitir edição dinâmica de arestas no grafo;
- mostrar pesos explicitamente nas conexões;
- adicionar um modo **NavMesh**;
- incluir steering local sobre o caminho global;
- comparar A* com Dijkstra nos dois modos.
