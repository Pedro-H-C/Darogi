extends Node2D
## Cena principal do Capítulo 1: junta o mapa, o jogador, a história e a interface.
## Quem decide O QUE aparece QUANDO são as Etapas (dentro de Capitulo), lendo as
## flags do autoload Historia. A Main só liga as peças e reage às flags.
## Árvore esperada:
##   Main (Node2D, y_sort_enabled)
##   ├── CanvasModulate  (escurece/tinge tudo: clima dark fantasy)
##   ├── Clareira        (instância de clareira.tscn)
##   ├── Player          (instância de player.tscn)
##   ├── Capitulo (Node2D, y_sort_enabled)
##   │   └── Etapas (cada uma com NPCs, inimigos e objetos daquele momento)
##   ├── Inimigos (Node2D, y_sort_enabled)  (inimigos criados durante o jogo, ex.: Tomas Brotado)
##   ├── CaixaDialogo    (instância de caixa_dialogo.tscn)
##   ├── Hud             (instância de hud.tscn: corações de vida)
##   └── TelaPreta       (instância de tela_preta.tscn: abertura e fim)

## Segundos entre a morte do Coveiro e o recomeço (no último marco da história).
@export var espera_ao_morrer: float = 1.0
@export var falas_abertura: Array[String] = [
	"Terra na boca.",
	"Ossos sob as costas.",
	"Você não lembra de ter morrido.",
]

@onready var mapa: Clareira = $Clareira
@onready var player: Player = $Player
@onready var inimigos: Node2D = $Inimigos
@onready var caixa: CaixaDialogo = $CaixaDialogo
@onready var hud: Hud = $Hud
@onready var tela: TelaPreta = $TelaPreta

## Quem está falando agora (null = ninguém).
var npc_falando: Npc = null
## true enquanto uma ação longa acontece (cavar, transformar): impede começar outra.
var _ocupado: bool = false


func _ready() -> void:
	# A Main conhece todo mundo, então é ela quem liga um ao outro.
	player.definir_limites_camera(mapa.obter_limites())

	# Os NPCs, inimigos e objetos se colocam em grupos no _ready deles.
	# get_nodes_in_group é como uma lista global de "todos os X".
	for no: Node in get_tree().get_nodes_in_group("npcs"):
		(no as Npc).conversa_pedida.connect(_ao_pedir_conversa)
	for no: Node in get_tree().get_nodes_in_group("inimigos"):
		_ligar_inimigo(no as Inimigo)
	for no: Node in get_tree().get_nodes_in_group("interagiveis"):
		(no as Interagivel).usado.connect(_ao_usar_objeto)
	caixa.terminou.connect(_ao_terminar_conversa)
	Historia.flag_marcada.connect(_ao_marcar_flag)

	# Corações: desenha a vida inicial e, depois, redesenha a cada mudança.
	hud.mostrar_vida(player.vida_atual(), player.vida_maxima())
	player.vida_mudou.connect(hud.mostrar_vida)
	player.morreu.connect(_ao_player_morrer)

	_restaurar_historia()
	if not Historia.tem("viu_abertura"):
		_tocar_abertura()


## Deixa a fase do jeito que a história está (importante depois de morrer).
func _restaurar_historia() -> void:
	player.tem_pa = Historia.tem("ganhou_pa")
	if Historia.tem("pegou_lanterna"):
		player.acender_lanterna()
	if Historia.ponto_renascer != Vector2.ZERO:
		player.global_position = Historia.ponto_renascer
	# NPC que já virou inimigo: troca de novo (o inimigo sabe se já foi sepultado).
	for no: Node in get_tree().get_nodes_in_group("npcs"):
		var npc: Npc = no as Npc
		if npc.vira_inimigo != null and Historia.tem("virou:" + npc.name):
			_trocar_por_inimigo(npc)


func _tocar_abertura() -> void:
	player.travar(true)
	await tela.mostrar(falas_abertura, true)
	Historia.marcar("viu_abertura")
	player.travar(false)


## Reações da Main a momentos da história.
func _ao_marcar_flag(nome: String) -> void:
	# Checkpoint: todo marco da história vira o ponto de renascer.
	Historia.ponto_renascer = player.global_position
	match nome:
		"ganhou_pa":
			player.tem_pa = true
		"pegou_lanterna":
			player.acender_lanterna()
		"fim_capitulo_1":
			_terminar_capitulo()


# ---------------------------------------------------------------- conversas

func _ao_pedir_conversa(npc: Npc) -> void:
	if caixa.aberta or _ocupado:
		return
	npc_falando = npc
	player.travar(true)
	caixa.abrir(npc.nome, npc.comecar_conversa())


func _ao_terminar_conversa() -> void:
	player.travar(false)
	if npc_falando == null:
		return
	var npc: Npc = npc_falando
	npc_falando = null
	npc.terminar_conversa()
	# Primeira conversa que muda a história (ex.: Tomas entrega a pá).
	if npc.flag_ao_conversar != "" and not Historia.tem(npc.flag_ao_conversar):
		Historia.marcar(npc.flag_ao_conversar)
		if not npc.mensagem_ao_conversar.is_empty():
			player.travar(true)
			caixa.abrir("", npc.mensagem_ao_conversar)
	elif npc.deve_virar_inimigo():
		_transformar_em_inimigo(npc)


## O NPC treme, diz as últimas palavras e é trocado por um inimigo.
func _transformar_em_inimigo(npc: Npc) -> void:
	_ocupado = true
	player.travar(true)
	await npc.convulsionar()
	if not npc.falas_ao_virar.is_empty():
		caixa.abrir(npc.nome, npc.falas_ao_virar)
		await caixa.terminou
	Historia.marcar("virou:" + npc.name)
	_trocar_por_inimigo(npc)
	_ocupado = false
	player.travar(false)


func _trocar_por_inimigo(npc: Npc) -> void:
	# instantiate() = criar um objeto novo a partir da "planta" (a cena),
	# como chamar Inimigo() de uma classe no Python.
	var inimigo: Inimigo = npc.vira_inimigo.instantiate() as Inimigo
	inimigos.add_child(inimigo)
	inimigo.global_position = npc.global_position
	_ligar_inimigo(inimigo)
	npc.queue_free()  # remove o NPC da cena (no fim do frame)


# ---------------------------------------------------------------- sepultar

func _ligar_inimigo(inimigo: Inimigo) -> void:
	inimigo.sepultamento_pedido.connect(_ao_pedir_sepultamento)


## Coordena o sepultamento, um passo depois do outro.
## "await" pausa ESTA função até o passo acabar, sem travar o jogo.
func _ao_pedir_sepultamento(inimigo: Inimigo) -> void:
	if caixa.aberta or _ocupado or not player.esta_vivo():
		return
	_ocupado = true
	player.travar(true)
	inimigo.comecar_sepultamento()
	await player.cavar(inimigo.global_position)
	if not player.esta_vivo():
		return  # morreu cavando: a fase vai recomeçar
	inimigo.ser_sepultado()
	Historia.sepultados += 1
	if inimigo.id != "":
		Historia.marcar("sepultado:" + inimigo.id)
	_ocupado = false
	_mostrar_ou_soltar("Memória", inimigo.memoria)


# ---------------------------------------------------------------- objetos

func _ao_usar_objeto(objeto: Interagivel) -> void:
	if caixa.aberta or _ocupado or not player.esta_vivo():
		return
	if not objeto.pode_usar():
		if not objeto.falas_sem_requisito.is_empty():
			player.travar(true)
			caixa.abrir(objeto.nome_falante, objeto.falas_sem_requisito)
		return
	_ocupado = true
	player.travar(true)
	if objeto.cavar_ao_usar:
		await player.cavar(objeto.global_position)
		Historia.sepultados += 1
	objeto.marcar_usado()
	Historia.marcar(objeto.flag_ao_usar)
	_ocupado = false
	if objeto.flag_ao_usar != "fim_capitulo_1":
		_mostrar_ou_soltar(objeto.nome_falante, objeto.falas)


## Abre a caixa com as falas; se não houver falas, só solta o player.
## (Quando a caixa fecha, _ao_terminar_conversa solta o player.)
func _mostrar_ou_soltar(nome: String, falas: Array[String]) -> void:
	if falas.is_empty():
		player.travar(false)
	else:
		caixa.abrir(nome, falas)


# ---------------------------------------------------------------- fim e morte

func _terminar_capitulo() -> void:
	player.travar(true)
	var fim: Array[String] = [
		"Fim do Capítulo 1: O Coveiro Acorda",
		"Mortos sepultados: %d" % Historia.sepultados,
		"A estrada norte leva ao Acampamento da Vigília.",
		"(continua)",
	]
	await tela.mostrar(fim, false)


## Morrer recarrega a fase. A Historia (autoload) não é recarregada,
## então o Coveiro volta no último marco, com o que já conquistou.
func _ao_player_morrer() -> void:
	await get_tree().create_timer(espera_ao_morrer).timeout
	get_tree().reload_current_scene()
