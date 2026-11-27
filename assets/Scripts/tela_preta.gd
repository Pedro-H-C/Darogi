class_name TelaPreta
extends CanvasLayer
## Tela preta com frases aparecendo uma a uma (abertura e fim de capítulo).
## Árvore esperada:
##   TelaPreta (CanvasLayer)          ← este script
##   └── Fundo (ColorRect, preto, tela inteira)
##       └── Linhas (VBoxContainer, centralizado)   (os Labels são criados pelo código)

## Segundos que cada frase fica sozinha antes da próxima aparecer.
@export var tempo_por_linha: float = 2.0

@onready var fundo: ColorRect = $Fundo
@onready var linhas: VBoxContainer = $Fundo/Linhas


func _ready() -> void:
	hide()


## Mostra as frases. Use com await: await tela.mostrar([...], true)
## sumir_no_fim = false deixa a tela preta parada (ex.: fim do capítulo).
func mostrar(frases: Array[String], sumir_no_fim: bool = true) -> void:
	for antiga: Node in linhas.get_children():
		antiga.queue_free()
	fundo.modulate.a = 1.0
	show()
	for frase: String in frases:
		var rotulo: Label = Label.new()
		rotulo.text = frase
		rotulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		rotulo.add_theme_font_size_override("font_size", 26)
		rotulo.add_theme_color_override("font_color", Color(0.85, 0.8, 0.72))
		rotulo.modulate.a = 0.0
		linhas.add_child(rotulo)
		var surgir: Tween = create_tween()
		surgir.tween_property(rotulo, "modulate:a", 1.0, 0.8)
		await get_tree().create_timer(tempo_por_linha).timeout
	if sumir_no_fim:
		var sumir: Tween = create_tween()
		sumir.tween_property(fundo, "modulate:a", 0.0, 1.2)
		await sumir.finished
		hide()
