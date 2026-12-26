"""Rebuild the original Ledger theme atlas with Pillow and NumPy (development only)."""
from pathlib import Path
import math
import numpy as np
from PIL import Image, ImageDraw, ImageColor

S = 3
atlas = Image.new("RGBA", (1024, 1024))
rng = np.random.default_rng(746)
# foundation, upper field, metal, glint, jewel
themes = [
    ("141118","43302b","bd8744","ffe09b","ed5950"),
    ("09121c","192e40","5282a0","c8edff","62dcff"),
    ("071918","163e35","6da88a","e1fcc2","56f9bd"),
    ("0d0e24","39255b","9984df","ffdcff","6dddfa"),
    ("10151a","293039","ce692a","ffdc95","ff9736"),
]


def tile(index, role, w, h):
    base, top, metal, light, jewel = [ImageColor.getrgb("#"+v) for v in themes[index]]
    yy, xx = np.mgrid[0:h*S, 0:w*S]
    u, v = xx/(w*S-1), yy/(h*S-1)
    if role == "icon":
        im = Image.new("RGBA", (w*S, h*S))
    else:
        fac = {"panel":.47, "control":.83, "header":.72, "selected":1,
               "row":.44, "alt":.26, "bar":1}[role]
        t = (.31+.53*(1-v)+.12*np.cos(5*u))*fac
        if index == 0:
            t += .06*np.sin(11*u+17*v)+.06*np.cos(40*v-6*u)
        if index == 2:
            t += .08*np.cos(6*u+np.sin(5*v))+.05*np.sin(12*u+2*v)
        if index == 3:
            t += .2*np.exp(-30*(v-.9+.6*u)**2)
        rgb = np.array(base)+t[:,:,None]*(np.array(top)-base)
        if role == "selected":
            rgb = rgb*.84+np.array(jewel)*.19
        if role == "bar":
            val = [
                166+60*(1-v)+26*(v<.42)+9*np.cos(28*v),
                242-28*u,
                212+28*np.sin(3*u+v)+12*np.cos(12*u+4*v),
                188+35*(1-v)+29*np.cos(7*u+v*2),
                238-44*v-18*((xx//S+yy//S)%13<3)
            ][index]
            rgb = np.repeat(val[:,:,None],3,axis=2)
        grain = [9,0,3,3,1][index]
        rgb += rng.normal(0,grain,(h*S,w*S,1))
        im = Image.fromarray(np.uint8(rgb.clip(0,255))).convert("RGBA")
    art = Image.new("RGBA",im.size)
    d = ImageDraw.Draw(art)
    def line(pts, color, width=1, opacity=255):
        d.line([(round(x*S),round(y*S)) for x,y in pts], (*color,opacity), max(1,round(width*S)),joint="curve")
    def poly(pts,color,a=255):
        d.polygon([(round(x*S),round(y*S)) for x,y in pts],(*color,a))
    def diamond(x,y,r,c,a=255):
        poly([(x-r,y),(x,y-r),(x+r,y),(x,y+r)],c,a)
    def box(p,color,width=1,alpha=255):
        line([(p,p),(w-p,p),(w-p,h-p),(p,h-p),(p,p)],color,width,alpha)
    if role=="bar":
        line([(0,2),(w,2)],(255,)*3,3,170)
        line([(0,h-2),(w,h-2)],(0,)*3,4,70)
        if index==3:
            for i in range(65):
                diamond(rng.uniform(0,w),rng.uniform(0,h),rng.uniform(.5,2),(255,)*3,190)
        if index==4:
            for x in range(32,w,32):
                line([(x,0),(x,14)],(0,)*3,2,100)
    elif role in ("row","alt"):
        if index!=1:
            line([(1,h-1),(w-1,h-1)],metal,1,55)
    else:
        large = role in ("panel","icon")
        if role=="panel":
            if index==3:
                for _ in range(130):
                    diamond(rng.uniform(0,w),rng.uniform(0,h),rng.uniform(.2,1.1),light,90)
            if index==4:
                for x in range(10,w,12):
                    line([(x,0),(x,h)],metal,.34,19)
                for y in range(10,h,12):
                    line([(0,y),(w,y)],metal,.34,19)
        if index==0:
            box(2,base,5);box(2,metal,2.4);box(1,light,.8);box(4,metal,.8,170)
            line([(6,5),(w-6,5)],light,.8,125)
        elif index==1:
            box(1,metal,1.2,155)
            line([(0,h-1),(w,h-1)],light,1.3,90)
        elif index==2:
            box(1.3,metal,1.6,150)
        elif index==3:
            box(1.3,metal,1.6,170)
        else:
            box(1,metal,1.4,110)
        if role=="selected":
            line([(3,4),(3,h-4)],jewel,6)
            line([(5,h-2),(w-4,h-2)],light,2,200)
        for flip in range(4):
            corner = Image.new("RGBA",art.size)
            d = ImageDraw.Draw(corner)
            k = 1 if large else .58
            def path(points,col,width=1,alpha=255):
                line([(x*k,y*k) for x,y in points],col,width*k,alpha)
            if index==0:
                path([(1,32),(5,20),(5,12),(12,5),(20,5),(32,1)],base,5)
                path([(1,32),(5,20),(5,12),(12,5),(20,5),(32,1)],light,1.6)
                path([(2,28),(8,17),(17,8),(28,2)],metal,2)
                diamond(6*k,6*k,5*k,metal);diamond(6*k,6*k,3*k,light)
                diamond(6*k,6*k,2*k,jewel)
            elif index==1:
                if large:
                    path([(2,10),(2,2),(10,2)],light,1.6,200)
            elif index==2:
                for axis in (0,1):
                    curve=[(x,3+12*math.exp(-x/9)+2*math.sin(x/8)) for x in range(2,46)]
                    path([p[::-1] if axis else p for p in curve],light,1,175)
                    for x,y in [(8,8),(16,5),(27,3)]:
                        pts=[(x,y),(x+3,y+4),(x+11,y+5),(x+6,y+1)]
                        poly([((b if axis else a)*k,(a if axis else b)*k) for a,b in pts],metal,220)
                diamond(5*k,5*k,3*k,jewel)
            elif index==3:
                path([(2,34),(8,17),(4,5),(21,9),(31,3)],metal,1.2)
                for x,y in [(8,17),(21,9),(31,3)]:
                    diamond(x*k,y*k,1.8*k,jewel)
                diamond(5*k,5*k,4*k,light)
            else:
                path([(2,22),(2,10),(10,2),(34,2)],jewel,2.7)
                for x in (13,19,25):
                    path([(x,8),(x+3,4)],light,2,185)
            if flip&1: corner=corner.transpose(Image.Transpose.FLIP_LEFT_RIGHT)
            if flip&2: corner=corner.transpose(Image.Transpose.FLIP_TOP_BOTTOM)
            art.alpha_composite(corner)
    return Image.alpha_composite(im,art).resize((w,h),Image.Resampling.LANCZOS)


for i in range(5):
    for role,x,y,w,h in [("panel",0,0,384,192),("control",384,0,256,64),
                        ("selected",384,64,256,64),("header",384,128,256,64),
                        ("bar",640,0,256,64),("row",640,64,256,64),
                        ("alt",640,128,256,64),("icon",896,0,128,128)]:
        atlas.paste(tile(i,role,w,h),(x,200*i+y))
atlas.save(Path(__file__).resolve().parents[1]/"EchoLedger"/"Themes.tga")
