class_name Player
extends CharacterBody2D
## Jogador (o Coveiro): movimento em 8 direções, golpe de pá e vida,
## controlados por uma máquina de estados simples.
## Árvore esperada:
##   Player (CharacterBody2D)   camada 2 (player); colide com 1 (mundo) e 3 (inimigos)
##   ├── Sombra (Sprite2D)      (elipse escura no chão)
##   ├── Sprite2D               (folha com 8 direções: hframes = 8)
##   ├── CollisionShape2D       (círculo pequeno nos pés)
##   ├── Golpe (Area2D)         camada 4 (golpe_player); procura a 7 (alvo_inimigo)
##   │   ├── Forma (CollisionShape2D)   (desligada; a animação liga no golpe)
##   │   └── Arco (Sprite2D)            (o rastro branco do golpe)
##   ├── AreaDano               camada 6 (alvo_player): onde os inimigos acertam
##   │   └── CollisionShape2D
##   ├── Vida (Node)            (componente vida.gd)
##   ├── Recarga (Timer)        (pausa curta entre um golpe e outro)
##   ├── Luz (PointLight2D)     (a Lanterna; desligada até você pegá-la)
##   ├── Camera2D               (segue o jogador por ser filha dele)
##   └── AnimationPlayer        (animações "parado", "andar", "atacar" e "cavar")

## A vida mudou: a Main repassa para os corações da tela ("sinal para cima").
signal vida_mudou(atual: int, maximo: int)
## A animação de morte terminou: a Main decide o que fazer (reiniciar, tela de fim...).
signal morreu

## Estados possíveis. É como as constantes IDLE = 0, WALK = 1 que você
## usaria no Pygame, mas com tipo próprio.
enum Estado { PARADO, ANDANDO, ATACANDO, CAVANDO, MORTO }

## @export mostra a variável no Inspector: dá para ajustar sem mexer no código.
@export var velocidade: float = 160.0
## Quanto de vida cada golpe de pá tira.
@export var dano: int = 1
## Velocidade com que ele é jogado para trás ao apanhar.
@export var forca_empurrao: float = 280.0

var estado: Estado = Estado.PARADO
## Falso durante conversas e cenas: as teclas de movimento e ataque são ignoradas.
var pode_mover: bool = true
## Sem a pá, não há golpe. A Main liga quando o Tomas entrega a pá.
var tem_pa: bool = false
## Para onde ele está virado. Guarda o último lado em que andou.
var direcao_olhar: Vector2 = Vector2.DOWN
## Vira true quando a tecla de ataque desce; a física "gasta" o pedido no próximo frame.
var _ataque_pedido: bool = false
## Velocidade extra do empurrão; diminui sozinha até zero.
var _empurrao: Vector2 = Vector2.ZERO
var _tween_ferido: Tween = null

# $Sprite2D é um atalho para get_node("Sprite2D"), um nó FILHO.
# Pegar filhos é permitido ("chame para baixo"). @onready espera o nó existir.
@onready var sprite: Sprite2D = $Sprite2D
@onready var camera: Camera2D = $Camera2D
@onready var animacao: AnimationPlayer = $AnimationPlayer
@onready var golpe: Area2D = $Golpe
@onready var forma_golpe: CollisionShape2D = $Golpe/Forma
@onready var arco: Sprite2D = $Golpe/Arco
@onready var area_dano: AreaDano = $AreaDano
@onready var vida: Vida = $Vida
@onready var recarga: Timer = $Recarga
@onready var luz: PointLight2D = $Luz


func _ready() -> void:
	# A área do golpe avisa quando encosta em algo da camada alvo_inimigo.
	golpe.area_entered.connect(_ao_acertar)
	# A animação avisa quando termina (só as que não repetem, como "atacar").
	animacao.animation_finished.connect(_ao_terminar_animacao)
	# Corpo atingido -> componente de vida -> reações.
	area_dano.golpeado.connect(_ao_ser_golpeado)
	vida.ferido.connect(_ao_ser_ferido)
	vida.morreu.connect(_ao_morrer)
	# Liga um sinal direto em outro: quando a Vida emite "mudou",
	# o Player emite "vida_mudou" com os mesmos valores.
	vida.mudou.connect(vida_mudou.emit)


# Chamada pela engine 60x por segundo, como o update dentro do seu
# "while running:" no Pygame. O loop é da engine, não seu.
func _physics_process(delta: float) -> void:
	# Vetor já normalizado: a diagonal não fica mais rápida.
	var direcao: Vector2 = Input.get_vector(
		"mover_esquerda", "mover_direita", "mover_cima", "mover_baixo"
	)
	if not pode_mover:
		direcao = Vector2.ZERO  # a máquina de estados volta sozinha para PARADO

	match estado:  # o "switch" do GDScript
		Estado.PARADO:
			if _quer_atacar():
				_mudar_estado(Estado.ATACANDO)
			elif direcao != Vector2.ZERO:
				_mudar_estado(Estado.ANDANDO)
		Estado.ANDANDO:
			if _quer_atacar():
				_mudar_estado(Estado.ATACANDO)
			elif direcao == Vector2.ZERO:
				_mudar_estado(Estado.PARADO)
		Estado.ATACANDO:
			# Pés fincados durante o golpe. Quem tira deste estado
			# é o fim da animação (_ao_terminar_animacao).
			direcao = Vector2.ZERO
		Estado.CAVANDO, Estado.MORTO:
			direcao = Vector2.ZERO

	velocity = direcao * velocidade + _empurrao
	# move_toward aproxima de zero um pouco por frame: o empurrão "freia" sozinho.
	_empurrao = _empurrao.move_toward(Vector2.ZERO, 1500.0 * delta)
	move_and_slide()  # move, aplica o delta e resolve as colisões sozinho

	# Parado, ele continua olhando para o último lado em que andou.
	if direcao != Vector2.ZERO:
		direcao_olhar = direcao
		sprite.frame = Direcoes.indice(direcao_olhar, sprite.hframes)

	# Pisca enquanto está invulnerável (aparece e some a cada 70 ms).
	var piscando: bool = vida.esta_invulneravel() and estado != Estado.MORTO
	sprite.visible = not piscando or int(Time.get_ticks_msec() / 70.0) % 2 == 0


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


## Vira para "ponto", toca a animação de cavar e só "volta" quando ela acabar.
## Quem chama usa await: await player.cavar(posicao_do_corpo)
func cavar(ponto: Vector2) -> void:
	var direcao: Vector2 = global_position.direction_to(ponto)
	if direcao != Vector2.ZERO:
		direcao_olhar = direcao
		sprite.frame = Direcoes.indice(direcao_olhar, sprite.hframes)
	_mudar_estado(Estado.CAVANDO)
	await animacao.animation_finished
	# Se ele morreu no meio (um inimigo atacou), não "ressuscita" aqui.
	if estado == Estado.CAVANDO:
		_mudar_estado(Estado.PARADO)


## Liga a luz quente em volta do Coveiro. Quem chama é a Main (pegou a Lanterna).
func acender_lanterna() -> void:
	luz.enabled = true


## Os inimigos perguntam isso para não continuar atacando um corpo.
func esta_vivo() -> bool:
	return estado != Estado.MORTO


## Para a Main montar os corações no começo da fase.
func vida_atual() -> int:
	return vida.atual


func vida_maxima() -> int:
	return vida.maximo


## Toda troca de estado passa por aqui. Assim, o que acontece ao
## "entrar" num estado (tocar a animação) fica num lugar só.
func _mudar_estado(novo: Estado) -> void:
	estado = novo
	match estado:
		Estado.PARADO:
			animacao.play("parado")
		Estado.ANDANDO:
			animacao.play("andar")
		Estado.ATACANDO:
			# Gira a área do golpe inteira para o lado em que ele olha.
			# A forma e o arco são filhos dela, então giram junto.
			golpe.rotation = direcao_olhar.angle()
			animacao.play("atacar")
		Estado.CAVANDO:
			animacao.play("cavar")
		Estado.MORTO:
			_animar_morte()


# _unhandled_input recebe cada aperto uma única vez (segurar a tecla não repete)
# e só se a interface não usou o clique antes. Aqui só anotamos o pedido:
# quem decide se dá para atacar é a máquina de estados, na física.
func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("atacar"):
		_ataque_pedido = true


## Gasta o pedido de ataque. Se não der para atacar agora (conversa, recarga),
## o pedido é descartado, para o golpe não sair "atrasado" depois.
func _quer_atacar() -> bool:
	if not _ataque_pedido:
		return false
	_ataque_pedido = false
	return tem_pa and pode_mover and recarga.is_stopped()


func _ao_terminar_animacao(nome: StringName) -> void:
	if nome == &"atacar" and estado == Estado.ATACANDO:
		recarga.start()
		_mudar_estado(Estado.PARADO)


## A pá encostou numa AreaDano: entrega o golpe e ela avisa o próprio dono.
func _ao_acertar(area: Area2D) -> void:
	if area is AreaDano:
		(area as AreaDano).receber_golpe(dano, global_position)


## Algo acertou o corpo do Coveiro. A Vida decide se o dano pega
## (pode estar invulnerável ou já morto).
func _ao_ser_golpeado(dano_recebido: int, origem: Vector2) -> void:
	vida.receber_dano(dano_recebido, origem)


## O dano pegou: empurra para longe de quem bateu e pisca em vermelho.
func _ao_ser_ferido(_dano: int, origem: Vector2) -> void:
	_empurrao = (global_position - origem).normalized() * forca_empurrao
	if _tween_ferido != null:
		_tween_ferido.kill()
	sprite.modulate = Color(1.0, 0.35, 0.35)
	_tween_ferido = create_tween()
	_tween_ferido.tween_property(sprite, "modulate", Color.WHITE, 0.25)


func _ao_morrer() -> void:
	_mudar_estado(Estado.MORTO)


func _animar_morte() -> void:
	animacao.stop()
	# set_deferred: mudar colisões no meio do cálculo da física dá erro,
	# então pedimos para a engine fazer isso no fim do frame.
	forma_golpe.set_deferred("disabled", true)
	area_dano.set_deferred("monitorable", false)
	arco.hide()
	if _tween_ferido != null:
		_tween_ferido.kill()
	sprite.visible = true
	# Afunda e escurece até sumir. set_parallel: as duas animações ao mesmo tempo.
	var queda: Tween = create_tween().set_parallel(true)
	queda.tween_property(sprite, "scale", Vector2(2.6, 0.5), 0.6)
	queda.tween_property(sprite, "modulate", Color(0.4, 0.05, 0.05, 0.0), 0.8)
	await queda.finished  # espera a animação acabar, como um "sleep" que não trava o jogo
	morreu.emit()
