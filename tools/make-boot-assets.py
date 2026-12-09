#!/usr/bin/env python3
"""Draw the NovaOS boot logo (logo.png) for a version.
Usage: tools/make-boot-assets.py 5.0 build/overlay/common/usr/share/plymouth/themes/nova
Needs Pillow (python-pillow). Uses Poppins if it is installed, DejaVu Sans Bold otherwise."""
import glob, sys
from PIL import Image, ImageDraw, ImageFilter, ImageFont

version = sys.argv[1] if len(sys.argv) > 1 else "5.0"
out_dir = sys.argv[2] if len(sys.argv) > 2 else "."
CY, ICE = (0, 229, 255), (212, 246, 255)

def font(names, size):
    for pattern in names:
        found = glob.glob(pattern, recursive=True)
        if found:
            return ImageFont.truetype(found[0], size)
    return ImageFont.load_default(size)

big = font(["/usr/share/fonts/**/Poppins-Bold.ttf", "/usr/share/fonts/**/DejaVuSans-Bold.ttf"], 130)
small = font(["/usr/share/fonts/**/Poppins-Bold.ttf", "/usr/share/fonts/**/DejaVuSans-Bold.ttf"], 44)
W, H = 700, 260
logo = Image.new("RGBA", (W, H), (0, 0, 0, 0))
d = ImageDraw.Draw(logo)
tw = d.textlength("NovaOS", font=big)
d.text(((W - tw) / 2, 20), "NovaOS", font=big, fill=CY + (255,))
tw2 = d.textlength(version, font=small)
d.text(((W - tw2) / 2, 185), version, font=small, fill=ICE + (255,))
alpha = logo.getchannel("A").filter(ImageFilter.GaussianBlur(14)).point(lambda v: min(255, int(v * 0.85)))
glow = Image.new("RGBA", (W, H), CY + (0,))
glow.putalpha(alpha)
Image.alpha_composite(Image.alpha_composite(glow, glow), logo).save(out_dir.rstrip("/") + "/logo.png")
print("wrote", out_dir.rstrip("/") + "/logo.png for version", version)
