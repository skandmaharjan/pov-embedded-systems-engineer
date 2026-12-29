from PIL import Image,ImageDraw,ImageFont
W,H=1600,900; im=Image.new('RGB',(W,H),(13,19,32)); d=ImageDraw.Draw(im); f=ImageFont.truetype('C:/Windows/Fonts/consolab.ttf',62); s=ImageFont.truetype('C:/Windows/Fonts/consolab.ttf',34)
d.rectangle((0,0,W,70),fill=(24,33,52)); 
K,F,N,X,O=(199,146,234),(130,170,255),(125,141,163),(225,232,245),(255,203,80)
L=[[('while',K),(' (1)',X)],[('{',X)],[('  pin_toggle',F),('(',X),('PA0',O),(');',X)],[('  delay_ms',F),('(',X),('500',O),(');',X)],[('}',X)]]
for i,l in enumerate(L):
    y=335+i*96; x=70
    for t,c in l: d.text((x,y),t,font=f,fill=c); x+=d.textlength(t,font=f)
im.save('../store-page/screen.png')
