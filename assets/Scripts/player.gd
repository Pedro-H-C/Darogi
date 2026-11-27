class_name Player
extends CharacterBody2D
## Jogador (o Coveiro): movimento em 8 direções com uma máquina de estados simples.
## Árvore esperada:
##   Player (CharacterBody2D)
##   ├── Sombra (Sprite2D)      (elipse escura no chão)
##   ├── Sprite2D               (folha com 8 direções: hframes = 8)
##   ├── CollisionShape2D       (círculo pequeno nos pés)
##   ├── Camera2D               (segue o jogador por ser filha dele)
##   └── AnimationPlayer        (animações "parado" e "andar")

## Estados possíveis. É como as constantes IDLE = 0, WALK = 1 que você
## usaria no Pygame, mas com tipo próprio.
enum Estado { PARADO, ANDANDO }

## @export mostra a variável no Inspector: dá para ajustar sem mexer no código.
@export var velocidade: float = 160.0

var estado: Estado = Estado.PARADO
## Falso durante conversas e cenas: as teclas de movimento são ignoradas.
var pode_mover: bool = true

# $Sprite2D é um atalho para get_node("Sprite2D"), um nó FILHO.
# Pegar filhos é permitido ("chame para baixo"). @onready espera o nó existir.
@onready var sprite: Sprite2D = $Sprite2D
@onready var camera: Camera2D = $Camera2D
@onready var animacao: AnimationPlayer = $AnimationPlayer


# Chamada pela engine 60x por segundo, como o update dentro do seu
# "while running:" no Pygame. O loop é da engine, não seu.
func _physics_process(_delta: float) -> void:
	# Vetor já normalizado: a diagonal não fica mais rápida.
	var direcao: Vector2 = Input.get_vector(
		"mover_esquerda", "mover_direita", "mover_cima", "mover_baixo"
	)
	if not pode_mover:
		direcao = Vector2.ZERO  # a máquina de estados volta sozinha para PARADO

	match estado:  # o "switch" do GDScript
		Estado.PARADO:
			if direcao != Vector2.ZERO:
				_mudar_estado(Estado.ANDANDO)
		Estado.ANDANDO:
			if direcao == Vector2.ZERO:
				_mudar_estado(Estado.PARADO)

	velocity = direcao * velocidade
	move_and_slide()  # move, aplica o delta e resolve as colisões sozinho

	# Parado, ele continua olhando para o último lado em que andou.
	if direcao != Vector2.ZERO:
		sprite.frame = Direcoes.indice(direcao, sprite.hframes)


## Impede a câmera de mostrar o "vazio" fora do mapa.
## Quem chama é a Main, que conhece o mapa (o player não precisa conhecer).
func definir_limites_camera(limites: Rect2) -> void:
	camera.limit_left = int(limites.position.x)
	camera.limit_top = int(limites.position.y)
	camera.limit_right = int(limites.end.x)
	camera.limit_bottom = int(limites.end.y)


## Trava ou solta o movimento. Quem chama é a Main (ex.: ao abrir um diálogo).
func travar(travado: bool) -> void:
	pode_mover = not travado


## Toda troca de estado passa por aqui. Assim, o que acontece ao
## "entrar" num estado (tocar a animação) fica num lugar só.
func _mudar_estado(novo: Estado) -> void:
	estado = novo
	match estado:
		Estado.PARADO:
			animacao.play("parado")
		Estado.ANDANDO:
			animacao.play("andar")
