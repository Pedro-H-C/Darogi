"""Recorta tileset_bruto.png em sprites individuais + atlas de chão 32x32."""
import json, os, sys
import numpy as np
from PIL import Image
from scipy import ndimage as nd

RAIZ = r"c:/darogi/assets/Imagens/Mapa"
SRC = RAIZ + "/originais/tileset_bruto.png"
ESCALA = 0.8          # proporção geral em relação ao player (40x60 na tela)
# peças que a IA desenhou grandes demais em relação ao resto
ESCALA_PECA = {
    "barril": 0.55, "barril_pequeno": 0.55, "caixote": 0.55,
    "caveira": 0.4, "caveira_pequena": 0.4, "caveira_ossos": 0.5,
    "ossos_1": 0.55, "ossos_2": 0.55, "osso_1": 0.5, "osso_2": 0.5,
}
TILE = 32             # tile final do chão

img = Image.open(SRC).convert("RGB")
im = np.asarray(img).astype(int)

# ---------- segmentação (mesma lógica de seg.py) ----------
fg = im.max(2) > 28
fg = nd.binary_closing(fg, iterations=3)
fg = nd.binary_fill_holes(fg)
lab, n = nd.label(fg)
objs = nd.find_objects(lab)
boxes = []
for i, sl in enumerate(objs):
    if (lab[sl] == i + 1).sum() < 150:
        continue
    boxes.append((i + 1, sl[1].start, sl[0].start, sl[1].stop, sl[0].stop))

# índice k -> (nome, categoria). Opcional: retângulo manual (x0,y0,x1,y1) p/ peças grudadas.
PECAS = {
    # muros e ruínas
    9: ("muro_longo", "muro"), 10: ("muro_medio", "muro"), 11: ("muro_curto", "muro"),
    7: ("pilar_alto", "muro"), 12: ("pilar_fino", "muro"), 17: ("muro_quebrado_1", "muro"),
    18: ("muro_quebrado_2", "muro"), 20: ("muro_quebrado_3", "muro"), 15: ("muro_ameias_1", "muro"),
    16: ("muro_ameias_2", "muro"), 22: ("pilar_quebrado", "muro"), 32: ("arco_pequeno", "muro"),
    25: ("ruina_janela", "muro"), 24: ("ruina_arco", "muro"), 23: ("ruina_1", "muro"),
    27: ("ruina_2", "muro"), 29: ("arco_grande", "muro"), 31: ("ruina_3", "muro"),
    28: ("ruina_4", "muro"), 30: ("pilar_medio", "muro"), 26: ("pilar_estreito", "muro"),
    42: ("coluna_quebrada", "pedra"),
    # objetos
    36: ("barril", "objeto"), 33: ("caixote", "objeto"), 35: ("barril_pequeno", "objeto"),
    34: ("carroca", "objeto"),
    # água
    40: ("lago_grande", "lago"), 37: ("lago_curvo", "lago"), 62: ("poca_1", "lago"),
    # pedras
    41: ("pedra_1", "pedra"), 50: ("pedra_2", "pedra"), 53: ("pedra_3", "pedra"),
    49: ("pedra_4", "pedra"), 44: ("pedra_5", "pedra"), 51: ("pedra_6", "pedra"),
    60: ("rocha_grande_1", "pedra"), 61: ("rocha_grande_2", "pedra"), 65: ("pedra_7", "pedra"),
    67: ("pedra_8", "pedra"), 69: ("pedra_9", "pedra"), 102: ("pedra_10", "pedra"),
    63: ("pedra_musgo", "pedra"),
    64: ("pedrinha_1", "decoracao"), 74: ("pedrinha_2", "decoracao"),
    # ossos
    46: ("caveira", "decoracao"), 54: ("caveira_pequena", "decoracao"), 43: ("ossos_1", "decoracao"),
    52: ("ossos_2", "decoracao"), 47: ("caveira_ossos", "decoracao"), 57: ("osso_1", "decoracao"),
    58: ("osso_2", "decoracao"),
    # plantas
    38: ("arbusto_frutos_1", "decoracao"), 55: ("arbusto_frutos_2", "decoracao"),
    45: ("moita_1", "decoracao"), 48: ("flores_brancas_1", "decoracao"), 56: ("samambaia_1", "decoracao"),
    59: ("moita_2", "decoracao"), 66: ("cogumelos_vermelhos", "decoracao"), 68: ("flor_branca_1", "decoracao"),
    71: ("flor_branca_2", "decoracao"), 72: ("flores_roxas_1", "decoracao"), 70: ("flores_brancas_2", "decoracao"),
    73: ("flores_roxas_2", "decoracao"), 77: ("samambaia_2", "decoracao"), 78: ("espinhos_1", "decoracao"),
    82: ("espinhos_2", "decoracao"), 76: ("espinhos_3", "decoracao"), 83: ("erva_1", "decoracao"),
    87: ("erva_2", "decoracao"), 86: ("arbusto_seco_1", "decoracao"), 85: ("capim_1", "decoracao"),
    84: ("capim_2", "decoracao"), 88: ("erva_3", "decoracao"), 91: ("arbusto_seco_2", "decoracao"),
    93: ("samambaia_3", "decoracao"), 92: ("samambaia_4", "decoracao"), 97: ("flores_roxas_3", "decoracao"),
    99: ("capim_alto", "decoracao"), 101: ("samambaia_5", "decoracao"), 103: ("galhos_secos", "decoracao"),
    104: ("moita_3", "decoracao"), 96: ("arbusto_seco_3", "decoracao"), 89: ("galho_caido", "decoracao"),
    90: ("espinhos_4", "decoracao"),
    # árvores e troncos
    81: ("arvore_1", "arvore"), 79: ("arvore_2", "arvore"), 75: ("arvore_roxa", "arvore"),
    95: ("toco_1", "pedra"), 100: ("toco_2", "pedra"),
    98: ("tronco_caido_1", "tronco"), 94: ("tronco_caido_2", "tronco"),
}
# peças grudadas: separo por retângulo manual dentro do mesmo componente
MANUAIS = [
    (39, "lago_plantas", "lago", (368, 389, 569, 506)),
    (39, "poca_2", "lago", (474, 506, 569, 594)),
    (80, "arvore_3", "arvore", (468, 606, 623, 866)),
    (80, "toco_3", "pedra", (400, 760, 468, 866)),
]


def recorta(label, ret, cat, nome):
    x0, y0, x1, y1 = ret
    m = lab[y0:y1, x0:x1] == label
    m = nd.binary_dilation(m, iterations=2) & (im[y0:y1, x0:x1].max(2) > 10) | m
    if cat in ("arvore", "decoracao", "tronco"):
        # galhos e folhas: o "buraco" preto entre eles é fundo, não pintura
        m &= im[y0:y1, x0:x1].max(2) > 20
    rgba = np.zeros((y1 - y0, x1 - x0, 4), np.uint8)
    rgba[..., :3] = im[y0:y1, x0:x1]
    rgba[..., 3] = m * 255
    # corta bordas vazias
    ys, xs = np.nonzero(m)
    rgba = rgba[ys.min():ys.max() + 1, xs.min():xs.max() + 1]
    pil = Image.fromarray(rgba, "RGBA")
    esc = ESCALA_PECA.get(nome, ESCALA)
    w = max(1, round(pil.width * esc)); h = max(1, round(pil.height * esc))
    pil = pil.resize((w, h), Image.LANCZOS)
    a = np.asarray(pil).copy()
    a[..., 3] = np.where(a[..., 3] > 110, 255, 0)  # alfa binário = pixel art nítido
    return Image.fromarray(a, "RGBA")


saida = []
os.makedirs(RAIZ + "/objetos", exist_ok=True)
for k, (nome, cat) in PECAS.items():
    lbl, x0, y0, x1, y1 = boxes[k]
    spr = recorta(lbl, (x0, y0, x1, y1), cat, nome)
    spr.save(f"{RAIZ}/objetos/{nome}.png")
    saida.append({"nome": nome, "cat": cat, "w": spr.width, "h": spr.height})
for k, nome, cat, ret in MANUAIS:
    lbl, x0, y0, x1, y1 = boxes[k]
    if ret is None:
        ret = (x0, y0, x1, y1)
    spr = recorta(lbl, ret, cat, nome)
    spr.save(f"{RAIZ}/objetos/{nome}.png")
    saida.append({"nome": nome, "cat": cat, "w": spr.width, "h": spr.height})

# ---------- chão: recorte central de cada quadrado -> 32x32 sem emenda ----------
def quadrado(x, y, lado=40):  # 40px da folha * 0.8 = 32px
    """recorte lado x lado centrado em (x,y)"""
    return im[y - lado // 2:y + lado // 2, x - lado // 2:x + lado // 2].astype(float)

rng = np.random.default_rng(7)

def sem_emenda(c):
    """Mistura o recorte com ele mesmo deslocado meio tile. Nas bordas fica a versão
    deslocada (que emenda), no centro o original. Máscara com ruído = sem borrão."""
    n = c.shape[0]
    r = np.roll(c, (n // 2, n // 2), (0, 1))
    yy, xx = np.mgrid[0:n, 0:n]
    d = np.minimum(np.minimum(xx, n - 1 - xx), np.minimum(yy, n - 1 - yy)) / (n / 2)
    peso = np.clip((d - 0.15) / 0.45, 0, 1)
    mask = (peso + rng.uniform(-0.25, 0.25, peso.shape)) > 0.5
    return np.where(mask[..., None], c, r)

def centro(k):
    lbl, x0, y0, x1, y1 = boxes[k]
    return (x0 + x1) // 2, (y0 + y1) // 2

# linhas do atlas: 0 grama, 1 grama florida/escura, 2 terra, 3 pedra
def desl(k, dx, dy):
    x, y = centro(k)
    return x + dx, y + dy

CHAO = [
    [centro(0), centro(19), desl(0, 22, 22), centro(111), centro(113), desl(19, -22, -18)],
    [centro(1), centro(21), centro(2), centro(14), centro(105), desl(21, 20, -20)],
    [centro(6), centro(3), (413, 190), (532, 190), centro(109), (531, 942)],
    [centro(8), centro(5), centro(106), (296, 942), desl(8, -22, -22), desl(5, 22, 22)],
]
atlas = Image.new("RGB", (TILE * 6, TILE * 4))
for lin, lista in enumerate(CHAO):
    for col, (cx, cy) in enumerate(lista):
        c = sem_emenda(quadrado(cx, cy))
        t = Image.fromarray(c.clip(0, 255).astype(np.uint8)).resize((TILE, TILE), Image.LANCZOS)
        atlas.paste(t, (col * TILE, lin * TILE))
atlas.save(RAIZ + "/chao.png")

json.dump(saida, open(sys.argv[1], "w"), indent=1)
print(len(saida), "sprites")
