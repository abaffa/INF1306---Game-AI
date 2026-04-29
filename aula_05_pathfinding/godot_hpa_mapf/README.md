# Projeto introdutório de HPA* + MAPF em Godot

Este projeto une duas ideias da aula:

- **HPA\***: pathfinding hierárquico com decomposição do grid em **clusters**;
- **MAPF**: planejamento multiagente com **reservas de vértice e aresta**.

## O que ele demonstra

- grid 2D com obstáculos;
- decomposição do mapa em clusters 5x4;
- busca abstrata entre clusters;
- refinamento local em células apenas dentro dos clusters relevantes;
- **3 agentes** com metas independentes;
- planejamento por prioridade usando **A\* em espaço-tempo**.

## Controles

- **TAB**: seleciona o agente ativo;
- **Clique esquerdo**: define uma nova meta para o agente selecionado;
- **Clique direito**: adiciona/remove obstáculo;
- **ESPAÇO**: inicia/pausa a simulação;
- **R**: restaura a configuração demonstrativa;
- **C**: limpa obstáculos.

## Leitura didática

- **linhas ciano**: fronteiras dos clusters;
- **linha roxa**: rota abstrata do agente selecionado no nível hierárquico;
- **linhas coloridas**: caminhos refinados multiagente no grid;
- a simulação evita conflitos de tempo com reservas de vértice e de aresta.

## Observação

A implementação é **didática e simplificada**. O objetivo é mostrar como a decomposição hierárquica pode reduzir o espaço de busca de cada agente antes da coordenação temporal do MAPF. Não é uma implementação completa de HPA* nem de um solver ótimo como CBS.
