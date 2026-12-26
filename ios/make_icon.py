# Cuts the chick out of art/concepts/chick.png and makes the App Store icon and the launch pictures.
# Usage, from the project folder:  python ios/make_icon.py
from PIL import Image, ImageDraw, ImageFilter
import numpy as np

SKY = (120, 200, 255)
FEET_ROW = 385  # below this row of the crop the floor shadow must go and gaps stay open

src = Image.open('art/concepts/chick.png').convert('RGB').crop((55, 170, 375, 615))
a = np.asarray(src).astype(float)
sat = a.max(2) - a.min(2)  # the grey room has almost none
low = np.full(sat.shape, 22.0)
low[FEET_ROW:] = 95.0
matte = np.clip((sat - low) / 38.0, 0, 1)
hard = Image.fromarray(((sat > low + 18) * 255).astype('uint8'))


def grown(mask, size):
    kind = ImageFilter.MaxFilter(size) if size > 0 else ImageFilter.MinFilter(-size)
    return np.asarray(Image.fromarray((mask * 255).astype('uint8')).filter(kind)) > 0


# Eyes and their highlights are holes in the matte: everything the outside cannot reach is inside.
field = Image.new('L', (hard.width + 2, hard.height + 2), 0)
field.paste(hard, (1, 1))
ImageDraw.floodfill(field, (0, 0), 128)
body = np.asarray(field)[1:-1, 1:-1] != 128
body[FEET_ROW:] &= np.asarray(hard)[FEET_ROW:] > 0
core = grown(body, -5)
matte[core] = 1
matte[~grown(body, 3)] = 0

# Edge pixels take the colour of the solid part next to them, so no grey rim is left.
solid, col = core.copy(), a.copy()
for _ in range(8):
    acc, n = np.zeros_like(col), np.zeros(solid.shape)
    for dy in (-1, 0, 1):
        for dx in (-1, 0, 1):
            s = np.roll(solid, (dy, dx), (0, 1))
            acc += np.roll(col, (dy, dx), (0, 1)) * s[..., None]
            n += s
    new = ~solid & (n > 0)
    col[new] = acc[new] / n[new][:, None]
    solid |= new
rgb = Image.fromarray(col.clip(0, 255).astype('uint8'))
alpha = Image.fromarray((matte * 255).astype('uint8'))
box = alpha.point(lambda v: 255 if v > 100 else 0).getbbox()
box = (box[0] - 2, box[1] - 2, box[2] + 2, box[3] + 2)
rgb, alpha = rgb.crop(box), alpha.crop(box)


def picture(size, height):
    width = round(rgb.width * height / rgb.height)
    front = rgb.resize((width, height), Image.LANCZOS).filter(ImageFilter.UnsharpMask(2, 60, 2))
    edge = alpha.resize((width, height), Image.BICUBIC).filter(ImageFilter.GaussianBlur(height / 260))
    edge = edge.point(lambda v: max(0, min(255, int((v - 128) * 2.6 + 128))))
    out = Image.new('RGB', (size, size), SKY)
    out.paste(front, ((size - width) // 2, (size - height) // 2), edge)
    return out


picture(1024, 850).save('ios/icon_1024.png')
picture(400, 336).save('ios/launch_2x.png')
picture(600, 504).save('ios/launch_3x.png')
