class_name Npc
extends StaticBody2D
## NPC parado que vira o rosto para o jogador e conversa quando ele aperta E.
## Árvore esperada:
##   Npc (StaticBody2D)           ← este script
##   ├── Sombra (Sprite2D)
##   ├── Visual                   (Sprite2D com hframes OU AnimatedSprite2D)
##   ├── CollisionShape2D         (cápsula nos pés: o jogador esbarra nele)
##   ├── Percepcao (Area2D)       (raio em que ele nota o jogador)
##   │   └── CollisionShape2D
##   ├── Aviso (Label)            ("[E] Conversar", escondido no começo)
##   └── AnimationPlayer          (opcional, com a animação "parado")

## O jogador pediu para conversar. Quem escuta é a Main ("sinal para cima"):
## o NPC não sabe que a caixa de diálogo existe.
signal conversa_pedida(npc: Npc)

## Nome mostrado na caixa de diálogo.
@export var nome: String = "NPC"
## Para onde ele olha quando ninguém está perto.
@export var olhando_para: Vector2 = Vector2.DOWN
## Falas da primeira conversa (uma por "página" da caixa).
@export var falas: Array[String] = []
## Falas das conversas seguintes. Vazio = repete as primeiras.
@export var falas_depois: Array[String] = []

# Node2D é o "pai comum" de Sprite2D e AnimatedSprite2D:
# assim o mesmo script serve para os dois tipos de visual.
@onready var visual: Node2D = $Visual
@onready var percepcao: Area2D = $Percepcao
@onready var aviso: Label = $Aviso

## Quem ele está encarando agora (null = ninguém).
var alvo: Node2D = null
var conversando: bool = false
var ja_conversou: bool = false


func _ready() -> void:
	olhar_na_direcao(olhando_para)
	# Sinais da Area2D: a engine avisa quando um corpo entra ou sai do raio.
	# É como checar colliderect todo frame no Pygame, só que automático.
	percepcao.body_entered.connect(_ao_perceber)
	percepcao.body_exited.connect(_ao_perder)


func _process(_delta: float) -> void:
	if alvo != null:
		olhar_na_direcao(alvo.global_position - global_position)


func _unhandled_input(event: InputEvent) -> void:
	if alvo == null or conversando or falas.is_empty():
		return
	if event.is_action_pressed("interagir"):
		get_viewport().set_input_as_handled()
		conversa_pedida.emit(self)


## Chamado pela Main quando a caixa abre. Devolve as falas certas
## (primeira conversa ou as seguintes).
func comecar_conversa() -> Array[String]:
	conversando = true
	aviso.hide()
	var resposta: Array[String] = falas
	if ja_conversou and not falas_depois.is_empty():
		resposta = falas_depois
	ja_conversou = true
	return resposta


## Chamado pela Main quando a caixa fecha.
func terminar_conversa() -> void:
	conversando = false
	aviso.visible = alvo != null


## Troca o quadro (folha com direções) ou espelha o sprite (folha de um lado só).
func olhar_na_direcao(direcao: Vector2) -> void:
	if direcao == Vector2.ZERO:
		return
	if visual is Sprite2D:
		var sprite: Sprite2D = visual as Sprite2D
		if sprite.hframes > 1:
			sprite.frame = Direcoes.indice(direcao, sprite.hframes)
		else:
			sprite.flip_h = direcao.x < 0.0
	elif visual is AnimatedSprite2D:
		# As criaturas pequenas só têm o desenho olhando para a direita.
		(visual as AnimatedSprite2D).flip_h = direcao.x < 0.0


func _ao_perceber(corpo: Node2D) -> void:
	# A área também "vê" árvores e muros; só o Player interessa.
	if corpo is Player:
		alvo = corpo
		aviso.visible = not falas.is_empty() and not conversando


func _ao_perder(corpo: Node2D) -> void:
	if corpo == alvo:
		alvo = null
		aviso.hide()
		olhar_na_direcao(olhando_para)
