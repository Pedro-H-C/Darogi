class_name Direcoes
extends RefCounted
## Funções de ajuda para folhas de sprite com várias direções.
## Não vira nó de cena: você chama direto, como Direcoes.indice(...),
## do mesmo jeito que chamaria uma função de um módulo no Python.
##
## Ordem dos quadros nas folhas do jogo: começa olhando para a direita
## e gira no sentido horário (no Godot o Y cresce para baixo):
##   8 direções: 0 L, 1 SE, 2 S, 3 SO, 4 O, 5 NO, 6 N, 7 NE
##   4 direções: 0 L, 1 S, 2 O, 3 N


## Devolve o quadro da folha que olha para "direcao".
## "total" é quantas direções a folha tem (8 ou 4).
static func indice(direcao: Vector2, total: int) -> int:
	# angle() dá o ângulo em radianos (direita = 0, baixo = +PI/2).
	# Dividir pela fatia de cada direção e arredondar escolhe a mais próxima.
	var fatia: float = TAU / total
	return wrapi(roundi(direcao.angle() / fatia), 0, total)
