"""Compile Echo Ledger's UI geometry to uncompressed, straight-alpha TGA."""
from math import cos, sin, pi, exp
from pathlib import Path
from PIL import Image, ImageDraw

OUT = Path(__file__).resolve().parents[1] / "EchoLedger"


def glyph(index):
    # 128 px cells with transparent gutters, sampled at 4x resolution.
    mask = Image.new("L", (512, 512))
    draw = ImageDraw.Draw(mask)

    def dot(x, y, radius, value=255):
        draw.ellipse(((x-radius)*4, (y-radius)*4, (x+radius)*4, (y+radius)*4), value)

    def stroke(points, width=14):
        draw.line([(round(x*4), round(y*4)) for x, y in points], 255, width*4, joint="curve")
        for x, y in (points[0], points[-1]):
            dot(x, y, width/2)

    if index == 0:
        teeth = []
        for i in range(8):
            for offset, radius in [(-.48, 41), (-.27, 43), (-.19, 55), (.19, 55), (.27, 43)]:
                a = (i+offset)*pi/4
                teeth.append((256+4*radius*cos(a), 256+4*radius*sin(a)))
        draw.polygon(teeth, 255)
        dot(64, 64, 22, 0)
    elif index == 1:
        curve = [(38, 40), (41, 32), (49, 24), (60, 20), (71, 20),
                 (82, 24), (89, 32), (91, 41), (89, 50), (83, 58),
                 (69, 68), (64, 75), (64, 81)]
        stroke(curve, 16)
        dot(64, 105, 10)
    elif index == 2:
        stroke([(29, 29), (99, 99)])
        stroke([(29, 99), (99, 29)])
    elif index == 3:
        stroke([(64+42*cos(i*pi/180), 65+42*sin(i*pi/180)) for i in range(-144, 161)])
        draw.polygon([(43*4, 55*4), (10*4, 55*4), (10*4, 15*4)], 255)
    elif index in (4, 5):
        stroke([(23, 64), (105, 64)])
        if index == 5:
            stroke([(64, 23), (64, 105)])
    return mask.resize((128, 128), Image.Resampling.LANCZOS)


def finish(name, profile):
    texture = Image.new("RGBA", (512, 64))
    for y in range(64):
        v = y/63
        for x in range(512):
            shade = round(255*min(1, max(0, profile(x/511, v))))
            texture.putpixel((x, y), (shade, shade, shade, 255))
    texture.save(OUT / (name+".tga"))


def build_ranks():
    """Original, tintable rank silhouettes with dark keylines for bright terrain."""
    sheet = Image.new("RGBA", (512, 256))
    for cell in range(8):
        tile = Image.new("RGBA", (512, 512))
        ink = ImageDraw.Draw(tile)
        dark, light = (12, 14, 26, 255), (255, 255, 255, 255)

        def polygon(points, color=light, edge=5):
            pts = [(x*4, y*4) for x, y in points]
            ink.polygon(pts, fill=color, outline=dark, width=edge*4)

        def disk(x, y, radius, color):
            ink.ellipse(((x-radius)*4, (y-radius)*4, (x+radius)*4, (y+radius)*4), color)

        if cell == 0:  # Skull
            polygon([(9,52),(15,30),(36,12),(64,6),(92,12),(113,30),(119,52),
                     (115,80),(96,89),(92,115),(36,115),(32,89),(13,80)])
            for x in (42,86):
                disk(x,57,15,dark)
            polygon([(64,71),(54,87),(74,87)],dark)
            for x in (53,75):
                ink.rectangle((4*(x-4),388,4*(x+4),470),dark)
        elif cell == 1:  # Reinforcements
            for y in (6,48):
                polygon([(8,y+30),(64,y),(120,y+30),(120,y+68),(64,y+39),(8,y+68)])
        elif cell == 2:  # Common
            disk(64,64,39,dark)
            disk(64,64,30,light)
            disk(64,64,12,dark)
        elif cell == 3:  # Rare
            polygon([(64,3),(83,43),(124,64),(83,85),(64,125),(45,85),(4,64),(45,43)])
        elif cell == 4:  # Winged gem
            for side in (-1,1):
                polygon([(64+side*x,y) for x,y in [(17,45),(62,20),(55,68),(26,88)]])
            polygon([(64,6),(102,61),(64,122),(26,61)])
            polygon([(64,38),(77,61),(64,85),(51,61)],dark)
        elif cell == 5:  # Elite
            polygon([(5,21),(41,49),(64,7),(87,49),(123,21),(107,110),(21,110)])
            ink.rectangle((75,317,437,353),dark)
        elif cell == 6:  # Minor
            polygon([(10,25),(64,58),(118,25),(118,67),(64,105),(10,67)])
        else:  # Level warning
            polygon([(64,4),(125,113),(3,113)])
            ink.rectangle((226,150,286,300),dark)
            disk(64,92,9,dark)
        sheet.paste(tile.resize((128,128), Image.Resampling.LANCZOS), (cell%4*128,cell//4*128))
    sheet.save(OUT / "Ranks.tga")


def build():
    build_ranks()
    atlas = Image.new("RGBA", (512, 256), (255, 255, 255, 0))
    alpha = atlas.getchannel("A")
    for index in range(6):
        alpha.paste(glyph(index), ((index % 4)*128, (index//4)*128))
    atlas.putalpha(alpha)
    atlas.save(OUT / "Controls.tga")
    finish("Prism", lambda x, y: .91-.23*y+.075*x+.05*cos(12*pi*x-3*y)
           + .14*exp(-((y-.06)/.04)**2) + .09*exp(-((y-.96)/.06)**2))
    finish("Aurora", lambda x, y: .70+.24*sin(pi*y)+.06*cos(5*pi*x+2*y)
           + .08*exp(-((y-.40-.16*cos(3*pi*x))/.12)**2))


if __name__ == "__main__":
    build()
