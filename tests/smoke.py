"""Corre la pantalla real del juego con piezas de KOReader de mentira y la dibuja.
uso: smoke.py salida.png"""
import os, sys
import lupa.lua51 as lupa
from PIL import Image, ImageDraw, ImageFont

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
W, H = 1236, 1648  # Paperwhite 5
img = Image.new("L", (W, H), 255)
draw = ImageDraw.Draw(img)
font = lambda px: ImageFont.truetype("/System/Library/Fonts/Supplemental/Arial.ttf", int(px))

def rect(x, y, w, h, c):
    if w > 0 and h > 0:
        draw.rectangle([x, y, x + w - 1, y + h - 1], fill=int(c))

def text(x, y, s, px):
    draw.text((x, y), s, font=font(px), fill=0)

lua = lupa.LuaRuntime(unpack_returned_tuples=True)
g = lua.globals()
g.py_rect, g.py_text = rect, text
g.py_width = lambda s, px: font(px).getlength(s)
g.PLUGIN = os.path.join(ROOT, "nuncacuatro.koplugin")
g.SW, g.SH = W, H
lua.execute(open(os.path.join(ROOT, "tests", "mocks.lua")).read())
lua.execute(open(os.path.join(ROOT, "tests", "scenario.lua")).read())
img.save(sys.argv[1])
print("ok", sys.argv[1])
