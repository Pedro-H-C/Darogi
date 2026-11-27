class_name Hud
extends CanvasLayer
## Interface fixa na tela (por enquanto, só os corações de vida).
## Árvore esperada:
##   Hud (CanvasLayer)                 ← este script
##   └── Margem (MarginContainer)      (canto superior esquerdo)
##       └── Coracoes (HBoxContainer)  (os corações são criados pelo código)

# preload carrega a imagem uma vez, quando o script carrega.
# É o pygame.image.load() feito antes do jogo começar.
const CORACAO_CHEIO: Texture2D = preload("res://assets/Imagens/UI/coracao_cheio.png")
const CORACAO_VAZIO: Texture2D = preload("res://assets/Imagens/UI/coracao_vazio.png")
const TAMANHO_CORACAO: Vector2 = Vector2(27, 24)  # imagem 9x8 em escala 3

@onready var coracoes: HBoxContainer = $Margem/Coracoes


## Redesenha os corações. Quem chama é a Main, quando o player avisa que a vida mudou.
func mostrar_vida(atual: int, maximo: int) -> void:
	for antigo: Node in coracoes.get_children():
		antigo.queue_free()
	for i: int in maximo:
		var icone: TextureRect = TextureRect.new()
		icone.texture = CORACAO_CHEIO if i < atual else CORACAO_VAZIO
		icone.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icone.custom_minimum_size = TAMANHO_CORACAO
		coracoes.add_child(icone)
