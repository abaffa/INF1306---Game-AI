# Projeto introdutório de Pathfinding em Godot

Projeto didático para apoiar uma aula de **Navegação e Pathfinding** em Game AI.

## O que mudou nesta versão

Agora o projeto oferece:

- **3 mapas separados**:
  1. **Grid** — `AStarGrid2D`
  2. **Grafo de navegação** — `AStar2D`
  3. **NavMesh 2D** — `NavigationServer2D`
- **1 modo comparativo lado a lado** para observar as três representações simultaneamente.

## O que ele demonstra

- pathfinding em **grid** com heurística Manhattan;
- navegação em **grafos** com nós, arestas e pesos;
- navegação em **NavMesh** com regiões poligonais;
- visualização do caminho calculado em cada representação;
- diferença entre uma representação **discreta**, uma **abstrata** e uma **contínua**.

## Como usar

1. Abra a pasta no **Godot 4.x**.
2. Execute a cena principal.
3. Use as teclas:
   - **1** → mapa Grid
   - **2** → mapa Grafo
   - **3** → mapa NavMesh
   - **4** → modo comparativo lado a lado
   - **G** → alterna entre os modos
   - **R** → restaura o modo atual
   - **C** → limpa bloqueios no modo atual (Grid/Grafo)

## Controles por mapa

### 1) Grid
- **Clique esquerdo**: define novo destino.
- **Clique direito**: adiciona/remove obstáculo.

### 2) Grafo
- **Clique esquerdo sobre um nó**: define o destino.
- **Clique direito sobre um nó**: habilita/desabilita o nó.

### 3) NavMesh
- **Clique esquerdo**: define destino contínuo dentro da área navegável.

### 4) Modo comparativo
- Clique dentro de cada painel para interagir com aquele painel:
  - painel Grid → destino/obstáculo,
  - painel Grafo → destino/bloqueio de nó,
  - painel NavMesh → destino contínuo.

## Uso didático sugerido

- Mostrar que o **grid** representa o ambiente inteiro por células.
- Mostrar que o **grafo** representa apenas pontos relevantes do espaço.
- Mostrar que o **NavMesh** permite caminhos mais naturais.
- No modo comparativo, discutir como a **mesma tarefa de navegação** muda conforme a representação do espaço.

## Sugestões de extensão

- pesos explícitos nas arestas do grafo;
- comparação entre **A\*** e **Dijkstra**;
- steering local sobre o caminho global;
- mapa com multidões e ORCA/RVO;
- versão 3D com `NavigationAgent3D`.
