# -*- coding: utf-8 -*-
"""앱 클립 카드 그림 1800x1200 — 앱 아이콘과 같은 노랑 바탕, 둥근 네모 진행 테와 끝 점. 제목 · 부제는 iOS 가 카드 아래에 그린다."""
import math
from pathlib import Path
from PIL import Image, ImageDraw

S, W, H = 2, 1800, 1200
TOP, BOTTOM = (255, 216, 92), (255, 178, 30)
column = Image.new("RGB", (1, H * S))
for y in range(H * S):
    t = y / (H * S - 1)
    column.putpixel((0, y), tuple(round(a + (b - a) * t) for a, b in zip(TOP, BOTTOM)))
card = column.resize((W * S, H * S)).convert("RGBA")

# 둥근 네모 테두리의 둘레를 따라가는 점들 (위 가운데에서 시계 방향)
cx, cy, half, r, width = 900, 600, 330, 120, 78
def perimeter(n=720):
    pts, straight = [], 2 * (half - r)
    segs = []
    for side in range(4):
        segs.append(("line", side)); segs.append(("arc", side))
    total = 4 * straight + 4 * (math.pi * r / 2)
    for i in range(n + 1):
        d = (i / n) * total + straight / 2  # 위 가운데에서 시작
        d %= total
        for k in range(4):
            if d <= straight:
                # 변 k: 0 위(→), 1 오른쪽(↓), 2 아래(←), 3 왼쪽(↑)
                s = -half + r + d
                p = [(s, -half), (half, s), (-s, half), (-half, -s)][k]
                break
            d -= straight
            arc = math.pi * r / 2
            if d <= arc:
                a = -math.pi / 2 + k * math.pi / 2 + d / r
                c = [(half - r, -half + r), (half - r, half - r), (-half + r, half - r), (-half + r, -half + r)][k]
                p = (c[0] + r * math.cos(a), c[1] + r * math.sin(a))
                break
            d -= arc
        pts.append((round((cx + p[0]) * S), round((cy + p[1]) * S)))
    return pts

def stroke(pts, color):
    layer = Image.new("RGBA", card.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    d.line(pts, fill=color, width=width * S, joint="curve")
    for p in (pts[0], pts[-1]):
        d.ellipse([p[0] - width * S // 2, p[1] - width * S // 2, p[0] + width * S // 2, p[1] + width * S // 2], fill=color)
    card.alpha_composite(layer)

pts = perimeter()
stroke(pts, (255, 255, 255, 90))                       # 남은 테
stroke(pts[:round(len(pts) * 0.62)], (255, 255, 255, 255))  # 지난 시간
end = pts[round(len(pts) * 0.62)]
d = ImageDraw.Draw(card)
for rad, col in ((95, (255, 205, 70, 255)), (70, (255, 255, 255, 255))):
    d.ellipse([end[0] - rad * S, end[1] - rad * S, end[0] + rad * S, end[1] + rad * S], fill=col)
card.convert("RGB").resize((W, H), Image.LANCZOS).save(Path(__file__).with_name("card.png"))
