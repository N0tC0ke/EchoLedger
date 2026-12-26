"""Build the second original HUD texture atlas with Pillow and NumPy."""
import math
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw, ImageColor

S = 3
rng = np.random.default_rng(1285)
atlas = Image.new("RGBA", (1024, 1024))
themes = [
    ("100924","42164d","fd388f","ff8be6","2ffaff"),
    ("070e11","193223","78f020","caff55","19f5ab"),
    ("07172c","143b53","75cadd","ffeab9","ff5948"),
    ("140916","44142b","c2415d","ffa9ae","ffba57"),
    ("100d27","342563","9d62ff","ffdf64","54fbef"),
]


def tile(index, role, w, h):
    base, top, metal, light, jewel = [ImageColor.getrgb("#"+v) for v in themes[index]]
    panel = role == "panel"
    icon = role == "icon"
    selected = role == "selected"
    row = role in ("row","alt")
    if icon:
        im = Image.new("RGBA", (w*S,h*S))
    else:
        yy,xx = np.mgrid[0:h*S,0:w*S]/S
        u,v = xx/w,yy/h
        amount = .18+.32*(1-v)+.2*np.cos(5*u)**2
        if row:
            amount *= .68 if role=="row" else .28
        if index==1:
            amount += .09*np.sin(23*u+np.sin(17*v))*np.cos(21*v)
        if index==2:
            amount += rng.normal(0,.065,u.shape)
        if index==4:
            amount += .08*((xx//6+yy//6)%2)
        rgb = np.array(base)+amount[:,:,None]*(np.array(top)-base)
        if selected:
            rgb = rgb*.84+np.array(metal)*.24
        if role=="bar":
            if index==0:
                value = 242-42*v-34*(yy%8<2)+12*np.cos(4*u)
            elif index==1:
                value = 217+14*np.cos(17*u+np.sin(8*v))+21*np.cos(8*v+np.cos(13*u))
            elif index==2:
                value = 225+23*np.sin(13*u+4*v)+7*np.cos(55*u+9*v)
            elif index==3:
                value = 184+56*np.abs(1-2*v)+15*np.sin(10*u)+32*(v<.35)
            else:
                value = 235-41*(v>.74)-66*(xx%24<2)+19*(v<.22)
            rgb=np.repeat(value[:,:,None],3,axis=2)
        im=Image.fromarray(np.uint8(rgb.clip(0,255))).convert("RGBA")
    d=ImageDraw.Draw(im)

    def line(points,c,width=1):
        d.line([(round(x*S),round(y*S)) for x,y in points],c,max(1,round(width*S)),joint="curve")

    def box(x,y,a,b,c):
        d.rectangle((x*S,y*S,a*S,b*S),c)

    def dot(x,y,r,c,width=0):
        pos=((x-r)*S,(y-r)*S,(x+r)*S,(y+r)*S)
        if width:
            d.ellipse(pos,outline=c,width=round(width*S))
        else:
            d.ellipse(pos,c)

    def border(p,c,width=1):
        line([(p,p),(w-p,p),(w-p,h-p),(p,h-p),(p,p)],c,width)

    def mix(c,weight):
        return tuple(round(x+(y-x)*weight) for x,y in zip(base,c))

    if role=="bar":
        if index==1:
            for _ in range(34):
                dot(rng.integers(1,w),rng.integers(1,h),rng.integers(2,8),"#ffffff",1)
        if index==2:
            for j in range(4):
                line([(x,h-5-j*4+5*math.sin(x/16+j/2)) for x in range(w)],"#fafafa",1.3)
        if index==3:
            for x in range(16,w,32):
                line([(x-9,0),(x,11),(x+9,0)],"#999999",2)
                line([(x-9,h),(x,h-11),(x+9,h)],"#999999",2)
        line([(0,2),(w,2)],"#ffffff",2)
    elif row:
        line([(0,h-1),(w,h-1)],mix(metal,.29),1.6)
        box(0,6,2,h-6,mix(jewel,.4))
    elif index==0:
        if panel:
            for j in range(70):
                dot(rng.integers(w),rng.integers(h),rng.uniform(.3,.9),mix(light,.5))
            for y in range(-38,39):
                if y>0 and y%7<3:
                    continue
                x=math.sqrt(38**2-y*y)
                line([(306-x,124+y),(306+x,124+y)],mix((255,130-y*3,90+y*2),.49),1.2)
            line([(1,151),(383,151)],mix(metal,.68))
            for x in range(-650,1000,51):
                line([(192+(x-192)*.16,152),(x,192)],mix(jewel,.32),.8)
            for y in (155,161,171,186):
                line([(1,y),(383,y)],mix(metal,.52))
        cut=13 if icon else 9
        pts=[(0,cut),(cut,0),(w,0),(w,h-cut),(w-cut,h),(0,h),(0,cut)]
        line(pts,mix(metal,.6),6);line(pts,metal,2)
        line([(1,h*.64),(1,cut),(cut,1),(w*.45,1)],jewel,2.4)
        for x in range(3):
            line([(w-29+x*7,h-2),(w-18+x*7,h-13)],jewel,2.6)
        if not icon:
            for y in range(0,cut):
                box(0,y,cut-y,y+.8,(0,0,0,0))
                box(w-cut+y,h-y-1,w,h-y,(0,0,0,0))
    elif index==1:
        border(2,mix(jewel,.4),3)
        for x in range(w):
            depth=2+2*math.sin(x/12)**2
            for center,span in ((.05,15),(.18,8),(.61,5),(.86,10),(.97,12)):
                depth+=span*math.exp(-((x/w-center)*w/4)**2)
            if icon:
                depth*=.59
            line([(x,0),(x,depth)],mix(metal,.65),1.2)
            line([(x,depth-1),(x,depth)],light,1.2)
        for x in (4,w-5):
            for y in range(16,h,14):
                dot(x,y,rng.uniform(1,4),jewel,1)
        if panel:
            for j in range(44):
                dot(rng.integers(5,w),rng.integers(120,h),rng.integers(2,12),mix(jewel,.26),1)
        line([(0,h-1),(w,h-1)],metal,2)
    elif index==2:
        if panel:
            dot(w-62,53,36,mix(jewel,.62))
            for x in range(13,200,26):
                line([(x,40),(x+36,40)],mix(light,.17),1.2)
        elif not icon:
            dot(w-22,16,10,mix(jewel,.78))
        for layer in range(3):
            for x in range(-16,w+17,32):
                r=22 if panel else 10
                xx=x+(layer%2)*16
                y=h+2+(layer-1)*(12 if panel else 4)
                dot(xx,y,r,mix(metal,.23))
                for size in range(r,2,-4):
                    dot(xx,y,size,mix(light,.7 if size==r else .4),1.3)
        border(1,mix(light,.68),1.6)
        for x in (0,w-10):
            box(x,1,x+10,9,jewel)
            box(x+3,3,x+7,7,light)
    elif index==3:
        if panel:
            for x in (46,w-46):
                for i in range(12):
                    t=i*math.pi/6
                    dot(x+22*math.cos(t),92+22*math.sin(t),13,mix(metal,.28),1.6)
                for r in (8,17,37,42):
                    dot(x,92,r,mix(jewel,.26),1.5)
        border(2,mix(metal,.8),4);border(4,mix(jewel,.65),1)
        for x,dx in ((1,1),(w-1,-1)):
            for y,dy in ((1,1),(h-1,-1)):
                for offset in (0,5):
                    line([(x,y+dy*(26-offset)),(x+dx*6,y+dy*8),
                          (x+dx*(32-offset),y)],jewel if not offset else metal,1.6)
                dot(x+dx*6,y+dy*6,5,light);dot(x+dx*6,y+dy*6,3,"#dc003a")
        for y,dy in ((1,1),(h-1,-1)):
            line([(w/2-20,y),(w/2,y+dy*9),(w/2+20,y)],jewel,2)
            dot(w/2,y+dy*4,4,metal)
    else:
        rainbow=["#ff527a","#ffae51","#ffe955","#69f783","#4eeaff","#a495ff"]
        if panel:
            for j in range(48):
                x,y=rng.integers(8,w-8),rng.integers(8,h-8)
                box(x-3,y-1,x+3,y+1,mix(light,.26));box(x-1,y-3,x+1,y+3,mix(light,.26))
            for i,linebits in enumerate(("01100110","11111111","11111111","01111110","00111100","00011000")):
                for j,bit in enumerate(linebits):
                    if bit=="1":
                        box(w-58+j*5,18+i*5,w-53+j*5,23+i*5,mix(ImageColor.getrgb(rainbow[0]),.68))
        border(2,metal,4)
        for i,c in enumerate(rainbow):
            box(9+i*(w-18)/6,h-5,9+(i+1)*(w-18)/6,h-1,c)
        for x in (0,w-11):
            for y in (0,h-11):
                box(x,y,x+10,y+10,light)
                box(x+3,y+3,x+7,y+7,metal)
    if selected:
        box(3,14,7,h-14,jewel)
    return im.resize((w,h),Image.Resampling.LANCZOS)


for i in range(5):
    for role,x,y,w,h in [("panel",0,0,384,192),("control",384,0,256,64),
                        ("selected",384,64,256,64),("header",384,128,256,64),
                        ("bar",640,0,256,64),("row",640,64,256,64),
                        ("alt",640,128,256,64),("icon",896,0,128,128)]:
        atlas.paste(tile(i,role,w,h),(x,200*i+y))
atlas.save(Path(__file__).resolve().parents[1]/"EchoLedger"/"WildThemes.tga")
