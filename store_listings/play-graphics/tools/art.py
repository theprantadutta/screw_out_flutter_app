"""Draws the bolder Play icon and feature graphic in the blueprint style, as
SVG rendered to PNG with headless Chrome. Usage: python art.py
Rule: only the blueprint tokens (lib/core/theme/blueprint_tokens.dart). Flat
line work on the blue sheet, small yellow accents. No gloss, no new colours."""
import math, os, pathlib, subprocess, tempfile

HERE = pathlib.Path(__file__).resolve().parent
ROOT = HERE.parents[2]
OUT = HERE.parent / "options"
CHROME = os.environ.get("CHROME", r"C:\Program Files\Google\Chrome\Application\chrome.exe")
SHEET, INK, GOLD, WHITE, HOLE = "#1E4B7E", "#0F2A4D", "#F2C14E", "#FFFFFF", "#163A63"
PLATES = ["#2A5B93", "#2E6299", "#336AA3", "#3A73AD"]

DEFS = """
<pattern id="minor" width="64" height="64" patternUnits="userSpaceOnUse"><path d="M64 0H0V64" fill="none" stroke="#fff" stroke-opacity=".07" stroke-width="2"/></pattern>
<pattern id="major" width="256" height="256" patternUnits="userSpaceOnUse"><path d="M256 0H0V256" fill="none" stroke="#fff" stroke-opacity=".13" stroke-width="3"/></pattern>
<pattern id="hatch" width="22" height="22" patternUnits="userSpaceOnUse" patternTransform="rotate(45)"><path d="M0 0V22" stroke="#fff" stroke-opacity=".3" stroke-width="4"/></pattern>
<pattern id="dots" width="22" height="22" patternUnits="userSpaceOnUse"><circle cx="11" cy="11" r="3" fill="#fff" fill-opacity=".3"/></pattern>
<filter id="soft" x="-30%" y="-30%" width="160%" height="160%"><feGaussianBlur stdDeviation="12"/></filter>
"""

def sheet(w, h):
    return f'<rect width="{w}" height="{h}" fill="{SHEET}"/><rect width="{w}" height="{h}" fill="url(#minor)"/><rect width="{w}" height="{h}" fill="url(#major)"/>'

def screw(x, y, r, rot=0, fill=SHEET):
    """The in-game screw head: sheet blue, white ring, white cross."""
    w, l = r * .22, r * 1.02
    return (f'<circle cx="{x}" cy="{y+r*.2}" r="{r}" fill="#05142D" opacity=".5" filter="url(#soft)"/><g transform="translate({x} {y}) rotate({rot})">'
            f'<circle r="{r*.92}" fill="{fill}" stroke="#fff" stroke-width="{r*.16}"/><rect x="{-l/2}" y="{-w/2}" width="{l}" height="{w}" rx="{w*.2}" fill="#fff"/>'
            f'<rect x="{-w/2}" y="{-l/2}" width="{w}" height="{l}" rx="{w*.2}" fill="#fff"/></g>')

def plate(x, y, w, h, r, fill, rot=0, pat=None, sw=6):
    s = f'<g transform="rotate({rot} {x+w/2} {y+h/2})"><rect x="{x+8}" y="{y+20}" width="{w-16}" height="{h-8}" rx="{r}" fill="#05142D" opacity=".6" filter="url(#soft)"/>'
    s += f'<rect x="{x}" y="{y}" width="{w}" height="{h}" rx="{r}" fill="{PLATES[fill]}" stroke="#fff" stroke-width="{sw}"/>'
    if pat: s += f'<rect x="{x}" y="{y}" width="{w}" height="{h}" rx="{r}" fill="url(#{pat})"/>'
    return s + '</g>'

def arrow(cx, cy, r, a0, a1, w):
    p = lambda a, q=r: (cx+q*math.cos(math.radians(a)), cy+q*math.sin(math.radians(a)))
    (x0, y0), (x1, y1), t = p(a0), p(a1), p(a1-w/r*100)
    i, o = p(a1, r-w*1.2), p(a1, r+w*1.2)
    return (f'<path d="M{x0:.1f} {y0:.1f}A{r} {r} 0 0 0 {x1:.1f} {y1:.1f}" fill="none" stroke="{GOLD}" stroke-width="{w}" stroke-linecap="round"/>'
            f'<polygon points="{i[0]:.1f},{i[1]:.1f} {o[0]:.1f},{o[1]:.1f} {t[0]:.1f},{t[1]:.1f}" fill="{GOLD}"/>')

def mark(cy, r, ring, cross, aw, ar, cl=True):
    s = ''
    if cl:
        s = f'<g stroke="#fff" stroke-opacity=".75" stroke-width="18" stroke-linecap="round"><path d="M56 {cy}H968M512 {cy-r-150}V{min(cy+r+140,984)}" stroke-dasharray="96 30 18 30"/></g>'
    w, l = cross
    s += f'<circle cx="512" cy="{cy}" r="{r}" fill="{SHEET}" stroke="#fff" stroke-width="{ring}"/>'
    s += f'<rect x="{512-l/2}" y="{cy-w/2}" width="{l}" height="{w}" rx="14" fill="#fff"/><rect x="{512-w/2}" y="{cy-l/2}" width="{w}" height="{l}" rx="14" fill="#fff"/>'
    return s + arrow(512, cy, ar, -32, -122, aw)

ICONS = {
    # 1: today's mark, larger and heavier
    "icon-1": sheet(1024, 1024) + mark(556, 292, 62, (78, 330), 60, 404),
    # 2: the same mark screwed into a hatched plate from the game
    "icon-2": sheet(1024, 1024) + plate(96, 240, 832, 676, 150, 3, 0, "hatch", 26) + mark(566, 262, 56, (72, 296), 58, 372, False),
    # 3: the mark inverted: white head, blue cross, strongest at tiny sizes
    "icon-3": sheet(1024, 1024) + mark(556, 292, 62, (78, 330), 60, 404)
              + f'<circle cx="512" cy="556" r="322" fill="#fff"/><rect x="342" y="512" width="340" height="88" rx="14" fill="{SHEET}"/><rect x="468" y="386" width="88" height="340" rx="14" fill="{SHEET}"/>',
}

def svg(w, h, body, vb=None):
    return f'<svg xmlns="http://www.w3.org/2000/svg" width="{w}" height="{h}" viewBox="{vb or f"0 0 {w} {h}"}"><defs>{DEFS}</defs>{body}</svg>'

def render(html, w, h, out):
    f = pathlib.Path(tempfile.mkdtemp()) / "a.html"
    f.write_text(f'<!doctype html><meta charset="utf-8"><style>*{{margin:0}}body{{width:{w}px;height:{h}px;overflow:hidden}}</style>{html}', encoding="utf-8")
    subprocess.run([CHROME, "--headless=new", "--disable-gpu", "--hide-scrollbars", "--allow-file-access-from-files", "--force-device-scale-factor=1",
                    f"--window-size={w},{h}", "--virtual-time-budget=3000", f"--screenshot={out}", f.as_uri()], check=True, capture_output=True)

FONT = f'''<style>@font-face{{font-family:SG;src:url("{(ROOT/'assets/fonts/SpaceGrotesk-Variable.ttf').as_uri()}");font-weight:300 700}}
@font-face{{font-family:JB;src:url("{(ROOT/'assets/fonts/JetBrainsMono-Variable.ttf').as_uri()}");font-weight:100 800}}</style>'''

def feature():
    g = plate(520, 34, 432, 432, 72, 0) + screw(886, 100, 36, 12) + screw(886, 400, 36, 40) + screw(586, 400, 36, 20)
    g += plate(600, 100, 290, 290, 145, 1, 0, "hatch") + plate(480, 218, 512, 96, 48, 3, -10, "dots") + screw(540, 302, 36, 8) + screw(932, 232, 36, 30)
    g += screw(600, 106, 62, 18) + arrow(600, 106, 86, -28, -128, 13)
    t = (f'<text x="50" y="222" font-family="SG" font-weight="700" fill="#fff" letter-spacing="-5" font-size="142">Screw</text>'
         f'<text x="50" y="348" font-family="SG" font-weight="700" fill="#fff" letter-spacing="-5" font-size="142">Out.</text>'
         f'<text x="56" y="414" font-family="JB" font-weight="700" fill="{GOLD}" letter-spacing="2" font-size="28">A PUZZLE OF LAYERS</text>')
    return FONT + svg(1024, 500, sheet(1024, 500) + g + t)

if __name__ == "__main__":
    OUT.mkdir(exist_ok=True)
    for n, b in ICONS.items():
        render(svg(512, 512, b, "0 0 1024 1024"), 512, 512, OUT / f"{n}-512.png")
    render(feature(), 1024, 500, OUT / "feature-1024x500.png")
