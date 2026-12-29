# finishes the square icon (glows and colour): python icon.py test|final
import sys,json
from PIL import Image,ImageDraw,ImageFilter,ImageEnhance,ImageChops
F='final' in sys.argv; W=H=1024; im=Image.open('icon_render.png' if F else 'icon_test.png').convert('RGB').resize((W,H),Image.LANCZOS)
im=ImageEnhance.Color(im).enhance(1.28); im=ImageEnhance.Contrast(im).enhance(1.08); im=ImageEnhance.Brightness(im).enhance(1.1)
P=json.load(open('icon_points.json')); gl=Image.new('RGB',(W,H))
for k,rgb,rad,s in(("Led1",(255,40,25),190,1),("LedRgb",(30,110,255),165,.85),("LedPower",(40,255,80),150,.9),("tip",(255,130,30),170,1)):
    x,y=P[k][0]*W,(1-P[k][1])*H; l=Image.new('RGB',(W,H)); d=ImageDraw.Draw(l)
    for i in range(50,0,-1):
        q=rad*i/50; v=(1-i/50)**2*s; d.ellipse((x-q,y-q,x+q,y+q),fill=tuple(int(c*v) for c in rgb))
    gl=ImageChops.screen(gl,l)
im=ImageChops.screen(im,gl.filter(ImageFilter.GaussianBlur(4)))
im.save('icon.png' if F else 'icon_t.png',optimize=True)
s=Image.new('RGB',(W+170,H),(35,37,40)); s.paste(im,(0,0)); s.paste(im.resize((150,150),Image.LANCZOS),(W+10,10)); s.paste(im.resize((64,64),Image.LANCZOS),(W+10,180)); s.save('icon_check.png')
