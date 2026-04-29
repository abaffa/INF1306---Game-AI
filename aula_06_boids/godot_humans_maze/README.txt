Projeto Godot 4.x: Humans in Maze

Objetivo:
- Demonstrar crowd simulation em labirinto com 30 agentes.
- Cada agente usa:
  - A* no grid do labirinto para caminho global
  - separation, alignment e cohesion para movimento local
  - repulsão de paredes para evitar colisões

Controles:
- Clique esquerdo: muda o alvo
- WASD: desloca o alvo por celulas
- R: recria o labirinto e a multidão
- Espaço ou P: pausa
- V: modo debug (raios e caminho)

Arquivos principais:
- scenes/main.tscn
- scenes/agent.tscn
- scripts/main.gd
- scripts/maze.gd
- scripts/agent.gd
