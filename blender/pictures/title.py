# adds light glows and the title: python title.py test|final
import sys,json
from PIL import Image,ImageDraw,ImageFont,ImageFilter,ImageEnhance,ImageChops
F='final' in sys.argv; im=Image.open('render.png' if F else 'test.png').convert('RGB').resize((1920,1080),Image.LANCZOS); W,H=im.size
im=ImageEnhance.Color(im).enhance(1.22); im=ImageEnhance.Contrast(im).enhance(1.06)
P=json.load(open('points.json')); gl=Image.new('RGB',(W,H))
for k,rgb,rad,s in(("Led1",(255,40,25),120,1),("LedRgb",(30,110,255),105,.8),("LedPower",(40,255,80),95,.8),("tip",(255,130,30),110,.95)):
    x,y=P[k][0]*W,(1-P[k][1])*H; l=Image.new('RGB',(W,H)); d=ImageDraw.Draw(l)
    for i in range(40,0,-1):
        q=rad*i/40; v=(1-i/40)**2*s; d.ellipse((x-q,y-q,x+q,y+q),fill=tuple(int(c*v) for c in rgb))
    gl=ImageChops.screen(gl,l)
im=ImageChops.screen(im,gl.filter(ImageFilter.GaussianBlur(4)))
sh=Image.new('L',(W,H)); d=ImageDraw.Draw(sh)
for y in range(420): d.line((0,y,W,y),fill=int(215*(1-y/420)**1.1))
im=Image.composite(Image.new('RGB',(W,H),(4,8,18)),im,sh).convert('RGBA')
def fit(t,w):
    s=300
    while True:
        f=ImageFont.truetype('C:/Windows/Fonts/seguibl.ttf',s); b=f.getbbox(t)
        if b[2]-b[0]<=w: return f,b
        s-=2
def put(t,x,y,w,col):
    f,b=fit(t,w); l=Image.new('L',(W,H)); ImageDraw.Draw(l).text((x-b[0],y-b[1]),t,font=f,fill=255); s=l.filter(ImageFilter.MaxFilter(9)).filter(ImageFilter.GaussianBlur(9))
    im.paste((0,0,0),(0,8),s); im.paste(col,(0,0),l); return b[3]-b[1]
h=put('POV:',70,56,250,(62,226,196)); put('EMBEDDED SYSTEMS ENGINEER',70,56+h+26,1780,(255,255,255))
o='thumbnail.png' if F else 't.png'; im.convert('RGB').save(o,optimize=True)
if not F: im.convert('RGB').resize((480,270),Image.LANCZOS).save('t_small.png')
