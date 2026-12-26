"""Draw the original 64 px motion sprites. Development dependency: Pillow."""
import math
from pathlib import Path
from PIL import Image, ImageDraw, ImageFilter

atlas = Image.new("RGBA", (512, 256))
S = 4


def sprite(i):
    im = Image.new("L", (64*S, 64*S))
    d = ImageDraw.Draw(im)

    def shape(points, a=255):
        d.polygon([(round(x*S), round(y*S)) for x, y in points], a)

    def oval(x, y, r, a=255, border=0):
        pos = ((x-r)*S, (y-r)*S, (x+r)*S, (y+r)*S)
        if border:
            d.ellipse(pos, outline=a, width=border*S)
        else:
            d.ellipse(pos, a)

    def path(points, width=2, a=255):
        d.line([(x*S, y*S) for x, y in points], a, width*S, joint="curve")

    def star(n, radius, core, angle=0):
        pts = []
        for j in range(2*n):
            a = math.pi*j/n+angle
            r = radius if j % 2 == 0 else core
            pts.append((32+r*math.cos(a), 32+r*math.sin(a)))
        shape(pts)

    if i == 0:  # ember
        shape([(16,45),(21,30),(36,6),(34,24),(44,16),(49,39),(38,56),(26,54)])
        oval(32,40,9)
    elif i == 1:
        star(4,29,6)
    elif i == 2:
        shape([(2,32),(48,26),(62,32),(48,38)])
    elif i == 3:
        for x in range(10,55,11):
            path([(x-6,43),(x+6,21)],5,80+x*3)
    elif i == 4:
        shape([(4,8),(32,13),(46,24),(55,51),(25,48),(12,36)])
        path([(12,17),(56,55)],3,40)
    elif i == 5:
        oval(32,32,12)
    elif i == 6:
        star(8,29,5)
    elif i == 7:
        for x in range(3,53):
            oval(x,32,(x/14)+1,x*4)
        oval(51,32,7)
    elif i == 8:
        path([(9,45),(22,18),(38,18),(25,45)],5)
        path([(40,45),(53,18)],5)
    elif i == 9:
        for x in range(6,60,10):
            path([(x,18),(x,46 if x%20==6 else 32)],4)
    elif i == 10:
        shape([(1,32),(54,25),(62,31),(54,37)])
        path([(11,42),(43,42)],2,155)
    elif i == 11:
        for y in range(14,55,9):
            path([(6,y),(58,y)],3,255-(y-14)*4)
    elif i == 12:  # droplet with tapering neck
        shape([(12,3),(52,3),(41,8),(37,14),(37,27),(44,40),
               (20,40),(27,27),(27,14),(23,8)])
        oval(32,46,13)
        oval(34,47,8,190)
        oval(27,42,3)
    elif i == 13:
        oval(32,32,23,200,4)
        oval(24,21,5)
    elif i == 14:
        for y in (22,34):
            path([(x, y+7*math.sin(x/8)) for x in range(4,61)],4)
    elif i == 15:
        shape([(9,8),(26,12),(37,20),(46,39),(42,54),(26,47),(14,27)])
        path([(15,13),(37,40)],2,95)
    elif i == 16:
        for j in range(8):
            a = j*math.pi/4
            oval(32+16*math.cos(a),32+16*math.sin(a),9,230,3)
        oval(32,32,6)
    elif i == 17:
        shape([(32,4),(48,30),(32,60),(16,30)])
        shape([(32,14),(42,30),(32,49)],120)
    elif i == 18:
        for y,row in enumerate(("01100110","11111111","11111111","01111110","00111100","00011000")):
            for x,ch in enumerate(row):
                if ch=="1":
                    d.rectangle((S*(8+6*x),S*(14+6*y),S*(14+6*x),S*(20+6*y)),255)
    else:
        for x,y in [(10,12),(29,27),(46,8),(9,45),(45,47)]:
            d.rectangle((x*S,y*S,(x+9)*S,(y+9)*S),255)
    if i < 18:
        soft = im.filter(ImageFilter.GaussianBlur(4*S))
        im = Image.composite(Image.new("L", im.size, 255), soft, im)
    result = Image.new("RGBA", im.size, "white")
    result.putalpha(im)
    return result.resize((64,64), Image.Resampling.LANCZOS)


for i in range(20):
    atlas.paste(sprite(i), (64*(i%8), 64*(i//8)))
atlas.save(Path(__file__).resolve().parents[1]/"EchoLedger"/"Motion.tga")
