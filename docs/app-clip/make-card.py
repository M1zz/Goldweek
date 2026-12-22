# -*- coding: utf-8 -*-
"""앱 클립 카드 그림 1800x1200 — 앱 아이콘과 같은 금빛 바탕 · 흰 달력 · 주황 막대(연휴).
양옆에 흐린 달력 둘을 두어 '친구에게 건네는' 느낌만 낸다. 제목 · 부제는 iOS 가 카드 아래에 그린다."""
from pathlib import Path
from PIL import Image, ImageDraw

S, W, H = 2, 1800, 1200
TOP, BOTTOM = (255, 199, 69), (245, 141, 21)          # 아이콘 바탕 그라데이션
column = Image.new("RGB", (1, H * S))
for y in range(H * S):
    t = y / (H * S - 1)
    column.putpixel((0, y), tuple(round(a + (b - a) * t) for a, b in zip(TOP, BOTTOM)))
card = column.resize((W * S, H * S)).convert("RGBA")


def calendar(cx, cy, size, alpha):
    """아이콘의 1024 좌표계(달력 680x620)를 size 너비로 옮겨 그린다."""
    layer = Image.new("RGBA", card.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    k = size / 680 * S
    X = lambda v: cx * S + (v - 512) * k
    Y = lambda v: cy * S + (v - 532) * k
    a = lambda c: c + (alpha,)
    d.rounded_rectangle([X(172), Y(222), X(852), Y(842)], radius=100 * k, fill=a((255, 255, 255)))
    top = Image.new("RGBA", card.size, (0, 0, 0, 0))   # 위쪽 띠: 둥근 상자를 그린 뒤 392 아래를 잘라 낸다
    ImageDraw.Draw(top).rounded_rectangle([X(172), Y(222), X(852), Y(842)], radius=100 * k, fill=a((200, 105, 10)))
    top = top.crop((0, 0, card.size[0], round(Y(392))))
    layer.alpha_composite(top)
    for x in (326, 646):
        d.rounded_rectangle([X(x), Y(170), X(x + 52), Y(280)], radius=26 * k, fill=a((255, 251, 242)))
    for row, xs in ((500, range(7)), (620, (0, 6)), (740, range(7))):
        for i in xs:
            px, py, r = X(252 + i * 86.67), Y(row), 22 * k
            d.ellipse([px - r, py - r, px + r, py + r], fill=a((237, 228, 215)))
    d.rounded_rectangle([X(297), Y(578), X(727), Y(662)], radius=42 * k, fill=a((242, 154, 31)))
    card.alpha_composite(layer)


calendar(W / 2 - 560, 610, 320, 90)
calendar(W / 2 + 560, 610, 320, 90)
calendar(W / 2, 600, 560, 255)
card.convert("RGB").resize((W, H), Image.LANCZOS).save(Path(__file__).with_name("card.png"))
