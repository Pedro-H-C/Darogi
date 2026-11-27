class_name CaixaDialogo
extends CanvasLayer
## Caixa de diálogo na parte de baixo da tela, com o texto aparecendo letra por letra.
## CanvasLayer desenha por cima do jogo e não se mexe com a câmera
## (no Pygame seria desenhar a interface por último, em coordenadas de tela).
## Árvore esperada:
##   CaixaDialogo (CanvasLayer)        ← este script
##   └── Painel (PanelContainer)       (o fundo escuro com borda)
##       └── Margem (MarginContainer)
##           └── Coluna (VBoxContainer)
##               ├── Nome (Label)      (quem fala)
##               ├── Texto (Label)     (a fala)
##               └── Seta (Label)      ("▼": aparece quando dá para avançar)

## Avisa quem abriu a caixa (a Main) que a conversa acabou. "Sinal para cima".
signal terminou

## Velocidade do efeito de máquina de escrever.
@export var letras_por_segundo: float = 40.0

@onready var painel: PanelContainer = $Painel
@onready var nome: Label = $Painel/Margem/Coluna/Nome
@onready var texto: Label = $Painel/Margem/Coluna/Texto
@onready var seta: Label = $Painel/Margem/Coluna/Seta

var aberta: bool = false
var _falas: Array[String] = []
var _indice: int = 0
var _letras: float = 0.0  # float porque cresce aos pouquinhos a cada frame


func _ready() -> void:
	painel.hide()


## Abre a caixa e mostra a primeira fala. Quem chama é a Main ("chame para baixo").
func abrir(nome_falante: String, falas: Array[String]) -> void:
	if falas.is_empty():
		return
	_falas = falas
	_indice = 0
	nome.text = nome_falante
	aberta = true
	painel.show()
	_mostrar_fala()


func _process(delta: float) -> void:
	if not aberta or _terminou_de_escrever():
		return
	_letras += letras_por_segundo * delta
	# visible_characters corta o texto: só as N primeiras letras aparecem.
	texto.visible_characters = int(_letras)
	if _terminou_de_escrever():
		seta.show()


# _unhandled_input recebe teclas que ninguém "consumiu" antes
# (é o seu "for event in pygame.event.get()", mas a engine distribui).
func _unhandled_input(event: InputEvent) -> void:
	if not aberta or not event.is_action_pressed("interagir"):
		return
	# Consome a tecla: assim o mesmo aperto não chega no NPC e reabre a conversa.
	get_viewport().set_input_as_handled()
	if not _terminou_de_escrever():
		texto.visible_characters = -1  # -1 = mostra tudo de uma vez
		seta.show()
		return
	_indice += 1
	if _indice < _falas.size():
		_mostrar_fala()
	else:
		_fechar()


func _mostrar_fala() -> void:
	texto.text = _falas[_indice]
	texto.visible_characters = 0
	_letras = 0.0
	seta.hide()


func _terminou_de_escrever() -> bool:
	return texto.visible_characters == -1 \
		or texto.visible_characters >= texto.get_total_character_count()


func _fechar() -> void:
	aberta = false
	painel.hide()
	terminou.emit()
