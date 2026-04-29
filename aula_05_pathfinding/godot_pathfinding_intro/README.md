# Projeto introdutório de Pathfinding em Godot

Este projeto foi feito para apoiar uma aula introdutória de **Navegação e Pathfinding** em Game AI.

## O que ele demonstra

- representação do espaço por **grid**;
- busca de caminho com **A\***;
- uso de **heurística Manhattan**;
- visualização do caminho calculado;
- efeito de **obstáculos estáticos** sobre o caminho;
- atualização simples do destino em tempo real.

## Como usar

1. Abra a pasta no **Godot 4.x**.
2. Execute a cena principal.
3. Interaja com o mapa:
   - **Clique esquerdo:** define um novo destino.
   - **Clique direito:** adiciona/remove obstáculo.
   - **R:** restaura o cenário demonstrativo.
   - **C:** limpa todos os obstáculos.

## Relação com a aula

Este projeto foi pensado como um primeiro exemplo prático para ilustrar:

- problema da navegação: ir do ponto A ao ponto B;
- minimização de custo em ambiente discretizado;
- papel da heurística no A\*;
- impacto de obstáculos e da representação do espaço.

## Extensões sugeridas

- permitir movimento diagonal e comparar heurísticas;
- substituir grid por **NavMesh**;
- adicionar **steering** local sobre o caminho global;
- incluir replanejamento incremental;
- comparar A\* com Dijkstra.
