"""Gera cenas .tscn das peças, o TileSet do chão e a cena do mapa (clareira)."""
import json, math, os, random, sys
import numpy as np
from PIL import Image

RAIZ = "c:/darogi"
IMG = "assets/Imagens/Mapa"
CENAS = "assets/Cenas/Mapa"
pecas = json.load(open(sys.argv[1]))
INFO = {p["nome"]: p for p in pecas}

PASTA_CAT = {"muro": "Muros", "objeto": "Objetos", "lago": "Agua", "pedra": "Pedras",
             "decoracao": "Decoracao", "arvore": "Arvores", "tronco": "Troncos"}


def pascal(nome):
    return "".join(p.capitalize() for p in nome.split("_"))


def caminho_cena(nome):
    return f"{CENAS}/Objetos/{PASTA_CAT[INFO[nome]['cat']]}/{nome}.tscn"


# ---------------- colisão ----------------
# Todas as funções abaixo medem o PRÓPRIO sprite em vez de chutar proporções.
# Retornam (origem_x, origem_y, formas): a origem é o ponto do sprite que fica
# na posição do nó (usado pelo Y-sort); as formas são relativas a essa origem.
from scipy import ndimage as nd


def carrega(nome):
    return np.asarray(Image.open(f"{RAIZ}/{IMG}/objetos/{nome}.png").convert("RGBA")).astype(int)


def runs(colunas, juntar=3, minimo=4):
    """Corridas de True numa lista de colunas, juntando buracos pequenos."""
    c = np.asarray(colunas, bool)
    if juntar:
        c = c | nd.binary_closing(c, structure=np.ones(juntar + 1))
    lab, n = nd.label(c)
    res = []
    for sl in nd.find_objects(lab):
        x0, x1 = sl[0].start, sl[0].stop
        if res and x0 - res[-1][1] <= juntar:     # junta com a anterior (a borda escapa do closing)
            res[-1] = (res[-1][0], x1)
        else:
            res.append((x0, x1))
    return [q for q in res if q[1] - q[0] >= minimo]


def colisao_arvore(nome):
    """Elipse no tronco. A origem passa a ser a base do tronco (não o centro da imagem)."""
    a = carrega(nome)
    h, w = a.shape[:2]
    r, g, b, al = a[..., 0], a[..., 1], a[..., 2], a[..., 3]
    tronco = (al > 0) & (g < np.maximum(r, b) + 3)          # madeira = "não verde"
    tronco = nd.binary_closing(tronco, iterations=2)
    # largura do tronco na faixa de 68%-85% da altura (acima das raízes)
    esq, dir_ = [], []
    for y in range(int(h * 0.68), int(h * 0.85)):
        rs = runs(tronco[y], juntar=4, minimo=6)
        if rs:
            x0, x1 = max(rs, key=lambda q: q[1] - q[0])
            esq.append(x0); dir_.append(x1)
    x0, x1 = int(np.median(esq)), int(np.median(dir_))
    # base: última linha em que o tronco ainda ocupa boa parte daquela largura
    yb = max(y for y in range(int(h * 0.7), h) if tronco[y, x0:x1].mean() > 0.3)
    largura = (x1 - x0) * 1.3
    altura = max(20, largura * 0.65)
    pontos = [(math.cos(t) * largura / 2, -altura / 2 + 4 + math.sin(t) * altura / 2)
              for t in np.linspace(0, 2 * math.pi, 12, endpoint=False)]
    return (x0 + x1) // 2, yb, [("poligono", pontos)]


def colisao_muro(nome):
    """Retângulos só onde há pedra na base: arcos, portas e janelas ficam livres."""
    a = carrega(nome)
    h, w = a.shape[:2]
    pedra = (a[..., 3] > 0) & (a[..., :3].max(2) > 45)      # o "buraco" da porta é preto
    faixa = pedra[h - 14:h - 3]
    colunas = faixa.mean(0) > 0.5
    formas = []
    for x0, x1 in runs(colunas, juntar=14, minimo=4):  # vãos < 14px: o player (18px) não passa mesmo
        formas.append(("retangulo", ((x0 + x1) / 2 - w // 2, -8, x1 - x0, 16)))
    return w // 2, h, formas


def massa_solida(a, abrir):
    """Máscara do 'corpo' do objeto: opaco, sem folhagem verde, sem galhos finos."""
    r, g, b, al = a[..., 0], a[..., 1], a[..., 2], a[..., 3]
    verde = (g > r + 6) & (g > b + 6)                      # capim/samambaia grudados no sprite
    m = (al > 0) & ~verde
    if abrir:
        yy, xx = np.mgrid[-abrir:abrir + 1, -abrir:abrir + 1]
        disco = xx * xx + yy * yy <= abrir * abrir
        aberta = nd.binary_opening(m, structure=disco)     # some com o que é mais fino que 2*abrir px
        if aberta.sum() > m.sum() * 0.3:
            m = aberta
    m = nd.binary_fill_holes(nd.binary_closing(m, iterations=1))
    lab, n = nd.label(m)
    if n > 1:                                               # descarta farelos soltos
        tam = nd.sum(m, lab, range(1, n + 1))
        m = np.isin(lab, [i + 1 for i, t in enumerate(tam) if t >= tam.max() * 0.08])
    return m


def simplifica(pts, eps=1.0):
    """Douglas-Peucker: tira vértices desnecessários sem mudar a forma (> eps px)."""
    if len(pts) < 3:
        return pts
    a, b = np.array(pts[0], float), np.array(pts[-1], float)
    p = np.array(pts, float)
    ab = b - a
    n = np.hypot(*ab)
    q = p - a
    d = np.abs(ab[0] * q[:, 1] - ab[1] * q[:, 0]) / n if n else np.hypot(q[:, 0], q[:, 1])
    i = int(d.argmax())
    if d[i] > eps:
        return simplifica(pts[:i + 1], eps)[:-1] + simplifica(pts[i:], eps)
    return [pts[0], pts[-1]]


def contorno(m, y0, y1, eixo="y"):
    """Contorno de m entre as linhas y0..y1 (inclusive), usando as bordas reais.
    eixo='y': para cada linha, borda esquerda e direita (bom p/ formas em pé ou diagonais).
    eixo='x': para cada coluna, borda de cima e de baixo (bom p/ formas deitadas).
    Retorna (polígono, área do polígono)."""
    if eixo == "x":
        pol, area = contorno(m.T, 0, m.shape[1] - 1, "y")
        return [(y, x) for x, y in pol][::-1], area
    linhas, xl, xr = [], [], []
    for y in range(y0, y1 + 1):
        xs = np.nonzero(m[y])[0]
        if len(xs):
            linhas.append(y); xl.append(xs.min()); xr.append(xs.max() + 1)
    # mediana entre linhas vizinhas: tira "espinhos" de 1-2 linhas (pontas de galho, pixel solto)
    xl = nd.median_filter(np.array(xl), size=5, mode="nearest")
    xr = nd.median_filter(np.array(xr), size=5, mode="nearest")
    esq, dir_ = [], []
    for y, a, b in zip(linhas, xl, xr):
        esq += [(int(a), y), (int(a), y + 1)]
        dir_ += [(int(b), y), (int(b), y + 1)]
    area = int((xr - xl).sum())
    pol = simplifica(esq, 1.5) + simplifica(dir_[::-1], 1.5)
    return pol, area


def colisao_objeto(nome, prof_rel):
    """Pedras, tocos, barris, caixote, carroça: vista 3/4 => a 'pegada' no chão é a
    parte de baixo do desenho. Pega o contorno real dessa parte."""
    a = carrega(nome)
    h, w = a.shape[:2]
    m = massa_solida(a, abrir=1)
    ys, xs = np.nonzero(m)
    base = int(ys.max())                                     # última linha do objeto
    largura = int(xs.max() - xs.min() + 1)
    altura = base - int(ys.min()) + 1
    prof = int(round(max(10, min(largura * prof_rel, altura * 0.6))))
    pol, _ = contorno(m, base - prof + 1, base)
    ox, oy = w // 2, base + 1
    return ox, oy, [("poligono", [(x - ox, y - oy) for x, y in pol])], None


def disco(r):
    yy, xx = np.mgrid[-r:r + 1, -r:r + 1]
    return xx * xx + yy * yy <= r * r


def colisao_tronco_caido(nome):
    """Tronco deitado: o corpo INTEIRO está no chão, então a colisão é o corpo todo,
    sem galhos, raízes em arco e folhagem (essas partes ficam "em pé" sobre o tronco).
    O desenho é fatiado em colunas, cada uma com seu ponto de Y-sort na própria base:
    assim uma peça diagonal ordena certo com o player."""
    a = carrega(nome)
    h, w = a.shape[:2]
    r, g, b, al = a[..., 0], a[..., 1], a[..., 2], a[..., 3]
    m = (al > 0) & ~((g > r + 6) & (g > b + 6))
    P = 10                                                   # margem p/ as operações não "baterem" na borda
    m = np.pad(m, P)
    m = nd.binary_fill_holes(nd.binary_closing(m, structure=disco(3)))   # tapa as frestas escuras da casca
    o = nd.binary_opening(m, structure=disco(8))             # remove tudo mais fino que ~16px (galhos)
    lab, n = nd.label(o)
    if n > 1:
        o = lab == (np.argmax(nd.sum(o, lab, range(1, n + 1))) + 1)
    o = o[P:-P, P:-P]
    # coluna a coluna: base (de baixo) e topo, limitando o topo à espessura típica do corpo
    cols = [x for x in range(w) if o[:, x].any()]
    topo = np.array([np.nonzero(o[:, x])[0].min() for x in cols], float)
    base = np.array([np.nonzero(o[:, x])[0].max() + 1 for x in cols], float)
    esp = np.percentile(base - topo, 30)                     # espessura do corpo (ignora as colunas com raiz/galho)
    topo = np.maximum(topo, base - esp * 1.15)
    topo = nd.median_filter(topo, size=7, mode="nearest")
    base = nd.median_filter(base, size=7, mode="nearest")
    baixo = [(x, b_) for x, b_ in zip(cols, base)] + [(cols[-1] + 1, base[-1])]
    cima = [(cols[-1] + 1, topo[-1])] + [(x, t) for x, t in zip(cols[::-1], topo[::-1])]
    pol = simplifica(baixo, 1.5) + simplifica(cima, 1.5)
    ox, oy = w // 2, int(base.max())
    # fatias de 24px: cada fatia vira um Sprite2D com region_rect
    alfa = al > 0
    fatias = []
    for x0 in range(0, w, 24):
        x1 = min(w, x0 + 24)
        col = o[:, x0:x1].any(1) if o[:, x0:x1].any() else alfa[:, x0:x1].any(1)
        if col.any():
            fatias.append((x0, x1, int(np.nonzero(col)[0].max()) + 1))
    return ox, oy, [("poligono", [(x - ox, y - oy) for x, y in pol])], fatias


def colisao(nome, cat, w, h):
    if cat == "arvore":
        return (*colisao_arvore(nome), None)
    if cat == "muro":
        return (*colisao_muro(nome), None)
    if cat == "tronco":
        return colisao_tronco_caido(nome)
    if cat == "pedra":
        return colisao_objeto(nome, 0.5)
    return colisao_objeto(nome, 0.45)                       # objetos: barril, caixote, carroça


def poligono_agua(nome):
    """Contorno convexo da água (pixels escuros azulados), relativo ao centro do sprite."""
    from scipy.spatial import ConvexHull
    a = np.asarray(Image.open(f"{RAIZ}/{IMG}/objetos/{nome}.png").convert("RGBA")).astype(int)
    r, g, b, al = a[..., 0], a[..., 1], a[..., 2], a[..., 3]
    agua = (al > 0) & (b >= r) & (r + g + b < 200)
    H, W = agua.shape
    ys, xs = np.nonzero(agua)
    pts = np.c_[xs, ys].astype(float)
    hull = pts[ConvexHull(pts).vertices]
    c = hull.mean(0)
    hull = c + (hull - c) * 0.92          # encolhe um pouco: dá pra encostar na borda de pedra
    return [(round(x - W // 2), round(y - H // 2)) for x, y in hull]


# ---------------- cenas das peças ----------------
def escreve(caminho, texto):
    os.makedirs(os.path.dirname(f"{RAIZ}/{caminho}"), exist_ok=True)
    with open(f"{RAIZ}/{caminho}", "w", encoding="utf8", newline="\n") as f:
        f.write(texto)


DEBUG = []
for p in pecas:
    nome, cat, w, h = p["nome"], p["cat"], p["w"], p["h"]
    tex = f'[ext_resource type="Texture2D" path="res://{IMG}/objetos/{nome}.png" id="1_tex"]\n'
    # origem nos pés: o Y-sort compara a posição do nó, então ela tem que ficar na base
    off = f"Vector2({-(w // 2)}, {-h})"
    if cat == "decoracao":
        txt = ("[gd_scene format=3]\n\n" + tex +
               f'\n[node name="{pascal(nome)}" type="Sprite2D"]\n'
               f'texture = ExtResource("1_tex")\ncentered = false\noffset = {off}\n')
    elif cat == "lago":
        pol = ", ".join(f"{x}, {y}" for x, y in poligono_agua(nome))
        txt = ("[gd_scene format=3]\n\n" + tex +
               f'\n[node name="{pascal(nome)}" type="StaticBody2D"]\n'
               f'\n[node name="Sprite2D" type="Sprite2D" parent="."]\n'
               f'z_index = -5\ntexture = ExtResource("1_tex")\ncentered = false\n'
               f'offset = Vector2({-(w // 2)}, {-(h // 2)})\n'
               f'\n[node name="Agua" type="CollisionPolygon2D" parent="."]\n'
               f'polygon = PackedVector2Array({pol})\n')
    else:
        ox, oy, formas, fatias = colisao(nome, cat, w, h)
        subs, nos = "", ""
        for i, (tipo, dados_f) in enumerate(formas):
            if tipo == "retangulo":
                cx, cy, rw, rh = dados_f
                subs += f'\n[sub_resource type="RectangleShape2D" id="Base{i}"]\nsize = Vector2({rw}, {rh})\n'
                nos += (f'\n[node name="Colisao{i}" type="CollisionShape2D" parent="."]\n'
                        f'position = Vector2({cx}, {cy})\nshape = SubResource("Base{i}")\n')
            else:
                pol = ", ".join(f"{round(x, 1)}, {round(y, 1)}" for x, y in dados_f)
                nos += (f'\n[node name="Colisao{i}" type="CollisionPolygon2D" parent="."]\n'
                        f'polygon = PackedVector2Array({pol})\n')
        if fatias:
            # raiz com y_sort_enabled: cada fatia é ordenada sozinha junto com o player
            sprites = "".join(
                f'\n[node name="Fatia{i}" type="Sprite2D" parent="."]\n'
                f'position = Vector2({x0 - ox}, {yb - oy})\ntexture = ExtResource("1_tex")\n'
                f'centered = false\noffset = Vector2(0, {-yb})\n'
                f'region_enabled = true\nregion_rect = Rect2({x0}, 0, {x1 - x0}, {h})\n'
                for i, (x0, x1, yb) in enumerate(fatias))
            raiz = f'\n[node name="{pascal(nome)}" type="StaticBody2D"]\ny_sort_enabled = true\n'
        else:
            sprites = (f'\n[node name="Sprite2D" type="Sprite2D" parent="."]\n'
                       f'texture = ExtResource("1_tex")\ncentered = false\noffset = Vector2({-ox}, {-oy})\n')
            raiz = f'\n[node name="{pascal(nome)}" type="StaticBody2D"]\n'
        txt = "[gd_scene format=3]\n\n" + tex + subs + raiz + sprites + nos
        DEBUG.append((nome, ox, oy, formas))
    escreve(caminho_cena(nome), txt)

json.dump(DEBUG, open(sys.argv[1].replace("pecas.json", "colisoes.json"), "w"), default=float)
if "--sem-mapa" in sys.argv:
    print("cenas das peças regeneradas (mapa intacto)")
    sys.exit(0)

# ---------------- TileSet do chão ----------------
COLS, LINS, T = 6, 4, 32
tiles = "".join(f"{c}:{l}/0 = 0\n" for l in range(LINS) for c in range(COLS))
escreve(f"{CENAS}/chao_tileset.tres",
        '[gd_resource type="TileSet" format=3]\n\n'
        f'[ext_resource type="Texture2D" path="res://{IMG}/chao.png" id="1_chao"]\n\n'
        '[sub_resource type="TileSetAtlasSource" id="Chao"]\n'
        'texture = ExtResource("1_chao")\n'
        f'texture_region_size = Vector2i({T}, {T})\n' + tiles +
        f'\n[resource]\ntile_size = Vector2i({T}, {T})\nsources/0 = SubResource("Chao")\n')

# ---------------- mapa ----------------
random.seed(42)
MW, MH = 64, 40              # em tiles
PW, PH = MW * T, MH * T      # em pixels (2048 x 1280)
GRAMA, FLOR, TERRA, PEDRA = 0, 1, 2, 3


def ruido(x, y, s):
    return math.sin(x * 0.9 + s) * 0.5 + math.sin(y * 1.3 - s * 2) * 0.5 + math.sin((x + y) * 0.7 + s * 3) * 0.4


def dist_seg(px, py, ax, ay, bx, by):
    dx, dy = bx - ax, by - ay
    t = max(0, min(1, ((px - ax) * dx + (py - ay) * dy) / (dx * dx + dy * dy)))
    return math.hypot(px - ax - t * dx, py - ay - t * dy)


# trilhas em pixels (linha central)
TRILHA = [(1000, 1300), (950, 1050), (870, 800), (820, 600), (860, 380), (900, -20)]
RAMAL = [(830, 650), (640, 630), (470, 590)]
# piso de pedra da ruína (em tiles)
RUINA = (6, 9, 18, 17)

terreno = {}
for y in range(MH):
    for x in range(MW):
        cx, cy = x * T + 16, y * T + 16
        d = min(dist_seg(cx, cy, *TRILHA[i], *TRILHA[i + 1]) for i in range(len(TRILHA) - 1))
        d2 = min(dist_seg(cx, cy, *RAMAL[i], *RAMAL[i + 1]) for i in range(len(RAMAL) - 1))
        x0, y0, x1, y1 = RUINA
        if x0 + (ruido(x, y, 1) > 0.9) <= x <= x1 - (ruido(x, y, 2) > 0.9) and y0 <= y <= y1 - (ruido(x, y, 3) > 1):
            terreno[(x, y)] = PEDRA
        elif d < 44 + ruido(x, y, 4) * 14 or d2 < 30 + ruido(x, y, 5) * 10:
            terreno[(x, y)] = TERRA
        elif random.random() < 0.08:
            terreno[(x, y)] = FLOR
        else:
            terreno[(x, y)] = GRAMA

# variações: a primeira coluna de cada linha aparece mais
PESOS = [5, 3, 2, 1, 1, 1]
cels = []
for (x, y), lin in terreno.items():
    col = random.choices(range(COLS), weights=PESOS)[0]
    if lin == FLOR:
        col = random.choices(range(COLS), weights=[4, 4, 3, 2, 1, 1])[0]
    cels.append((x, y, 0, col, lin, 0))
dados = bytearray((0).to_bytes(2, "little"))
for x, y, s, ax, ay, alt in cels:
    for v in (x, y, s, ax, ay, alt):
        dados += int(v).to_bytes(2, "little", signed=True)
dados_txt = ", ".join(str(b) for b in dados)

# ---- objetos posicionados à mão (inspirados na imagem de referência) ----
objs = [
    # ruína principal (sala com parede do fundo, laterais de pilares e frente quebrada)
    ("muro_ameias_1", 270, 330), ("arco_grande", 385, 335), ("muro_quebrado_3", 498, 330),
    ("pilar_alto", 580, 335), ("pilar_medio", 208, 335),
    ("pilar_medio", 208, 400), ("pilar_medio", 208, 465), ("pilar_quebrado", 214, 535),
    ("pilar_medio", 590, 400), ("pilar_quebrado", 592, 470),
    ("muro_quebrado_1", 275, 570), ("ruina_janela", 370, 572), ("pilar_fino", 545, 572),
    ("coluna_quebrada", 400, 450), ("barril", 520, 360), ("barril_pequeno", 300, 368),
    ("pedra_7", 470, 500), ("pedra_3", 560, 610),
    # segunda ruína (embaixo à esquerda) com a carroça
    ("muro_longo", 290, 860), ("ruina_arco", 430, 862), ("ruina_4", 175, 858),
    ("carroca", 330, 950), ("barril", 455, 920), ("caixote", 492, 918), ("pedra_9", 230, 960),
    # lago à direita
    ("lago_grande", 1560, 560), ("lago_plantas", 1420, 760), ("poca_1", 1720, 790),
    ("rocha_grande_1", 1690, 470), ("pedra_1", 1460, 470), ("pedra_6", 1330, 680),
    ("pedra_10", 1650, 690), ("pedra_4", 1820, 650),
    # meio do mapa
    ("tronco_caido_1", 1130, 900), ("toco_1", 1180, 640), ("toco_2", 640, 1050),
    ("toco_3", 1460, 1050), ("rocha_grande_2", 1250, 1180), ("pedra_5", 720, 330),
    ("pedra_musgo", 1060, 300), ("tronco_caido_2", 1700, 1180), ("pedra_2", 560, 760),
    # árvores internas
    ("arvore_2", 1180, 520), ("arvore_3", 700, 760), ("arvore_1", 1330, 1080),
    ("arvore_roxa", 1860, 1000), ("arvore_3", 1060, 1220), ("arvore_roxa", 560, 1180),
]
# moldura de árvores (topo, base e laterais) – esconde a borda do mapa
TIPOS = ["arvore_1", "arvore_2", "arvore_3", "arvore_1", "arvore_2", "arvore_roxa"]
for i, x in enumerate(range(80, PW, 165)):
    if abs(x - 900) > 110:                      # deixa a saída da trilha no topo
        objs.append((TIPOS[i % 6], x + random.randint(-25, 25), 120 + random.randint(-20, 30)))
    if abs(x - 1000) > 110:                     # e embaixo
        objs.append((TIPOS[(i + 3) % 6], x + random.randint(-25, 25), PH + 40 + random.randint(-10, 20)))
for i, y in enumerate(range(260, PH - 80, 150)):
    objs.append((TIPOS[(i + 1) % 6], 40 + random.randint(-15, 15), y + random.randint(-20, 20)))
    objs.append((TIPOS[(i + 4) % 6], PW - 40 + random.randint(-15, 15), y + random.randint(-20, 20)))

# decoração espalhada: evita trilha, piso de pedra, lagos e outros objetos
DECOR = ["moita_1", "moita_2", "moita_3", "samambaia_1", "samambaia_2", "samambaia_3", "samambaia_4",
         "samambaia_5", "capim_1", "capim_2", "capim_alto", "erva_1", "erva_2", "erva_3",
         "flores_brancas_1", "flores_brancas_2", "flores_roxas_1", "flores_roxas_2", "flores_roxas_3",
         "flor_branca_1", "flor_branca_2", "cogumelos_vermelhos", "arbusto_frutos_1", "arbusto_frutos_2",
         "arbusto_seco_1", "arbusto_seco_2", "arbusto_seco_3", "espinhos_1", "espinhos_2", "espinhos_3",
         "espinhos_4", "galhos_secos", "galho_caido", "pedrinha_1", "pedrinha_2",
         "caveira", "ossos_1", "ossos_2", "caveira_ossos", "osso_1", "osso_2", "caveira_pequena"]
LAGOS = [(1560, 560, 100, 100), (1420, 760, 100, 70), (1720, 790, 60, 55)]
decor = []
tent = 0
while len(decor) < 130 and tent < 20000:
    tent += 1
    x, y = random.randint(110, PW - 110), random.randint(200, PH - 60)
    if terreno.get((x // T, y // T)) in (TERRA, PEDRA):
        continue
    if any(abs(x - lx) < lw and abs(y - ly) < lh for lx, ly, lw, lh in LAGOS):
        continue
    if any(math.hypot(x - ox, (y - oy) * 1.6) < 70 for _, ox, oy in objs):
        continue
    if any(math.hypot(x - ox, y - oy) < 55 for _, ox, oy, _ in decor):
        continue
    nome = random.choice(DECOR)
    if nome.startswith(("caveira", "oss")) and random.random() < 0.6:
        continue                                # ossos mais raros
    decor.append((nome, x, y, random.random() < 0.5))
# um pouco de decoração dentro das ruínas também
decor += [("caveira", 330, 470, False), ("ossos_1", 470, 420, True), ("cogumelos_vermelhos", 250, 420, False),
          ("capim_1", 560, 520, False), ("flores_roxas_1", 300, 520, True)]

# ---- escreve clareira.tscn ----
usados = sorted({n for n, *_ in objs} | {n for n, *_ in decor})
ids = {n: f"{i + 3}_{n}" for i, n in enumerate(usados)}
ext = ['[ext_resource type="Script" path="res://assets/Scripts/clareira.gd" id="1_script"]',
       f'[ext_resource type="TileSet" path="res://{CENAS}/chao_tileset.tres" id="2_tileset"]']
ext += [f'[ext_resource type="PackedScene" path="res://{caminho_cena(n)}" id="{ids[n]}"]' for n in usados]

L = ["[gd_scene format=3]", "", *ext, ""]
for i, (nome, ret) in enumerate([("Esquerda", (-16, PH / 2, 32, PH + 64)), ("Direita", (PW + 16, PH / 2, 32, PH + 64)),
                                 ("Topo", (PW / 2, -16, PW + 64, 32)), ("Base", (PW / 2, PH + 16, PW + 64, 32))]):
    L += [f'[sub_resource type="RectangleShape2D" id="Borda{nome}"]', f"size = Vector2({ret[2]}, {ret[3]})", ""]
# laterais da ruína principal: são pilares empilhados (parece parede contínua, mas cada
# pilar só tem colisão na própria base). Um retângulo fecha a parede inteira.
PAREDES_RUINA = [("LateralEsquerda", (209, 427, 34, 215)), ("LateralDireita", (590, 395, 32, 150))]
for nome, (cx, cy, rw, rh) in PAREDES_RUINA:
    L += [f'[sub_resource type="RectangleShape2D" id="{nome}"]', f"size = Vector2({rw}, {rh})", ""]
L += ['[node name="Clareira" type="Node2D"]', "y_sort_enabled = true", 'script = ExtResource("1_script")', "",
      '[node name="Chao" type="TileMapLayer" parent="."]', "z_index = -10",
      f"tile_map_data = PackedByteArray({dados_txt})", 'tile_set = ExtResource("2_tileset")', "",
      '[node name="Objetos" type="Node2D" parent="."]', "y_sort_enabled = true", ""]
cont = {}
for nome, x, y in objs:
    cont[nome] = cont.get(nome, 0) + 1
    L += [f'[node name="{pascal(nome)}{cont[nome]}" parent="Objetos" instance=ExtResource("{ids[nome]}")]',
          f"position = Vector2({x}, {y})", ""]
L += ['[node name="Decoracao" type="Node2D" parent="."]', "y_sort_enabled = true", ""]
for nome, x, y, flip in decor:
    cont[nome] = cont.get(nome, 0) + 1
    L += [f'[node name="{pascal(nome)}{cont[nome]}" parent="Decoracao" instance=ExtResource("{ids[nome]}")]',
          f"position = Vector2({x}, {y})"] + (["flip_h = true"] if flip else []) + [""]
L += ['[node name="Bordas" type="StaticBody2D" parent="."]', ""]
for nome, ret in [("Esquerda", (-16, PH / 2)), ("Direita", (PW + 16, PH / 2)), ("Topo", (PW / 2, -16)), ("Base", (PW / 2, PH + 16))]:
    L += [f'[node name="{nome}" type="CollisionShape2D" parent="Bordas"]', f"position = Vector2({ret[0]}, {ret[1]})",
          f'shape = SubResource("Borda{nome}")', ""]
L += ['[node name="ParedesRuina" type="StaticBody2D" parent="."]', ""]
for nome, (cx, cy, rw, rh) in PAREDES_RUINA:
    L += [f'[node name="{nome}" type="CollisionShape2D" parent="ParedesRuina"]', f"position = Vector2({cx}, {cy})",
          f'shape = SubResource("{nome}")', ""]
escreve(f"{CENAS}/clareira.tscn", "\n".join(L))
print("objetos:", len(objs), "decoracao:", len(decor), "celulas:", len(cels))
