class_name Clareira
extends Node2D
## Mapa de teste: clareira com ruínas, trilha e lago.
## Árvore esperada:
##   Clareira (Node2D, y_sort_enabled)
##   ├── Chao        (TileMapLayer, z_index -10: sempre desenhado por baixo)
##   ├── Objetos     (Node2D, y_sort_enabled: muros, árvores, pedras... com colisão)
##   ├── Decoracao   (Node2D, y_sort_enabled: plantas e ossos, sem colisão)
##   └── Bordas      (StaticBody2D: 4 paredes invisíveis em volta do mapa)
##
## Como os nós de Y-sort estão aninhados, o Godot ordena TODOS juntos
## (objetos, decoração e o Player da Main). É o equivalente a fazer
## sprites.sort(key=lambda s: s.rect.bottom) antes de desenhar no Pygame.

@onready var chao: TileMapLayer = $Chao


## Retângulo do mapa em pixels. Quem estiver acima na árvore (a Main)
## pergunta isso ao mapa: "chame para baixo".
func obter_limites() -> Rect2:
	var celulas: Rect2i = chao.get_used_rect()  # área pintada, em tiles
	var tamanho_tile: Vector2 = Vector2(chao.tile_set.tile_size)
	return Rect2(Vector2(celulas.position) * tamanho_tile, Vector2(celulas.size) * tamanho_tile)
