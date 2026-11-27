class_name Vida
extends Node
## Componente de vida reaproveitável: serve para o player, inimigos, chefes, boneco...
## É um Node "puro" (sem posição): só guarda números e avisa por sinais.
## Quem o usa decide o que fazer quando ele avisa (piscar, cair, reiniciar a fase).
## Árvore esperada: filho de quem tem vida, sem filhos próprios.
##   Dono
##   └── Vida (Node)   ← este script

## A vida mudou (dano ou cura). Bom para a interface (corações).
signal mudou(atual: int, maximo: int)
## Levou dano e ainda está vivo ou acabou de morrer. Bom para piscar e empurrar.
signal ferido(dano: int, origem: Vector2)
## A vida chegou a zero. Emitido uma vez só.
signal morreu

@export var maximo: int = 3
## Segundos sem levar dano depois de um golpe (0 = pode apanhar seguido).
@export var tempo_invulneravel: float = 0.0

var atual: int = 0
# Momento (em segundos desde que o jogo abriu) em que a invulnerabilidade acaba.
var _invulneravel_ate: float = 0.0


func _ready() -> void:
	atual = maximo


func esta_morto() -> bool:
	return atual <= 0


func esta_invulneravel() -> bool:
	return _agora() < _invulneravel_ate


## Tenta tirar vida. Devolve true se o dano "pegou".
func receber_dano(dano: int, origem: Vector2) -> bool:
	if esta_morto() or esta_invulneravel() or dano <= 0:
		return false
	atual = maxi(atual - dano, 0)  # maxi = o maior de dois inteiros: nunca fica negativo
	_invulneravel_ate = _agora() + tempo_invulneravel
	mudou.emit(atual, maximo)
	ferido.emit(dano, origem)
	if atual == 0:
		morreu.emit()
	return true


func curar(quantidade: int) -> void:
	if esta_morto():
		return
	atual = mini(atual + quantidade, maximo)
	mudou.emit(atual, maximo)


## Volta para a vida cheia (ex.: boneco de treino se levantando).
func restaurar() -> void:
	atual = maximo
	_invulneravel_ate = 0.0
	mudou.emit(atual, maximo)


func _agora() -> float:
	return Time.get_ticks_msec() / 1000.0
