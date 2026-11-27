extends Node2D
## Cena principal: junta o mapa, o jogador, os NPCs e a interface.
## Árvore esperada:
##   Main (Node2D, y_sort_enabled)
##   ├── CanvasModulate  (escurece/tinge tudo: clima dark fantasy)
##   ├── Clareira        (instância de clareira.tscn)
##   ├── Player          (instância de player.tscn)
##   ├── NPCs (Node2D, y_sort_enabled)   (cada filho é um Npc)
##   └── CaixaDialogo    (instância de caixa_dialogo.tscn)

@onready var mapa: Clareira = $Clareira
@onready var player: Player = $Player
@onready var npcs: Node2D = $NPCs
@onready var caixa: CaixaDialogo = $CaixaDialogo

## Quem está falando agora (null = ninguém).
var npc_falando: Npc = null


func _ready() -> void:
	# A Main conhece todos os filhos, então é ela quem liga um ao outro.
	# Nem o mapa, nem o player, nem os NPCs precisam saber da existência dos outros.
	player.definir_limites_camera(mapa.obter_limites())

	for filho: Node in npcs.get_children():
		if filho is Npc:
			(filho as Npc).conversa_pedida.connect(_ao_pedir_conversa)
	caixa.terminou.connect(_ao_terminar_conversa)


func _ao_pedir_conversa(npc: Npc) -> void:
	if caixa.aberta:
		return
	npc_falando = npc
	player.travar(true)
	caixa.abrir(npc.nome, npc.comecar_conversa())


func _ao_terminar_conversa() -> void:
	player.travar(false)
	if npc_falando != null:
		npc_falando.terminar_conversa()
		npc_falando = null
