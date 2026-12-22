"""Composes the Play screenshots from the real game captures in ../captures (see
capture_test.dart), blueprint style only: phone 1080 x 1920, 7-inch tablet
1440 x 2560, 10-inch tablet 2560 x 1440. Usage: python shots.py"""
from concurrent.futures import ThreadPoolExecutor

from art import FONT, GOLD, HERE, INK, SHEET, render, sheet, svg

CAP, OUT = HERE.parent / "captures", HERE.parent
# file, capture, figure label, two headline lines, sub line
SHOTS = [
    ("01-unscrew", "sheet-85", "CORE LOOP", "Unscrew it.", "Plate by plate.", "A calm puzzle of layers"),
    ("02-tray", "sheet-93", "THE TRAY", "Plan ahead.", "The tray is small.", "Free a plate and its screws clear out"),
    ("03-layers", "sheet-90", "LAYERS", "What comes", "off first?", "Every sheet can be solved"),
    ("04-hint", "sheet-65", "HINTS", "Stuck?", "Take a nudge.", "A hint rings one useful screw"),
    ("05-daily", "daily", "DAILY", "A fresh sheet", "every day.", "The same puzzle for everyone"),
    ("06-calm", "sheet-81", "NO RUSH", "No timer.", "No lives.", "Play at your own pace, even offline"),
    ("07-themes", "themes", "THEMES", "Make it", "your workshop.", "Themes never change the rules"),
    ("08-map", "map", "CAMPAIGN", "Chapter", "by chapter.", "Each one adds one new idea"),
]

def caption(x, y, k, i, fig, l1, l2, sub, end):
    """Figure label, dimension line, headline and sub line. k scales the type."""
    size = 122 if max(len(l1), len(l2)) > 15 else 134
    return (f'<g transform="translate({x} {y}) scale({k})"><text x="6" y="0" font-family="JB" font-weight="700" font-size="30" letter-spacing="4" fill="{GOLD}">FIG. {i:02d} · {fig}</text>'
            f'<path d="M{52+22*(len(fig)+9)} -10H{end}M{end} -24V4" stroke="#fff" stroke-opacity=".7" stroke-width="3" fill="none"/>'
            f'<g font-family="SG" font-weight="700" font-size="{size}" letter-spacing="-5" fill="#fff"><text y="142">{l1}</text><text y="274">{l2}</text></g>'
            f'<text x="6" y="352" font-family="SG" font-weight="500" font-size="44" fill="#fff" fill-opacity=".85">{sub}</text></g>')

def page(w, h, frame, img, cap, text, out):
    (fx, fy, fw, fh, b, r), (iw, il, it) = frame, img
    html = FONT + f'''<style>.p{{position:absolute;left:{fx}px;top:{fy}px;width:{fw}px;height:{fh}px;border:{b}px solid #fff;border-radius:{r}px;overflow:hidden;background:{SHEET};box-shadow:{b*1.6}px {b*1.6}px 0 0 {INK}}}
.p img{{position:absolute;left:{il}px;top:{it}px;width:{iw}px}} .l{{position:absolute;left:0;top:0}}</style>
<div class="l">{svg(w, h, sheet(w, h))}</div><div class="p"><img src="{(CAP / (cap + ".png")).as_uri()}"></div><div class="l">{svg(w, h, text)}</div>'''
    render(html, w, h, out)

def shot(i, name, cap, fig, l1, l2, sub):
    # Boards are cropped and enlarged so the plates fill the picture.
    board, t = cap.startswith("sheet"), "tablet-" + cap
    cp = lambda *a: caption(*a[:3], i, fig, l1, l2, sub, a[3])
    page(1080, 1920, (62, 520, 936, 1460, 10, 64), (1180, -122, -500 if cap == "sheet-81" else -410) if board else (936, 0, -80),
         cap, cp(66, 104, 1, 942), OUT / "screenshots" / f"{name}.png")
    page(1440, 2560, (84, 700, 1246, 1940, 13, 84), (1300, -27, -370) if board else (1246, 0, -70),
         t, cp(88, 142, 1.33, 942), OUT / "screenshots-tablet-7in" / f"{name}.png")
    page(2560, 1440, (1230, 84, 1220, 1246, 13, 84) if board else (1330, 84, 1040, 1500, 13, 84), (1330, -55, -400) if board else (1040, 0, -60),
         t, cp(110, 560, 1.12, 942 if board else 1010), OUT / "screenshots-tablet-10in" / f"{name}.png")

if __name__ == "__main__":
    for d in ("screenshots", "screenshots-tablet-7in", "screenshots-tablet-10in"):
        (OUT / d).mkdir(exist_ok=True)
    with ThreadPoolExecutor(4) as pool:
        list(pool.map(lambda a: shot(*a), [(n, *a) for n, a in enumerate(SHOTS, 1)]))
