class_name Player
extends CharacterBody2D
## Jogador: movimento em 8 direções com uma máquina de estados simples.
## Árvore esperada:
##   Player (CharacterBody2D)
##   ├── Sprite2D           (visual; offset para a origem ficar nos pés)
##   ├── CollisionShape2D   (círculo pequeno nos pés)
##   └── Camera2D           (segue o jogador por ser filha dele)

## Estados possíveis. É como as constantes IDLE = 0, WALK = 1 que você
## usaria no Pygame, mas com tipo próprio.
enum Estado { PARADO, ANDANDO }

## @export mostra a variável no Inspector: dá para ajustar sem mexer no código.
@export var velocidade: float = 160.0

var estado: Estado = Estado.PARADO

# $Sprite2D é um atalho para get_node("Sprite2D"), um nó FILHO.
# Pegar filhos é permitido ("chame para baixo"). @onready espera o nó existir.
@onready var sprite: Sprite2D = $Sprite2D
@onready var camera: Camera2D = $Camera2D


# Chamada pela engine 60x por segundo, como o update dentro do seu
# "while running:" no Pygame. O loop é da engine, não seu.
func _physics_process(_delta: float) -> void:
	# Vetor já normalizado: a diagonal não fica mais rápida.
	var direcao: Vector2 = Input.get_vector(
		"mover_esquerda", "mover_direita", "mover_cima", "mover_baixo"
	)

	match estado:  # o "switch" do GDScript
		Estado.PARADO:
			if direcao != Vector2.ZERO:
				estado = Estado.ANDANDO
		Estado.ANDANDO:
			if direcao == Vector2.ZERO:
				estado = Estado.PARADO

	velocity = direcao * velocidade
	move_and_slide()  # move, aplica o delta e resolve as colisões sozinho

	_virar_sprite(direcao.x)


## Impede a câmera de mostrar o "vazio" fora do mapa.
## Quem chama é a Main, que conhece o mapa (o player não precisa conhecer).
func definir_limites_camera(limites: Rect2) -> void:
	camera.limit_left = int(limites.position.x)
	camera.limit_top = int(limites.position.y)
	camera.limit_right = int(limites.end.x)
	camera.limit_bottom = int(limites.end.y)


## Espelha o sprite para olhar para o lado em que anda.
## O desenho original olha para a direita.
func _virar_sprite(direcao_x: float) -> void:
	if direcao_x != 0.0:
		sprite.flip_h = direcao_x < 0.0
