extends StaticBody2D
## Boneco de palha para testar o golpe. Quando a vida acaba, ele tomba
## e se levanta sozinho depois de alguns segundos.
## Árvore esperada:
##   BonecoTreino (StaticBody2D)   camada 1 (mundo): o jogador esbarra nele
##   ├── Sombra (Sprite2D)
##   ├── Sprite2D                  (origem nos pés, para balançar a partir da base)
##   ├── CollisionShape2D          (pés)
##   ├── AreaDano                  camada 7 (alvo_inimigo): onde a pá acerta
##   │   └── CollisionShape2D
##   └── Vida (Node)               (componente vida.gd)

## Segundos caído antes de levantar.
@export var tempo_caido: float = 2.0

@onready var sprite: Sprite2D = $Sprite2D
@onready var area_dano: AreaDano = $AreaDano
@onready var vida: Vida = $Vida


func _ready() -> void:
	area_dano.golpeado.connect(_ao_ser_golpeado)
	vida.ferido.connect(_ao_ser_ferido)
	vida.morreu.connect(_ao_cair)


func _ao_ser_golpeado(dano: int, origem: Vector2) -> void:
	vida.receber_dano(dano, origem)


func _ao_ser_ferido(dano: int, origem: Vector2) -> void:
	print("Boneco: -", dano, " (vida ", vida.atual, "/", vida.maximo, ")")
	# Tween = anima uma propriedade de A até B num tempo, sem AnimationPlayer.
	# No Pygame você faria isso à mão, somando um pouco a cada frame.
	sprite.modulate = Color(1.0, 0.45, 0.45)  # fica vermelho...
	var piscar: Tween = create_tween()
	piscar.tween_property(sprite, "modulate", Color.WHITE, 0.2)  # ...e volta
	if vida.esta_morto():
		return  # quem anima a queda é _ao_cair
	# Balança para o lado contrário de quem bateu.
	var lado: float = 1.0 if global_position.x >= origem.x else -1.0
	var balanco: Tween = create_tween()
	balanco.tween_property(sprite, "rotation", 0.3 * lado, 0.06)
	balanco.tween_property(sprite, "rotation", -0.15 * lado, 0.12)
	balanco.tween_property(sprite, "rotation", 0.0, 0.12)


func _ao_cair() -> void:
	print("Boneco: caiu!")
	# Enquanto está no chão, a pá não acerta mais nele.
	area_dano.set_deferred("monitorable", false)
	var queda: Tween = create_tween()
	queda.tween_property(sprite, "rotation", 1.45, 0.35) \
		.set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	# create_timer = um cronômetro descartável. await espera ele tocar.
	await get_tree().create_timer(tempo_caido).timeout
	var subida: Tween = create_tween()
	subida.tween_property(sprite, "rotation", 0.0, 0.4).set_trans(Tween.TRANS_BACK)
	await subida.finished
	vida.restaurar()
	area_dano.monitorable = true
	print("Boneco: levantou")
