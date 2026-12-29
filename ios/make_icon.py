# Makes the App Store icon, the launch pictures and the web icon from the game's own chick model.
# art/icon_chick.png is rendered by tools/render_icon.tscn (see there). Usage, from the project folder:
#   python ios/make_icon.py
from PIL import Image

SKY = (120, 200, 255)

src = Image.open('art/icon_chick.png').convert('RGBA')
chick = src.crop(src.getchannel('A').point(lambda v: 255 if v > 20 else 0).getbbox())


def picture(size, height):
    width = round(chick.width * height / chick.height)
    front = chick.resize((width, height), Image.LANCZOS)
    out = Image.new('RGB', (size, size), SKY)
    out.paste(front, ((size - width) // 2, (size - height) // 2), front)
    return out


picture(1024, 850).save('ios/icon_1024.png', optimize=True)
picture(400, 336).save('ios/launch_2x.png', optimize=True)
picture(600, 504).save('ios/launch_3x.png', optimize=True)
picture(512, 430).save('icon_512.png', optimize=True)
