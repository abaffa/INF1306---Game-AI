# Humans in Maze Advanced (Godot 4.x)

Projeto didático de multidão em labirinto com 30 agentes humanos.

## O que foi adicionado
- caminho global com **A\*** no grid do labirinto
- **fila em corredores**: desaceleração atrás de quem está à frente
- **congestion avoidance**: agentes preferem células vizinhas menos cheias
- **follow-the-leader**: seguir um ponto logo atrás do agente líder local
- **RVO/ORCA simplificado**: desvio lateral recíproco quando há colisão prevista
- **separação local** e **repulsão de paredes**
- alvo sempre no **centro de célula**, reduzindo oscilação

## Controles
- Clique esquerdo: muda o alvo
- WASD: move o alvo por célula
- R: gera novo labirinto
- Espaço/P: pausa
- V: debug
- G: volta o alvo para a saída

## Ideia didática
Este projeto mostra como combinar:
1. navegação global discreta,
2. controle local contínuo,
3. regras de fila e fluxo,
4. desvio recíproco simplificado.

Ele não é uma implementação formal completa de ORCA, mas uma aproximação pedagógica leve para Godot.
