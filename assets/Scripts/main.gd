extends Node2D
## Cena principal: junta o mapa e o jogador.
## Árvore esperada:
##   Main (Node2D, y_sort_enabled)
##   ├── CanvasModulate  (escurece/tinge tudo: clima dark fantasy)
##   ├── Clareira        (instância de clareira.tscn)
##   └── Player          (instância de player.tscn)

@onready var mapa: Clareira = $Clareira
@onready var player: Player = $Player


func _ready() -> void:
	# A Main conhece os dois filhos, então é ela quem liga um ao outro.
	# Nem o mapa nem o player precisam saber da existência um do outro.
	player.definir_limites_camera(mapa.obter_limites())
