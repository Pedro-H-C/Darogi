class_name AreaDano
extends Area2D
## A parte do corpo que pode ser atingida (em inglês, "hurtbox").
## Fica como filha de quem apanha: inimigo, boneco de treino e, depois, o player.
## Quem bate não precisa saber o que acertou: só chama receber_golpe()
## e esta área avisa o próprio dono por sinal ("sinal para cima").
## Árvore esperada:
##   AreaDano (Area2D)          ← este script
##   └── CollisionShape2D       (o tamanho do corpo, não só dos pés)
## Camadas: inimigos usam a camada 7 (alvo_inimigo); o player, a 6 (alvo_player).

## O dono escuta este sinal e decide o que fazer (perder vida, piscar...).
signal golpeado(dano: int, origem: Vector2)


func receber_golpe(dano: int, origem: Vector2) -> void:
	golpeado.emit(dano, origem)
