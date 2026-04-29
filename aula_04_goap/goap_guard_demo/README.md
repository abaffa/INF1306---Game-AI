# GOAP Guard Demo (Godot 4)

Projeto simples e completo para demonstrar um NPC com GOAP em Godot 4.

## Conceito
O NPC guarda decide entre quatro objetivos:
- defender o posto quando há inimigo
- comer quando está com fome
- dormir quando está cansado
- patrulhar quando nada urgente acontece

## Estrutura
- `scenes/Main.tscn`: cena principal com UI, pontos do mapa e inimigo
- `scenes/NPC.tscn`: cena do NPC
- `scripts/main.gd`: lógica global, botões e atualização da UI
- `scripts/npc.gd`: percepção, goals, planner GOAP e execução do plano

## Como usar
1. Abra a pasta no Godot 4.x.
2. Rode o projeto.
3. Use os botões:
   - **Alternar Inimigo**: cria/remove ameaça e força prioridade de defesa.
   - **Forçar Fome**: deixa o NPC com fome.
   - **Forçar Cansaço**: deixa o NPC cansado.
   - **Resetar Estado**: volta tudo ao estado inicial.

## Observações
- O planner é intencionalmente pequeno e didático.
- O GOAP usa ações com pré-condições, efeitos e custo.
- O NPC replana quando o mundo muda ou termina a ação atual.
