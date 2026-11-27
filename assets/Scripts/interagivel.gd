class_name Interagivel
extends Area2D
## Objeto do mapa que reage ao Coveiro: bilhete, lanterna, boneca, covinha, saída...
## Ele só avisa a Main ("sinal para cima"); a Main mostra as falas, marca a flag etc.
## Árvore esperada:
##   Interagivel (Area2D)   camada nenhuma; procura a 2 (player)  ← este script
##   ├── CollisionShape2D   (raio em que dá para usar)
##   ├── Visual (Sprite2D)  (a imagem vem do Inspector, em "textura")
##   └── Aviso (Label)      ("[E] ...", escondido)

## O player usou este objeto.
signal usado(objeto: Interagivel)

@export_group("Aparência")
@export var textura: Texture2D = null
@export var escala_visual: float = 2.0
@export var texto_aviso: String = "[E] Examinar"

@export_group("Ao usar")
## Quem "fala" na caixa (vazio = sem nome, como um aviso).
@export var nome_falante: String = ""
@export var falas: Array[String] = []
## Flag marcada ao usar (ex.: "pegou_lanterna").
@export var flag_ao_usar: String = ""
## Some depois de usado (itens que você pega).
@export var some_ao_usar: bool = false
## O Coveiro cava antes (ex.: sepultar a boneca). Conta como sepultamento.
@export var cavar_ao_usar: bool = false
## Dispara sozinho ao encostar, sem apertar E (ex.: saída do mapa).
@export var automatico: bool = false

@export_group("Requisito")
## Só funciona se esta flag existir (ex.: covinha precisa de "pegou_boneca").
@export var requer_flag: String = ""
## O que aparece se tentar usar sem o requisito.
@export var falas_sem_requisito: Array[String] = []

var usado_ja: bool = false
var _player_perto: bool = false

@onready var visual: Sprite2D = $Visual
@onready var aviso: Label = $Aviso


func _ready() -> void:
	add_to_group("interagiveis")  # a Main procura todos os deste grupo
	visual.texture = textura
	visual.scale = Vector2(escala_visual, escala_visual)
	aviso.text = texto_aviso
	body_entered.connect(_ao_entrar)
	body_exited.connect(_ao_sair)
	# Se a história já passou deste ponto (ex.: morreu e recarregou), não volta.
	if flag_ao_usar != "" and Historia.tem(flag_ao_usar) and some_ao_usar:
		_sumir()


func _unhandled_input(event: InputEvent) -> void:
	if automatico or usado_ja or not _player_perto:
		return
	if event.is_action_pressed("interagir"):
		get_viewport().set_input_as_handled()
		usado.emit(self)


func pode_usar() -> bool:
	return requer_flag == "" or Historia.tem(requer_flag)


## Chamado pela Main depois de usar.
func marcar_usado() -> void:
	if some_ao_usar:
		_sumir()


func _sumir() -> void:
	usado_ja = true
	hide()
	aviso.hide()
	set_deferred("monitoring", false)


func _ao_entrar(corpo: Node2D) -> void:
	if not corpo is Player or usado_ja:
		return
	_player_perto = true
	if automatico:
		usado.emit(self)
	else:
		aviso.show()


func _ao_sair(corpo: Node2D) -> void:
	if corpo is Player:
		_player_perto = false
		aviso.hide()
