"""Writes icon 3 (the approved mark) into assets/brand for the app itself.
Then run: dart run flutter_launcher_icons"""
import pathlib, subprocess, tempfile
from PIL import Image
from art import CHROME, GOLD, ICONS, ROOT, SHEET, arrow, sheet, svg

B = ROOT / "assets/brand"

def png(s, size, out):
    f = pathlib.Path(tempfile.mkdtemp()) / "i.html"
    f.write_text(f'<!doctype html><style>*{{margin:0}}body{{width:{size}px;height:{size}px;overflow:hidden;background:transparent}}svg{{display:block}}</style>{s}', encoding="utf-8")
    subprocess.run([CHROME, "--headless=new", "--disable-gpu", "--hide-scrollbars", "--force-device-scale-factor=1", "--default-background-color=00000000",
                    f"--window-size={size},{size}", f"--screenshot={out}", f.as_uri()], check=True, capture_output=True)

icon = ICONS["icon-3"]
mark = icon.replace(sheet(1024, 1024), "")
rounded = f'<clipPath id="sq"><rect width="1024" height="1024" rx="224"/></clipPath><g clip-path="url(#sq)">{icon}</g>'
# 72 of 108 dp is visible: 1024 maps to 288 of 432 px, centred.
fit = lambda g: f'<g transform="translate(72 72) scale(.28125)">{g}</g>'
mono = ('<mask id="m"><rect width="1024" height="1024" fill="#fff"/><rect x="342" y="512" width="340" height="88" rx="14" fill="#000"/>'
        '<rect x="468" y="386" width="88" height="340" rx="14" fill="#000"/></mask><circle cx="512" cy="556" r="322" fill="#fff" mask="url(#m)"/>'
        + arrow(512, 556, 404, -32, -122, 60).replace(GOLD, "#FFFFFF"))
sources = {"app-icon": svg(1024, 1024, rounded), "android-adaptive-foreground": svg(432, 432, fit(mark))}
for n, s in sources.items():
    (B / f"{n}.svg").write_text(s, encoding="utf-8", newline="\n")
png(sources["app-icon"], 1024, B / "app-icon-1024.png")
png(sources["android-adaptive-foreground"], 432, B / "android-adaptive-foreground-432.png")
png(svg(432, 432, fit(mono)), 432, B / "android-monochrome-432.png")
png(svg(1024, 1024, icon), 1024, B / "app-icon-ios-1024.png")
Image.open(B / "app-icon-ios-1024.png").convert("RGB").save(B / "app-icon-ios-1024.png")
big = Image.open(B / "app-icon-1024.png").convert("RGBA")
for s in (512, 192, 96, 48):
    big.resize((s, s), Image.LANCZOS).save(B / f"app-icon-{s}.png")
