extends Node
## A memória da partida: o que já aconteceu na história.
## É um "autoload" (Projeto > Configurações > Globais): existe um só, criado
## quando o jogo abre, e acessível de qualquer script pelo nome Historia.
## Como ele NÃO faz parte da fase, continua vivo quando a fase recarrega
## (ao morrer). Por isso serve de checkpoint.
## No Pygame seria um módulo "estado.py" importado por todo mundo.
##
## "Flags" são marcas com nome, como "ganhou_pa" ou "pegou_lanterna".
## Quem faz algo acontecer marca a flag; quem depende dela escuta flag_marcada.

## Uma flag nova foi marcada.
signal flag_marcada(nome: String)

## Dicionário usado como conjunto: só a chave importa.
var flags: Dictionary = {}
## Quantos mortos o Coveiro sepultou (o final Primavera vai olhar para isso).
var sepultados: int = 0
## Onde o Coveiro renasce ao morrer. ZERO = começo da fase.
var ponto_renascer: Vector2 = Vector2.ZERO


func tem(nome: String) -> bool:
	return flags.has(nome)


## Marca uma flag (marcar de novo não faz nada).
func marcar(nome: String) -> void:
	if nome == "" or tem(nome):
		return
	flags[nome] = true
	print("[História] ", nome)
	flag_marcada.emit(nome)


## Apaga tudo (para "Novo jogo", no futuro).
func reiniciar() -> void:
	flags.clear()
	sepultados = 0
	ponto_renascer = Vector2.ZERO
