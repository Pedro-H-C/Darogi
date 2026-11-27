class_name Etapa
extends Node2D
## Um grupo de coisas do mapa (NPCs, inimigos, objetos) que só existe numa
## parte da história. Desligado, o grupo fica invisível e "congelado":
## não processa, não colide e não reage a teclas.
## Árvore esperada:
##   Etapa (Node2D, y_sort_enabled)   ← este script
##   └── ... qualquer coisa: Npc, Inimigo, Interagivel, Sprite2D...

## Flag que faz o grupo aparecer. Vazio = existe desde o começo.
@export var aparece_com: String = ""
## Flag que faz o grupo sumir. Vazio = nunca some.
@export var some_com: String = ""
## Marca esta flag quando todos os Inimigos filhos estiverem mortos (ex.: emboscada vencida).
@export var flag_ao_limpar: String = ""


func _ready() -> void:
	_atualizar()
	Historia.flag_marcada.connect(_ao_marcar_flag)
	if flag_ao_limpar != "":
		for filho: Node in get_children():
			if filho is Inimigo:
				(filho as Inimigo).morreu.connect(_ao_inimigo_morrer)


func esta_ativa() -> bool:
	var apareceu: bool = aparece_com == "" or Historia.tem(aparece_com)
	var sumiu: bool = some_com != "" and Historia.tem(some_com)
	return apareceu and not sumiu


func _atualizar() -> void:
	var ativa: bool = esta_ativa()
	visible = ativa
	# PROCESS_MODE_DISABLED congela o nó e todos os filhos. Corpos e áreas
	# congelados saem da física. set_deferred: a mudança pode acontecer no
	# meio de uma colisão, então deixamos para o fim do frame.
	set_deferred("process_mode", Node.PROCESS_MODE_INHERIT if ativa else Node.PROCESS_MODE_DISABLED)


func _ao_marcar_flag(_nome: String) -> void:
	_atualizar()


func _ao_inimigo_morrer(_inimigo: Inimigo) -> void:
	for filho: Node in get_children():
		if filho is Inimigo and (filho as Inimigo).estado != Inimigo.Estado.MORTO:
			return  # ainda tem alguém de pé
	Historia.marcar(flag_ao_limpar)
