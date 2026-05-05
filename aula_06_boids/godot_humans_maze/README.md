# Humans in Maze Stable

Versão corrigida para reduzir oscilação e “vai e volta”.

## O que foi mudado
- removi forças que empurravam o agente para trás no corredor
- separação e avoidance agora atuam **lateralmente** ao caminho
- braking em fila só reduz avanço, não inverte direção
- waypoint com **look-ahead** para evitar tremer no centro da célula
- velocidade inicial zerada
- combinação de forças mais hierárquica e estável

## Controles
- Mouse esquerdo: alvo
- WASD: mover alvo por célula
- R: novo labirinto
- Espaço/P: pausa
- V: debug
- G: mandar para a saída
