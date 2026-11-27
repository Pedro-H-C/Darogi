class_name Npc
extends StaticBody2D
## NPC parado que vira o rosto para o jogador e conversa quando ele aperta E.
## Árvore esperada:
##   Npc (StaticBody2D)           ← este script
##   ├── Sombra (Sprite2D)
##   ├── Visual                   (Sprite2D com hframes OU AnimatedSprite2D)
##   ├── CollisionShape2D         (cápsula nos pés: o jogador esbarra nele)
##   ├── Percepcao (Area2D)       (raio em que ele nota o jogador e vira o rosto)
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
## Tinta aplicada ao visual (ex.: Tomas mais doente, esverdeado).
@export var cor: Color = Color.WHITE
## Só dá para conversar a esta distância (a Percepção é maior: ele te olha antes).
@export var distancia_conversa: float = 64.0

@export_group("Ao conversar")
## Flag marcada no fim da primeira conversa (ex.: "ganhou_pa").
@export var flag_ao_conversar: String = ""
## Aviso mostrado depois dessa primeira conversa (ex.: "Você recebeu a Pá").
@export var mensagem_ao_conversar: Array[String] = []

@export_group("Virar inimigo")
## Se preenchido, depois da primeira conversa ele vira este inimigo (ex.: Tomas Brotado).
@export var vira_inimigo: PackedScene = null
## Últimas palavras, ditas enquanto se transforma.
@export var falas_ao_virar: Array[String] = []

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
	add_to_group("npcs")  # a Main procura todos os deste grupo
	visual.modulate = cor
	olhar_na_direcao(olhando_para)
	# Se a flag desta conversa já existe (morreu e a fase recarregou),
	# ele já conversou: vai direto para as "falas depois".
	if flag_ao_conversar != "" and Historia.tem(flag_ao_conversar):
		ja_conversou = true
	# Sinais da Area2D: a engine avisa quando um corpo entra ou sai do raio.
	# É como checar colliderect todo frame no Pygame, só que automático.
	percepcao.body_entered.connect(_ao_perceber)
	percepcao.body_exited.connect(_ao_perder)


func _process(_delta: float) -> void:
	if alvo != null:
		olhar_na_direcao(alvo.global_position - global_position)
	aviso.visible = _pode_conversar()


func _unhandled_input(event: InputEvent) -> void:
	if not _pode_conversar():
		return
	if event.is_action_pressed("interagir"):
		get_viewport().set_input_as_handled()
		conversa_pedida.emit(self)


func _pode_conversar() -> bool:
	return alvo != null and not conversando and not falas.is_empty() \
		and global_position.distance_to(alvo.global_position) <= distancia_conversa


## Chamado pela Main quando a caixa abre. Devolve as falas certas
## (primeira conversa ou as seguintes).
func comecar_conversa() -> Array[String]:
	conversando = true
	var resposta: Array[String] = falas
	if ja_conversou and not falas_depois.is_empty():
		resposta = falas_depois
	ja_conversou = true
	return resposta


## Chamado pela Main quando a caixa fecha.
func terminar_conversa() -> void:
	conversando = false


## true se ele deve virar inimigo agora (já conversou e tem para o que virar).
func deve_virar_inimigo() -> bool:
	return vira_inimigo != null and ja_conversou


## Treme e fica esverdeado. Quem chama usa await e espera acabar.
func convulsionar(duracao: float = 1.4) -> void:
	conversando = true  # trava novas conversas durante a transformação
	var tinta: Tween = create_tween()
	tinta.tween_property(visual, "modulate", Color(0.55, 0.85, 0.45), duracao)
	# Tremor: vai e volta para os lados várias vezes (set_loops repete o tween).
	var vezes: int = int(duracao / 0.08)
	var tremor: Tween = create_tween().set_loops(vezes)
	tremor.tween_property(visual, "position:x", 2.0, 0.04)
	tremor.tween_property(visual, "position:x", -2.0, 0.04)
	await tinta.finished
	visual.position.x = 0.0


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


func _ao_perder(corpo: Node2D) -> void:
	if corpo == alvo:
		alvo = null
		olhar_na_direcao(olhando_para)
