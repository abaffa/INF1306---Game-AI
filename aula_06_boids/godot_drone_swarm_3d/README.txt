Projeto Godot 3D: Swarm de Drones

Objetivo didático:
- Demonstrar um enxame 3D com 30 drones em Godot.
- Regras principais: separação, alinhamento, coesão, busca do alvo e desvio de obstáculos.

Controles:
- Botão direito do mouse: orbitar câmera
- Scroll: zoom
- WASD: mover base da câmera
- Q/E: subir/descer câmera
- Clique esquerdo: reposicionar alvo do enxame
- R: resetar drones
- V: ligar/desligar debug de vizinhança
- O: criar obstáculo aleatório
- P: pausar

Arquivos principais:
- scenes/Main.tscn
- scripts/Main.gd
- scripts/SwarmManager.gd
- scripts/Drone.gd

Observação:
- Implementação didática inspirada em boids para swarms de drones.
- Não implementa controle físico realista, ORCA, MPC, SLAM ou avoidance formal multi-robô.
