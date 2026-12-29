import sys,os; sys.path.insert(0,os.getcwd())
from lib import *; import bake; from layout import *; import random
reset(); random.seed(5)
wood=mat("Wood",(122,82,52),0,.5); woodd=mat("WoodDark",(84,56,38),0,.55); rub=mat("MatRubber",(38,92,94),0,.8); line=mat("MatLine",(120,176,176),0,.8)
blk=mat("BlackPlastic",(28,29,33),0,.5); gry=mat("GreyPlastic",(74,78,86),0,.5); wht=mat("WhitePlastic",(222,224,226),0,.4); steel=mat("Steel",(190,194,200),1,.3); alu=mat("Aluminium",(150,154,162),1,.4)
scr=mat("Screen",(14,20,30),0,.2,.0); yel=mat("MeterYellow",(238,176,36),0,.5); red=mat("ProbeRed",(200,44,40),0,.4); lcd=mat("MeterLcd",(168,184,160),0,.25); bulb=mat("LampGlow",(255,224,176),0,.4,6)
cable=mat("Cable",(30,31,35),0,.6); wall=mat("Wall",(52,60,74),0,.9); peg=mat("PegHole",(30,35,44),0,.9); org=mat("IronOrange",(226,104,36),0,.5); brass=mat("Brass",(206,164,84),1,.3); spg=mat("Sponge",(214,190,84),0,1)
Z=3
# desk from planks
for i in range(6): box("Desk",wood if i%2 else woodd if i==0 else wood,(0,-230+i*110,-16),(1300,108.5,32),2.5)
box("Desk",woodd,(0,45,-50),(1240,600,36),3)
box("Mat",rub,(0,-20,1.5),(520,330,3),1.2)
for i in range(-9,10): box("Mat",line,(i*25,-20,3.02),(.6,290,.06))
for i in range(-5,6): box("Mat",line,(0,-20+i*25,3.02),(470,.6,.06))
# wall + pegboard with hanging tools
box("Wall",wall,(0,352,330),(1900,16,900),0)
box("Wall",mat("Pegboard",(74,84,100),0,.8),(0,341,420),(1200,8,330),3)
for i in range(-19,20):
    for j in range(-4,5): cyl("Wall",peg,(i*30,336.8,420+j*32),4,.6,8,axis='Y')
def screwdriver(x,c):
    cyl("Tools",c,(x,326,470),9,72,12,bev=3); cyl("Tools",steel,(x,326,392),2.6,90,12)
screwdriver(-470,red); screwdriver(-435,yel); screwdriver(-400,org)
for s in(-1,1):
    tube("Tools",red if s<0 else red,[(400+s*4,326,470),(400+s*17,326,425),(400+s*13,326,375)],5.5); poly("Tools",steel,[(s*1,0),(s*9,0),(s*2,44)],-3,3,.5,Matrix.Translation((400,326,468))@Matrix.Rotation(math.pi/2,4,'X'))
# monitor
box("Monitor",blk,(0,262,268),(520,18,306),6,3); box("Monitor",blk,(0,276,268),(300,24,180),10); box("MonitorScreen",scr,(0,252.6,272),(500,.8,281))
box("Monitor",alu,(0,284,130),(56,14,190),4); box("Monitor",alu,(0,262,5),(210,150,8),3); cyl("MonitorLed",mat("MonLed",(90,220,140),0,.4,3),(236,252.6,122),2,1,12,axis='Y')
# keyboard
box("Keyboard",gry,(-20,-285+0,9),(330,112,12),4)
for r in range(5):
    n=[14,14,13,12,8][r]; x=-20-155
    wd=[310/n]*n if r<4 else [26,26,26,140,26,22,22,22]
    keys=[list('`1234567890-=')+['Del'],['Tab']+list('QWERTYUIOP[]')+['Enter'],['Caps']+list("ASDFGHJKL;'")+['Ret'],['Shift']+list('ZXCVBNM,./')+['Shift'],['Ctrl','Win','Alt','','Alt','Fn','<','>']][r]
    for ki,w in enumerate(wd): text('Keyboard',blk if not(r==1 and ki==0) else wht,keys[ki],(x+(w/2),-285+42-r*20,21.03),7 if len(keys[ki])==1 else 4.4,ext=.05) if ki<len(keys) and keys[ki] else None; box("Keyboard",wht if not(r==1 and w==wd[0]) else org,(x+w/2,-285+40-r*20,17),(w-2.6,17.2,8),2.2,1); x+=w
# desk lamp
cyl("Lamp",blk,(330,190,8),70,16,48,bev=4); cyl("Lamp",steel,(330,190,24),12,18,24)
tube("Lamp",alu,[(330,190,28),(345,195,200),(352,196,300)],6,res=6); cyl("Lamp",blk,(352,196,302),13,24,24,axis='Y'); tube("Lamp",alu,[(352,196,302),(290,150,400),(214,96,455)],6,res=6)
cx,cy,cz=200,84,436; R=Matrix.Translation((cx,cy,cz))@Matrix.Rotation(math.radians(-24),4,'Y')@Matrix.Rotation(math.radians(18),4,'X')
def cone(m,r1,r2,h,z,inner=False):
    bm=bmesh.new(); bmesh.ops.create_cone(bm,cap_ends=inner,segments=48,radius1=r1,radius2=r2,depth=h); bmesh.ops.translate(bm,vec=(0,0,z),verts=bm.verts); return add("LampBulb" if m is bulb else "Lamp",m,bm,R)
cone(blk,74,24,90,0); 
bm=bmesh.new(); bmesh.ops.create_cone(bm,cap_ends=False,segments=48,radius1=72,radius2=22,depth=90); bmesh.ops.reverse_faces(bm,faces=bm.faces); add("Lamp",wht,bm,R)
cone(blk,25,16,34,60,True); bm=bmesh.new(); bmesh.ops.create_uvsphere(bm,u_segments=24,v_segments=12,radius=27); bmesh.ops.translate(bm,vec=(0,0,4),verts=bm.verts); add("LampBulb",bulb,bm,R)
# multimeter
M=(-335,-60); box("Meter",yel,(*M,Z+13),(92,176,32),11,3); box("Meter",blk,(*M,Z+21),(80,160,20),6); box("MeterScreen",lcd,(M[0],M[1]+51,Z+31.3),(64,40,.8),.3)
cyl("Meter",gry,(M[0],M[1]-16,Z+34),21,8,40,bev=2); box("Meter",wht,(M[0],M[1]-4,Z+38.3),(3.4,20,.8),.3)
for i in range(11): a=math.radians(-20+i*22); box("Meter",[wht,red,wht,yel][i%4],(M[0]+27.5*math.cos(a),M[1]-16+31*math.sin(a),Z+31.2),(4,4,.6),.2)
for i,c in enumerate((red,blk,yel)): cyl("Meter",c,(M[0]-24+i*24,M[1]-64,Z+32),7,4,24,bev=1); cyl("Meter",blk,(M[0]-24+i*24,M[1]-64,Z+34.1),3.4,.3,16)
for i,(c,x) in enumerate(((red,M[0]-24),(blk,M[0]))):
    X=-250+i*22; tube("Meter",c,[(x,M[1]-64,Z+36),(x-4,M[1]-92,Z+36),(x-10+i*30,M[1]-140,Z+3),(X-10,-190-i*14,Z+3),(X,-120,Z+6)],2.4,res=8)
    cyl("Meter",c,(X,-84,Z+7),5.4,74,20,axis='Y',r2=3.6); cyl("Meter",steel,(X,-34,Z+7),1.1,30,10,axis='Y')
# soldering station
S=(430,40); box("Solder",blk,(*S,46),(120,130,90),9,3); box("Solder",org,(S[0],S[1]-64.6,74),(104,2,6),.8); box("SolderScreen",lcd,(S[0]-18,S[1]-65.4,56),(56,1,24),.3); cyl("Solder",gry,(S[0]+34,S[1]-69,34),13,10,32,axis='Y',bev=1.5)
box("Solder",gry,(300,-60,Z+5),(64,120,10),4); box("Solder",spg,(300,-92,Z+12),(46,38,8),3)
n=9
for i in range(n*3): pass
pts=[(300+15*math.cos(t*.9),-30+t*2.6*.85+0,48+15*math.sin(t*.9)) for t in range(0,40)]
tube("Solder",steel,pts,1.4,8,2)
box("Solder",steel,(300,-28,27),(5,5,40),1); box("Solder",steel,(300,68,27),(5,5,40),1)
cyl("Solder",org,(300,-62,48),9.5,72,24,axis='Y'); cyl("Solder",blk,(300,-24,48),7,14,24,axis='Y'); cyl("Solder",steel,(300,20,48),3.4,80,16,axis='Y')
tube("Solder",cable,[(300,-98,48),(302,-140,30),(360,-150,5),(420,-90,6),(430,-24,22)],3.4)
# solder spool, mug, component drawers
cyl("Extras",blk,(212,-120,Z+3),26,3,40); cyl("Extras",alu,(212,-120,Z+15),20,22,40); cyl("Extras",blk,(212,-120,Z+27),26,3,40)
bm=bmesh.new(); bmesh.ops.create_cone(bm,cap_ends=False,segments=48,radius1=36,radius2=38,depth=88); r=bmesh.ops.solidify(bm,geom=bm.faces[:],thickness=3.2); bmesh.ops.recalc_face_normals(bm,faces=bm.faces); add("Extras",wht,bm,Matrix.Translation((-440,-110,46))); cyl("Extras",wht,(-440,-110,4),35,5,48); cyl("Extras",mat("Coffee",(48,28,18),0,.15),(-440,-110,74),34.6,1,48)
tube("Extras",wht,[(-476,-110,70),(-502,-110,66),(-504,-110,38),(-474,-110,24)],5)
D=(-430,215); box("Drawers",gry,(*D,90),(230,120,180),5)
cols=[red,yel,wht,org]
for i in range(4):
    for j in range(5): x=D[0]-84+i*56; zz=20+j*35; box("Drawers",mat("DrawerFront",(150,170,190),0,.25),(x,D[1]-61,zz),(51,8,30),2,2); box("Drawers",blk,(x,D[1]-67,zz-5),(16,6,4),1,1); box("Drawers",wht,(x,D[1]-65.2,zz+7),(34,.6,7),.2)
# USB cable from board to the computer
bz=3+5.8+T/2+1.75
box("UsbCable",blk,(0,H/2+14,bz),(12,25,7),2.4); box("UsbCable",steel,(0,H/2+.5,bz),(8.1,6,2.4),1)
tube("UsbCable",cable,[(0,H/2+24,bz),(0,H/2+60,bz-3),(60,150,6),(130,200,5),(110,300,8)],2.6,res=14)

# printed labels and readings
text("MeterScreen",blk,"3.30",(M[0]-4,M[1]+51,Z+31.75),26,ext=.05); text("MeterScreen",blk,"V",(M[0]+26,M[1]+43,Z+31.75),12,ext=.05)
for i,t in enumerate(["200","20","2","OFF","2k","20k","mA","10A","V~","600","V"]): a=math.radians(-20+i*22); text("Meter",wht,t,(M[0]+35.5*math.cos(a),M[1]-16+41*math.sin(a),Z+31.6),4.4,ext=.05)
for i,t in enumerate(["V","COM","10A"]): text("Meter",wht,t,(M[0]-24+i*24,M[1]-51,Z+31.05),5.5,ext=.05)
FR=Matrix.Rotation(math.pi/2,4,'X')
text("SolderScreen",blk,"350",(S[0]-18,S[1]-66,56),17,ext=.05,R=FR); text("Solder",blk,"HOT TIP",(S[0],S[1]-65.7,74),4.6,ext=.05,R=FR)
for i in range(4):
    for j in range(5): text("Drawers",blk,["10k","1k","330","220","LED R","LED G","LED B","RGB","100nF","10uF","BTN","POT","NPN","MOS","DIODE","XTAL","M3","WIRE","HDR","FUSE"][j*4+i],(D[0]-84+i*56,D[1]-65.6,20+j*35+7),5.4,ext=.05,R=FR)
obs=bake.join(.01); bake.bake_all(obs,os.path.abspath("baked")); bake.export(os.path.abspath("Bench.glb"),obs)
