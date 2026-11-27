class_name Inimigo
extends CharacterBody2D
## Inimigo de corpo a corpo com IA simples, feita com máquina de estados:
##   PARADO ──(vê o player)──> PERSEGUINDO ──(chegou perto)──> PREPARANDO
##   PREPARANDO ──(tempo)──> ATACANDO ──(tempo)──> RECUPERANDO ──(tempo)──> PERSEGUINDO
##   qualquer estado ──(apanhou)──> FERIDO ──(tempo)──> PERSEGUINDO
##   qualquer estado ──(vida zerou)──> MORTO  (o corpo fica no chão)
## O mesmo script serve para outras criaturas: é só mudar os números no Inspector.
## Árvore esperada:
##   Inimigo (CharacterBody2D)   camada 3 (inimigos); colide com 1, 2 e 3
##   ├── Sombra (Sprite2D)
##   ├── Visual (AnimatedSprite2D)        (animação "parado"; desenho olhando para a direita)
##   ├── Alerta (Sprite2D)                ("!" sobre a cabeça enquanto prepara o golpe)
##   ├── CollisionShape2D                 (pés)
##   ├── AreaDano                         camada 7 (alvo_inimigo): onde a pá acerta
##   │   └── CollisionShape2D
##   ├── Golpe (Area2D)                   camada 5 (golpe_inimigo); procura a 6 (alvo_player)
##   │   └── Forma (CollisionShape2D)     (desligada; liga só durante a investida)
##   ├── Visao (Area2D)                   procura a camada 2 (player)
##   │   └── CollisionShape2D             (raio em que ele nota o jogador)
##   ├── Vida (Node)
##   ├── AreaSepultar (Area2D)            procura a camada 2; só liga depois da morte
##   │   └── CollisionShape2D
##   ├── Aviso (Label)                    ("[E] Sepultar", escondido)
##   └── Cova (Sprite2D)                  (monte de terra com cruz, escondido)

## Avisa a Main que morreu.
signal morreu(inimigo: Inimigo)
## O player apertou E perto do corpo. Quem coordena o sepultamento é a Main.
signal sepultamento_pedido(inimigo: Inimigo)

enum Estado { PARADO, PERSEGUINDO, PREPARANDO, ATACANDO, RECUPERANDO, FERIDO, MORTO }

@export_group("Movimento")
@export var velocidade: float = 85.0
## Se o player se afastar mais que isso, ele desiste e para.
@export var distancia_desistir: float = 320.0

@export_group("Ataque")
@export var dano: int = 1
## Distância em que ele para de andar e começa a preparar o golpe.
@export var alcance_ataque: float = 38.0
## Tempo "avisando" antes de atacar (fica laranja). É a sua chance de reagir.
@export var tempo_preparo: float = 0.45
## Duração da investida, com o golpe ligado.
@export var tempo_ataque: float = 0.18
@export var velocidade_investida: float = 230.0
## Pausa depois do golpe: a melhor hora para bater nele.
@export var tempo_recuperacao: float = 0.7

@export_group("Ao apanhar")
## Tempo tonto depois de levar um golpe (interrompe o ataque dele).
@export var tempo_atordoado: float = 0.3
@export var forca_empurrao: float = 260.0

@export_group("Sepultar")
## Fragmento de memória mostrado ao sepultar (uma fala por página da caixa).
@export var memoria: Array[String] = []
## Nome único deste morto na história (ex.: "tomas"). Ao ser sepultado, a flag
## "sepultado:<id>" é marcada e ele continua enterrado mesmo se a fase recarregar.
@export var id: String = ""

var estado: Estado = Estado.PARADO
## true depois de enterrado: não dá para sepultar duas vezes.
var sepultado: bool = false
var _sendo_sepultado: bool = false
var _player_perto: bool = false
var alvo: Player = null
# Quanto falta para o estado atual acabar. É o "timer" à moda Pygame:
# diminui um pouco a cada frame e, quando chega a zero, troca de estado.
var _tempo: float = 0.0
var _direcao_ataque: Vector2 = Vector2.RIGHT
var _empurrao: Vector2 = Vector2.ZERO
var _tween_cor: Tween = null

@onready var visual: AnimatedSprite2D = $Visual
@onready var alerta: Sprite2D = $Alerta
@onready var colisao: CollisionShape2D = $CollisionShape2D
@onready var area_dano: AreaDano = $AreaDano
@onready var golpe: Area2D = $Golpe
@onready var forma_golpe: CollisionShape2D = $Golpe/Forma
@onready var visao: Area2D = $Visao
@onready var vida: Vida = $Vida
@onready var area_sepultar: Area2D = $AreaSepultar
@onready var aviso: Label = $Aviso
@onready var cova: Sprite2D = $Cova


func _ready() -> void:
	golpe.area_entered.connect(_ao_acertar)
	area_dano.golpeado.connect(_ao_ser_golpeado)
	vida.ferido.connect(_ao_ser_ferido)
	vida.morreu.connect(_ao_morrer)
	area_sepultar.body_entered.connect(_ao_player_chegar)
	area_sepultar.body_exited.connect(_ao_player_sair)
	add_to_group("inimigos")  # a Main procura todos os deste grupo
	if id != "" and Historia.tem("sepultado:" + id):
		_ja_estava_sepultado()


## Já foi enterrado antes (a fase recarregou): aparece só a cova.
func _ja_estava_sepultado() -> void:
	estado = Estado.MORTO
	sepultado = true
	visual.hide()
	$Sombra.hide()
	cova.show()
	colisao.set_deferred("disabled", true)
	area_dano.set_deferred("monitorable", false)
	visao.set_deferred("monitoring", false)


func _unhandled_input(event: InputEvent) -> void:
	if not _pode_ser_sepultado() or not _player_perto:
		return
	if event.is_action_pressed("interagir"):
		get_viewport().set_input_as_handled()
		sepultamento_pedido.emit(self)


## Chamado pela Main quando o Coveiro começa a cavar.
func comecar_sepultamento() -> void:
	_sendo_sepultado = true
	_atualizar_aviso()


## Chamado pela Main quando o Coveiro termina de cavar:
## o corpo afunda e no lugar fica a cova.
func ser_sepultado() -> void:
	sepultado = true
	_sendo_sepultado = false
	_atualizar_aviso()
	area_sepultar.set_deferred("monitoring", false)
	var afundar: Tween = create_tween().set_parallel(true)
	afundar.tween_property(visual, "position:y", 10.0, 0.5)
	afundar.tween_property(visual, "modulate:a", 0.0, 0.5)
	afundar.tween_property($Sombra, "modulate:a", 0.0, 0.5)
	await afundar.finished
	# A cova "brota" do chão: começa achatada e cresce até o tamanho normal.
	cova.show()
	cova.scale = Vector2(2.0, 0.2)
	var brotar: Tween = create_tween()
	brotar.tween_property(cova, "scale", Vector2(2.0, 2.0), 0.25) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _pode_ser_sepultado() -> bool:
	return estado == Estado.MORTO and not sepultado and not _sendo_sepultado


func _ao_player_chegar(corpo: Node2D) -> void:
	if corpo is Player:
		_player_perto = true
		_atualizar_aviso()


func _ao_player_sair(corpo: Node2D) -> void:
	if corpo is Player:
		_player_perto = false
		_atualizar_aviso()


func _atualizar_aviso() -> void:
	aviso.visible = _player_perto and _pode_ser_sepultado()


func _physics_process(delta: float) -> void:
	_tempo -= delta
	var movimento: Vector2 = Vector2.ZERO

	match estado:
		Estado.PARADO:
			alvo = _procurar_player()
			if alvo != null:
				_mudar_estado(Estado.PERSEGUINDO)
		Estado.PERSEGUINDO:
			if not _alvo_valido() or _distancia_alvo() > distancia_desistir:
				alvo = null
				_mudar_estado(Estado.PARADO)
			elif _distancia_alvo() <= alcance_ataque:
				_mudar_estado(Estado.PREPARANDO)
			else:
				# Vai reto na direção do player. Se tiver uma árvore no meio,
				# ele desliza nela (não sabe desviar: isso seria navegação).
				movimento = _direcao_alvo() * velocidade
		Estado.PREPARANDO:
			if _tempo <= 0.0:
				_mudar_estado(Estado.ATACANDO)
		Estado.ATACANDO:
			movimento = _direcao_ataque * velocidade_investida
			if _tempo <= 0.0:
				_mudar_estado(Estado.RECUPERANDO)
		Estado.RECUPERANDO, Estado.FERIDO:
			if _tempo <= 0.0:
				_mudar_estado(Estado.PERSEGUINDO if _alvo_valido() else Estado.PARADO)
		Estado.MORTO:
			pass

	velocity = movimento + _empurrao
	_empurrao = _empurrao.move_toward(Vector2.ZERO, 1200.0 * delta)
	move_and_slide()

	# O desenho olha para a direita; espelha quando anda para a esquerda.
	if movimento.x != 0.0 and estado != Estado.MORTO:
		visual.flip_h = movimento.x < 0.0


## Toda troca de estado passa por aqui: o que acontece ao "entrar" em cada um.
func _mudar_estado(novo: Estado) -> void:
	estado = novo
	# O "!" só aparece enquanto ele prepara o golpe (e some se for interrompido).
	alerta.visible = estado == Estado.PREPARANDO
	match estado:
		Estado.PARADO:
			visual.speed_scale = 1.0
		Estado.PERSEGUINDO:
			visual.speed_scale = 2.2  # a mesma animação, mais rápida, parece corrida
		Estado.PREPARANDO:
			_tempo = tempo_preparo
			_direcao_ataque = _direcao_alvo()  # mira agora; depois não corrige mais
			visual.flip_h = _direcao_ataque.x < 0.0
			visual.speed_scale = 0.0
			_empurrao = -_direcao_ataque * 60.0  # recua um passinho, tomando impulso
			_pintar(Color(1.0, 0.6, 0.2), tempo_preparo)  # aviso: fica laranja
		Estado.ATACANDO:
			_tempo = tempo_ataque
			golpe.rotation = _direcao_ataque.angle()
			forma_golpe.set_deferred("disabled", false)
			visual.speed_scale = 1.0
			_pintar(Color.WHITE, 0.05)
		Estado.RECUPERANDO:
			_tempo = tempo_recuperacao
			forma_golpe.set_deferred("disabled", true)
		Estado.FERIDO:
			_tempo = tempo_atordoado
			forma_golpe.set_deferred("disabled", true)
			visual.speed_scale = 0.0
		Estado.MORTO:
			_virar_corpo()


## Procura o player dentro do raio da Visão.
func _procurar_player() -> Player:
	for corpo: Node2D in visao.get_overlapping_bodies():
		if corpo is Player and (corpo as Player).esta_vivo():
			return corpo as Player
	return null


func _alvo_valido() -> bool:
	return alvo != null and is_instance_valid(alvo) and alvo.esta_vivo()


func _distancia_alvo() -> float:
	return global_position.distance_to(alvo.global_position)


func _direcao_alvo() -> Vector2:
	return global_position.direction_to(alvo.global_position)


## Muda a cor do sprite aos poucos (vermelho ao apanhar, laranja ao preparar...).
func _pintar(cor: Color, duracao: float) -> void:
	if _tween_cor != null:
		_tween_cor.kill()
	_tween_cor = create_tween()
	_tween_cor.tween_property(visual, "modulate", cor, duracao)


## O golpe dele encostou numa AreaDano (a do player, pela camada).
func _ao_acertar(area: Area2D) -> void:
	if area is AreaDano:
		(area as AreaDano).receber_golpe(dano, global_position)


func _ao_ser_golpeado(dano_recebido: int, origem: Vector2) -> void:
	vida.receber_dano(dano_recebido, origem)


func _ao_ser_ferido(_dano: int, origem: Vector2) -> void:
	_empurrao = (global_position - origem).normalized() * forca_empurrao
	visual.modulate = Color(1.0, 0.3, 0.3)
	_pintar(Color.WHITE, 0.25)
	if not vida.esta_morto():
		_mudar_estado(Estado.FERIDO)


func _ao_morrer() -> void:
	_mudar_estado(Estado.MORTO)


## Desliga tudo e deixa o corpo caído no chão.
func _virar_corpo() -> void:
	# set_deferred: mudar colisões durante o cálculo da física dá erro.
	forma_golpe.set_deferred("disabled", true)
	colisao.set_deferred("disabled", true)          # dá para andar por cima
	area_dano.set_deferred("monitorable", false)    # a pá não acerta mais
	visao.set_deferred("monitoring", false)
	area_sepultar.set_deferred("monitoring", true)  # agora o corpo pode ser sepultado
	visual.stop()
	var lado: float = -1.0 if visual.flip_h else 1.0
	var queda: Tween = create_tween().set_parallel(true)
	queda.tween_property(visual, "rotation", PI / 2.0 * lado, 0.3) \
		.set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	queda.tween_property(visual, "modulate", Color(0.65, 0.6, 0.6), 0.6)
	morreu.emit(self)
