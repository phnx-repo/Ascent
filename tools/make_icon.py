"""Draws the Ascent app icon (a gold mountain peak on black) with plain shapes.
Run: python tools/make_icon.py   (needs Pillow). Writes the 1024x1024 icon PNG."""
from PIL import Image, ImageDraw

SIZE = 1024
GOLD = (245, 184, 61)
DARK_GOLD = (150, 105, 30)
BG = (12, 12, 14)

img = Image.new("RGB", (SIZE, SIZE), BG)
d = ImageDraw.Draw(img)

# Back peak (darker), then the main peak in front. Both sit centred on a ground line.
d.polygon([(640, 360), (900, 780), (380, 780)], fill=DARK_GOLD)
d.polygon([(450, 230), (800, 780), (124, 780)], fill=GOLD)
# Snow cap: a light triangle on the top of the main peak, with a zig-zag bottom edge.
d.polygon([(450, 230), (546, 381), (500, 350), (450, 392), (400, 350), (354, 381)], fill=(255, 236, 190))
# Ground line.
d.rectangle([(124, 780), (900, 806)], fill=GOLD)

img.save("Ascent/Assets.xcassets/AppIcon.appiconset/icon-1024.png")
print("icon written")
