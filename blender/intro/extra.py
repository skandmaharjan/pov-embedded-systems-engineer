# Truck, crow, space station and Earth. Runs inside models.py. front = +x, left = +y, up = +z, metres
def loft(g,m,rows,cap=True):
    bm=bmesh.new(); R_=[[bm.verts.new(p) for p in r] for r in rows]; n=len(R_[0])
    for a,b in zip(R_,R_[1:]):
        for i in range(n): bm.faces.new((a[i],a[(i+1)%n],b[(i+1)%n],b[i]))
    if cap: bm.faces.new(R_[0]); bm.faces.new(R_[-1])
    bmesh.ops.recalc_face_normals(bm,faces=bm.faces); return add(g,m,bm)
def interp(tab,x):
    for a,b in zip(tab,tab[1:]):
        if a[0]<=x<=b[0]:
            t=(x-a[0])/(b[0]-a[0]) if b[0]>a[0] else 0; t=t*t*(3-2*t) if a[-1]=='s' else t
            return [a[i]+(b[i]-a[i])*t for i in range(1,5)]
    return list((tab[0] if x<tab[0][0] else tab[-1])[1:5])
if WHAT=="truck":
    pt=mat("CarPaint",(20,74,178),.25,.2); wt=mat("TrailerWhite",(222,226,232),0,.35); cr=mat("Chrome",(200,203,208),1,.15); gl=mat("CarGlass",(12,16,22),0,.05); tr=mat("CarTrim",(17,18,20),0,.4); al=mat("Alloy",(168,172,178),1,.3); cy=mat("StripeCyan",(40,190,235),0,.35); nv=mat("StripeNavy",(18,40,96),0,.35); amb=mat("Amber",(240,150,40),0,.3); rd=mat("RedLens",(170,16,14),0,.25)
    # cab: x, half width, bottom, top, corner radius
    tab=[(1.75,1.10,.62,3.60,.16,'s'),(1.85,1.17,.55,3.70,.20,'s'),(2.5,1.18,.55,3.66,.22,'s'),(3.42,1.12,.55,3.04,.20,''),(4.16,1.02,.60,2.10,.16,''),(4.9,.92,.72,1.96,.20,'s'),(5.85,.80,.78,1.72,.22,'s'),(6.05,.72,.82,1.56,.24,'s'),(6.12,.62,.90,1.40,.22,'s')]
    def sec(x,o=0):
        w,b,t,r=interp(tab,x); w+=o; t+=o; pts=[(0,b),(w*.8,b),(w,b+.08)]+[(w,b+.08+(t-r-b-.08)*i/6) for i in range(1,7)]
        pts+=[(w-r+r*math.cos(math.radians(a)),t-r+r*math.sin(math.radians(a))) for a in(15,30,45,60,75,90)]+[((w-r)*k,t+.03*(1-k*k)) for k in(.75,.5,.25,0)]
        return [(x,y,z) for y,z in pts]+[(x,-y,z) for y,z in pts[-2:0:-1]]
    XS=[1.75,1.79,1.85]+[1.95+i*.12 for i in range(12)]+[3.42+i*.0925 for i in range(9)]+[4.25+i*.1 for i in range(16)]+[5.80,5.88,5.95,6.0,6.05,6.09,6.12]
    loft("TruckCab",pt,[sec(x) for x in XS])
    n0=len(sec(2)); H=n0//2
    for a,b in((3.50,4.10),):   # windscreen, two halves with a thin post
        q=[a+(b-a)*i/8 for i in range(9)]
        for s in(0,1):
            bm=bmesh.new(); V_=[[bm.verts.new((x,(-1 if s else 1)*y,z)) for x_,y,z in sec(x,.012)[11:H] for x in [x_]]+[bm.verts.new((x,(-1 if s else 1)*.015,sec(x,.012)[H][2]))] for x in q]
            for u,v in zip(V_,V_[1:]):
                for i in range(len(u)-1): bm.faces.new((u[i],u[i+1],v[i+1],v[i]))
            bmesh.ops.recalc_face_normals(bm,faces=bm.faces)
            if sum(f.normal.z for f in bm.faces)<0: [f.normal_flip() for f in bm.faces]
            add("TruckCab",gl,bm)
    for s in(-1,1):
        fl=Matrix.Rotation(math.radians(90),4,'X')
        def side(m,p,y,d=.012,bev=.0): poly("TruckCab",m,p,-d,d,bev,T((0,s*y,0))@fl)
        side(tr,[(2.62,2.02),(4.02,2.02),(3.52,2.72),(2.62,2.72)],1.105,.035); side(gl,[(2.68,2.08),(3.90,2.08),(3.48,2.66),(2.68,2.66)],1.112,.042)
        side(tr,[(2.02,2.50),(2.40,2.50),(2.40,2.92),(2.02,2.92)],1.178,.012); side(gl,[(2.06,2.54),(2.36,2.54),(2.36,2.88),(2.06,2.88)],1.184,.012)
        for x,z0,z1 in((2.55,.72,2.80),(3.98,.98,2.02)): boxm("TruckCab",tr,(.012,.012,z1-z0),T((x,s*(interp(tab,x)[0]+.001),(z0+z1)/2)))
        boxm("TruckCab",cr,(.20,.03,.04),T((2.72,s*1.165,1.78)),.01); bar("TruckCab",cr,(2.50,s*1.215,1.0),(2.50,s*1.215,2.5),.018)
        boxm("TruckCab",cy,(1.55,.012,.07),T((2.75,s*1.165,1.52))); boxm("TruckCab",wt,(1.55,.012,.03),T((2.75,s*1.165,1.43)))
        text("TruckCab",wt,"VOLT",(2.95,s*1.172,1.26),.26,0,.006,R=Rm(180 if s>0 else 0,'Z')@fl)
        # mirrors on arms
        bar("TruckCab",tr,(3.95,s*1.04,2.20),(4.12,s*1.36,2.30),.018); bar("TruckCab",tr,(3.88,s*1.05,2.60),(4.12,s*1.36,2.62),.018); boxm("TruckCab",pt,(.11,.24,.52),T((4.13,s*1.42,2.44)),.045,3); boxm("TruckCab",gl,(.01,.19,.44),T((4.072,s*1.42,2.44)),.004)
        # wheel arch, lamp pod, steps, tank
        rows=[]
        for i in range(17):
            a=math.radians(-14+i*202/16); u=lambda r,y:(5.0+r*math.cos(a),s*y,.52+r*math.sin(a)); rows.append([u(.60,.74),u(.60,1.20),u(.635,1.225),u(.675,1.20),u(.72,1.02),u(.74,.74)])
        loft("TruckCab",pt,rows)
        boxm("TruckCab",tr,(.10,.34,.24),T((5.83,s*.90,1.18))@Rm(s*18,'Z'),.05,3); boxm("TruckCab",cr,(.08,.28,.18),T((5.86,s*.90,1.18))@Rm(s*18,'Z'),.03,3)
        for i in range(3): boxm("TruckCab",tr,(.62,.18,.035),T((3.72,s*1.12,.46+i*.27)),.01)
        boxm("TruckCab",pt,(.70,.05,.62),T((3.72,s*1.03,.78)),.02)
        lathe("TruckCab",al,[(0,-.62),(.25,-.62),(.29,-.58),(.29,.58),(.25,.62),(0,.62)],36,T((2.62,s*.86,.60))@Rm(90,'Y')); [lathe("TruckCab",cr,[(.292,-.03),(.302,-.03),(.302,.03),(.292,.03)],36,T((2.62+d,s*.86,.60))@Rm(90,'Y')) for d in(-.38,.38)]
        bar("TruckCab",cr,(1.62,s*.93,.8),(1.62,s*.93,3.72),.075,20); lathe("TruckCab",tr,[(.09,1.3),(.105,1.32),(.105,2.5),(.09,2.52)],20,T((1.62,s*.93,0))); bar("TruckCab",cr,(1.62,s*.93,3.70),(1.52,s*.93,3.84),.07,20)
        boxm("TruckCab",pt,(.42,.05,2.5),T((1.60,s*1.12,2.15)),.02)   # side wind panel
        for x in(.95,-.38): # mud guards over the drive wheels
            rows=[[(x+r*math.cos(a),s*y,.52+r*math.sin(a)) for r,y in((.60,.56),(.60,1.22),(.63,1.22),(.63,.56))] for a in [math.radians(20+i*14) for i in range(11)]]; loft("TruckCab",tr,rows)
        boxm("TruckCab",tr,(.02,.6,.62),T((-1.08,s*.90,.55)))
        for x in(-.38,.95,): bar("TruckCab",dark,(x,0,.52),(x,s*.6,.52),.10,16)
        boxm("TruckCab",blk,(7.4,.09,.24),T((2.1,s*.42,.80)),.01)
    # nose
    GQ=T((6.12,0,1.16))@Rm(-9,'Y'); boxm("TruckCab",cr,(.10,1.14,.86),GQ,.04,3); boxm("TruckCab",tr,(.06,1.00,.72),GQ@T((.035,0,0)),.02,2)
    for i in range(8): boxm("TruckCab",cr,(.05,.98,.030),GQ@T((.070,0,-.30+i*.086)),.008,1)
    for y in(-.25,0,.25): boxm("TruckCab",cr,(.03,.02,.70),GQ@T((.072,y,0)))
    boxm("TruckCab",cy,(.03,.22,.09),GQ@T((.10,0,.36)),.012)
    rows=[[(5.98+dx-.42*(abs(y)/1.16)**3,y,z) for dx,z in((-.12,.36),(.12,.36),(.19,.42),(.21,.60),(.16,.70),(-.12,.72))] for y in [-1.16+i*2.32/20 for i in range(21)]]; loft("TruckCab",pt,rows)
    boxm("TruckCab",tr,(.06,1.0,.14),T((6.17,0,.53)),.03); 
    for s in(-1,1): boxm("TruckCab",tr,(.08,.26,.13),T((6.10,s*.68,.53)),.03)
    boxm("TruckCab",tr,(.26,1.9,.04),T((3.46,0,3.09))@Rm(12,'Y'),.015)   # sun visor
    tube("TruckCab",tr,[(4.08,.1,2.19),(3.88,.45,2.44)],.010,6,2); tube("TruckCab",tr,[(4.08,-.75,2.17),(3.88,-.35,2.45)],.010,6,2)
    for s in(-.35,.35): lathe("TruckCab",cr,[(0,-.3),(.035,-.3),(.05,.1),(.09,.24),(.08,.24),(0,.1)],20,T((2.75,s,3.76))@Rm(90,'Y'))
    lathe("TruckCab",dark,[(0,0),(.46,0),(.46,.07),(0,.07)],32,T((.3,0,1.02))); tube("TruckCab",rd,[(1.75,.2,1.5),(1.55,.24,1.15),(1.25,.2,1.45)],.018,8,8); tube("TruckCab",cy,[(1.75,-.2,1.5),(1.55,-.24,1.1),(1.25,-.2,1.45)],.018,8,8)
    # trailer
    X0,X1,Z0,Z1,Wt=-6.55,1.28,1.18,3.86,1.25
    def rr(x,w,z0,z1,r): return [(x,sy*(w-r)+r*math.cos(a),sz+r*math.sin(a)) for sy,sz,a0 in((1,z1-r,0),(-1,z1-r,90),(-1,z0+r,180),(1,z0+r,270)) for a in [math.radians(a0+k*22.5) for k in range(5)]]
    loft("TruckTrailer",wt,[rr(X0,Wt,Z0,Z1,.05),rr(X1-.22,Wt,Z0,Z1,.05),rr(X1-.10,Wt-.03,Z0,Z1-.02,.07),rr(X1-.02,Wt-.12,Z0,Z1-.08,.10),rr(X1,Wt-.2,Z0+.04,Z1-.16,.12)])
    for s in(-1,1):
        fl=Matrix.Rotation(math.radians(90),4,'X'); y=s*(Wt+.004)
        for i in range(32): boxm("TruckTrailer",wt,(.022,.014,2.44),T((X0+.22+i*.235,s*(Wt+.004),2.53)),.003,1)
        def tp(m,p,e): poly("TruckTrailer",m,p,-.010,.010,0,T((0,s*(Wt+e),0))@fl)
        tp(nv,[(-6.4,1.32),(-3.2,1.32),(-1.5,3.74),(-6.4,3.74)],.010); tp(cy,[(-3.05,1.32),(-2.55,1.32),(-.85,3.74),(-1.35,3.74)],.010); tp(pt,[(-2.40,1.32),(-2.15,1.32),(-.45,3.74),(-.70,3.74)],.010)
        text("TruckTrailer",wt,"VOLT",(-4.35,s*(Wt+.022),2.72),1.02,0,.006,R=Rm(180 if s>0 else 0,'Z')@fl); text("TruckTrailer",cy,"SPACE & ROBOT PARTS",(-4.35,s*(Wt+.022),1.98),.27,0,.006,R=Rm(180 if s>0 else 0,'Z')@fl)
        for z,h in((Z0+.05,.14),(Z1-.05,.10)): boxm("TruckTrailer",al,(X1-X0-.24,.05,h),T(((X0+X1)/2-.10,s*(Wt+.004),z)),.012)
        for i in range(14): boxm("TruckTrailer",rd if i%2 else wt,(.26,.012,.05),T((X0+.4+i*.5,s*(Wt+.034),Z0+.05)))
        # wind skirt, landing legs, rails, flaps
        poly("TruckTrailer",wt,[(-3.85,1.12),(.05,1.12),(-.35,.46),(-3.65,.46)],-.02,.02,.01,T((0,s*1.17,0))@fl); boxm("TruckTrailer",cy,(3.3,.012,.05),T((-1.95,s*1.196,.56)))
        for i in range(5): boxm("TruckTrailer",tr,(.014,.012,.6),T((-3.3+i*.75,s*1.194,.80)))
        bar("TruckTrailer",al,(-.55,s*.7,1.12),(-.55,s*.7,.42),.06,12); boxm("TruckTrailer",dark,(.26,.26,.03),T((-.55,s*.7,.40)),.01); boxm("TruckTrailer",blk,(7.4,.10,.20),T((-2.7,s*.45,1.06)),.01)
        boxm("TruckTrailer",blk,(2.6,.12,.18),T((-5.2,s*.5,.88)),.02); boxm("TruckTrailer",tr,(.02,.62,.60),T((-6.46,s*.92,.62)))
        for x in(-4.55,-5.85): bar("TruckTrailer",dark,(x,0,.52),(x,s*.6,.52),.09,16)
    # back doors
    boxm("TruckTrailer",al,(.05,2.52,.12),T((X0-.01,0,Z1-.05)),.012); boxm("TruckTrailer",al,(.07,2.52,.16),T((X0-.01,0,Z0+.06)),.012)
    for s in(-1,1):
        boxm("TruckTrailer",al,(.05,.09,2.6),T((X0-.01,s*1.21,2.52)),.012); boxm("TruckTrailer",wt,(.04,1.13,2.38),T((X0-.015,s*.585,2.52)),.015)
        for y in(.22,.80): bar("TruckTrailer",cr,(X0-.07,s*y,1.30),(X0-.07,s*y,3.74),.018,10); [boxm("TruckTrailer",al,(.05,.09,.06),T((X0-.055,s*y,z)),.01) for z in(1.4,2.0,2.9,3.6)]; boxm("TruckTrailer",cr,(.03,.30,.035),T((X0-.09,s*(y+.12),2.05)),.008)
        for z in(1.45,2.1,2.8,3.5): boxm("TruckTrailer",al,(.05,.22,.07),T((X0-.04,s*1.10,z)),.01)
        for i in range(5): boxm("TruckTrailer",rd if i%2 else wt,(.01,.20,.05),T((X0-.052,s*(.16+i*.21),1.24)))
        boxm("TruckTrailer",blk,(.08,.10,.62),T((X0+.05,s*.5,.86)),.01); boxm("TruckTrailer",tr,(.08,.50,.16),T((X0-.02,s*.95,1.02)),.02)
    boxm("TruckTrailer",al,(.10,2.4,.12),T((X0,0,.55)),.02); boxm("TruckTrailer",wt,(.01,.36,.18),T((X0-.03,0,1.02)),.004)
    # cooling unit on the front
    boxm("TruckTrailer",wt,(.30,1.7,1.25),T((X1+.10,0,3.05)),.10,3); boxm("TruckTrailer",tr,(.02,1.3,.6),T((X1+.255,0,3.12)),.02)
    for i in range(7): boxm("TruckTrailer",al,(.02,1.24,.02),T((X1+.268,0,2.88+i*.08)),.004,1)
    # lamps that glow
    hl=glow("TruckHead",(240,246,255),12); tl=glow("TruckTail",(255,30,20),10); al_=glow("TruckAmber",(255,160,50),10)
    for s in(-1,1):
        boxm("TruckHead",hl,(.03,.11,.12),T((5.915,s*.835,1.18))@Rm(s*18,'Z'),.02,2); boxm("TruckHead",hl,(.03,.10,.12),T((5.875,s*.965,1.18))@Rm(s*18,'Z'),.02,2); boxm("TruckHead",hl,(.02,.16,.05),T((6.145,s*.68,.53)),.01)
        for y in(.80,.95,1.10): cyl("TruckTail",tl,(X0-.065,s*y,1.02),.052,.02,20,axis='X')
        boxm("TruckTail",tl,(.03,.16,.05),T((X0-.04,s*1.02,Z1-.05)),.01); boxm("TruckAmber",al_,(.12,.02,.05),T((5.35,s*1.215,1.16)),.008)
        for i in range(7): boxm("TruckAmber",al_,(.12,.02,.045),T((-5.9+i*1.12,s*(Wt+.036),Z0+.05)),.008)
    for y in(-.12,0,.12): boxm("TruckTail",tl,(.03,.08,.045),T((X0-.04,y,Z1-.05)),.01)
    for y in(-.7,-.35,0,.35,.7): boxm("TruckAmber",al_,(.12,.10,.05),T((3.22,y,3.29-.02*abs(y))),.015)
    # wheels, axis = y
    def tyre(g,y0,w,out):
        pr=[(.30,-w/2+.01),(.32,-w/2),(.47,-w/2),(.505,-w/2+.025)]
        for k in(-.6,-.2,.2,.6): gy=k*w/2; pr+=[(.52,gy-.012),(.505,gy-.008),(.505,gy+.008),(.52,gy+.012)]
        pr+=[(.505,w/2-.025),(.47,w/2),(.32,w/2),(.30,w/2-.01)]; lathe(g,rubber,pr,48,T((0,y0,0))@Rm(-90,'X'))
        for i in range(48): boxm(g,rubber,(.03,w*.24,.02),T((0,y0,0))@Rm(i*7.5,'Y')@T((0,(1 if i%2 else -1)*w*.36,.512)))
        for s in out:
            f=(1 if s>0 else -1); q=T((0,y0,0))@Rm(-90*f,'X')
            lathe(g,al,[(.305,w/2-.01),(.312,w/2+.004),(.30,w/2+.004),(.285,w/2-.03),(.27,w/2-.075),(.17,w/2-.05),(.16,w/2-.02),(.10,w/2-.015),(.095,w/2+.03),(.05,w/2+.045),(0,w/2+.045)],48,q)
            for i in range(10): a=2*pi*i/10; cyl(g,cr,(.135*math.cos(a),y0+f*(w/2-.008),.135*math.sin(a)),.013,.035,6,axis='Y'); cyl(g,blk,(.222*math.cos(a+.3),y0+f*(w/2-.0605),.222*math.sin(a+.3)),.026,.012,14,axis='Y')
    tyre("TruckWheel",0,.30,(1,-1)); tyre("TruckDual",.17,.29,(1,)); tyre("TruckDual",-.17,.29,(-1,)); cyl("TruckDual",blk,(0,0,0),.29,.08,32,axis='Y')
    WHEELS=[("TruckWheel",5.0,1.03)]+[("TruckDual",x,.92) for x in(.95,-.38,-4.55,-5.85)]
    cam=[((13,-8.5,2.3),(1.2,0,1.75),38,(1400,760)),((-12.5,-7.5,3.0),(-1.5,0,1.85),38,(1400,760)),((8.8,-3.6,1.5),(4.2,0,1.75),34,(1200,900))]; L=[((2,-9,7),(0,0,1.5),6,1900,(255,244,230)),((10,3,5),(3,0,1.5),4,900,(180,205,255)),((-11,2,5),(-4,0,2),4,900,(255,214,180))]; W0=.5; GR=1.6
elif WHAT=="bird":
    ft=mat("Feather",(24,25,34),.15,.38); f2=mat("Feather2",(40,42,58),.2,.34); bk=mat("Beak",(38,36,36),0,.35); ey=mat("Eye",(8,6,5),0,.05); lg=mat("Leg",(34,32,32),0,.6)
    def feather(g,m,base,ang,ln,w,mx=Matrix(),droop=0,tilt=0,sw=0):   # lies in xy, points along ang; a leaf shape with a raised quill
        bm=bmesh.new(); rows=[]
        for i in range(9):
            t=i/8; k=w*(.45+.55*min(t*3,1))*(1-max(0,(t-.72)/.28)**2.2)**.5 if t<1 else w*.06; x=t*ln; y=sw*t*t*ln; z=-droop*t*t*ln
            rows.append([bm.verts.new((x,y+c*k,z+(0 if j!=1 else .0035)-abs(c)*tilt*k)) for j,c in enumerate((-.38,0,.62))])
        for a,b in zip(rows,rows[1:]):
            for j in(0,1): bm.faces.new((a[j],b[j],b[j+1],a[j+1]))
        bmesh.ops.recalc_face_normals(bm,faces=bm.faces); bmesh.ops.solidify(bm,geom=bm.faces[:],thickness=.0028); add(g,m,bm,mx@T(base)@Rm(ang,'Z'))
    pr=[(.262,.0,.004,.004),(.255,.001,.007,.008),(.225,.006,.009,.013),(.205,.010,.014,.019),(.200,.013,.024,.028),(.180,.019,.034,.038),(.155,.020,.039,.042),(.125,.014,.041,.044),(.09,.005,.050,.053),(.04,-.004,.062,.064),(-.02,-.008,.066,.066),(-.08,-.006,.058,.054),(-.14,.0,.040,.034),(-.19,.004,.024,.018),(-.215,.005,.012,.009)]
    def ringb(x,z,w,h): return [(x,w*math.cos(a),z+h*math.sin(a)) for a in [2*pi*i/20 for i in range(20)]]
    loft("BirdBody",bk,[ringb(*p) for p in pr[:5]]); loft("BirdBody",ft,[ringb(*p) for p in pr[4:]])
    for s in(-1,1): 
        bm=bmesh.new(); bmesh.ops.create_uvsphere(bm,u_segments=12,v_segments=8,radius=.0075); add("BirdBody",ey,bm,T((.182,s*.030,.030)))
        tube("BirdBody",lg,[(-.05,s*.022,-.065),(-.11,s*.022,-.066),(-.16,s*.020,-.05)],.005,6,3)
        for k in(-14,0,14): bar("BirdBody",lg,(-.16,s*.020,-.05),(-.20,s*.020+.0007*k,-.047),.003,5)
    for i in range(9): k=i-4; feather("BirdBody",f2 if i%2 else ft,(-.15,k*.004,.004+.0015*abs(k)),180-k*5,.20-.006*abs(k),.036)
    PT=[(q[0],q[2],q[3],q[1],0) for q in pr[::-1]]
    for r in range(7):    # small overlapping feathers on back and breast
        for i in range(14):
            a=2*pi*(i+.5*(r%2))/14; x=.085-r*.036; w=interp([(q[0],q[2],q[3],q[1],0) for q in pr[::-1]],x); sl=-math.degrees(math.atan2(interp(PT,x+.02)[1]-interp(PT,x-.02)[1],.04)); feather("BirdBody",f2 if (i+r)%2 else ft,(0,0,0),180,.060,.030,T((x,w[0]*math.cos(a),w[2]+w[1]*math.sin(a)))@Rm(math.degrees(a)-90,'X')@Rm(sl-3,'Y'))
    for s,n in((1,"L"),(-1,"R")):
        m_=Matrix.Diagonal((1,s,1,1)); A="WingIn"+n; B_="WingOut"+n
        def arm(g,p0,p1,c0,c1,h0,h1): # rounded front edge
            rows=[]
            for i in range(7):
                t=i/6; x=p0[0]+(p1[0]-p0[0])*t; y=p0[1]+(p1[1]-p0[1])*t; c=c0+(c1-c0)*t; h=h0+(h1-h0)*t
                rows.append([(x+c*.35*math.cos(a)-c*.15,s*y,h*math.sin(a)*(1 if math.sin(a)>0 else .5)) for a in [2*pi*j/12 for j in range(12)]])
            loft(g,ft,rows)
        arm(A,(.03,0),(.065,.20),.10,.07,.020,.013); arm(B_,(0,0),(-.05,.13),.07,.03,.013,.006)
        for i in range(11): t=i/10; feather(A,f2 if i%2 else ft,(.01+.035*t,s*(.005+.20*t),.001*(i%2)),180-s*(4*t),.165-.02*t,.036,sw=-.05*s)
        for i in range(12): t=i/11; feather(A,ft if i%2 else f2,(.03+.035*t,s*(.004+.196*t),.011),180-s*3*t,.095,.028)
        for i in range(10): t=i/9; feather(B_,f2 if i%2 else ft,(-.01-.045*t,s*(.004+.125*t),.001*(i%2)),180-s*(8+74*t**1.15),.150+.085*math.sin(t*2.4),.030-.006*t,droop=-.03*t)
        for i in range(8): t=i/7; feather(B_,ft if i%2 else f2,(-.0-.03*t,s*(.004+.10*t),.008),180-s*(8+50*t),.085,.026)
    ST=[("WingInL",(.02,.045,.018)),("WingInR",(.02,-.045,.018)),("WingOutL",(.085,.245,.018)),("WingOutR",(.085,-.245,.018))]
    cam=[((.75,-.55,.50),(-.02,0,0),50,(1300,800)),((.55,-.75,-.12),(0,0,0),50,(1300,800))]; L=[((1,-1,1.5),(0,0,0),.8,26,(255,220,190)),((-1,1,.8),(0,0,0),.6,26,(150,190,255)),((0,-1,-1),(0,0,0),.8,10,(255,190,160))]; W0=1; GR=20
elif WHAT=="station":
    wh=mat("StationWhite",(214,217,222),0,.5); gd=mat("Foil",(206,150,52),.7,.35); pnl=mat("SolarBlue",(16,28,84),.3,.2); org=mat("Orange",(226,104,28),0,.45); rad=mat("Radiator",(232,235,240),0,.4); gl=mat("CarGlass",(12,18,30),0,.05); gy=mat("PanelGrey",(150,154,162),0,.5)
    def module(g,a,b,r,m=wh):
        a,b=Vector(a),Vector(b); d=b-a; l=d.length; q=T(a)@d.to_track_quat('Z','Y').to_matrix().to_4x4()
        lathe(g,m,[(0,0),(r*.55,0),(r*.6,.12),(r*.92,.5),(r,.56),(r,l-.56),(r*.92,l-.5),(r*.6,l-.12),(r*.55,l),(0,l)],36,q)
        for z in [.7+i*(l-1.4)/5 for i in range(6)]: lathe(g,gy,[(r,z-.05),(r+.035,z-.04),(r+.035,z+.04),(r,z+.05)],36,q)
        for i in range(12):
            for k in range(5): 
                if random.random()<.55: boxm(g,random.choice((gy,wh,wh,gd)),(.05,r*.42,(l-1.4)/5*.78),q@Rm(i*30,'Z')@T((r+.012,0,.7+(k+.5)*(l-1.4)/5)),0)
        for i in range(4): bar(g,org,q@Vector(((r+.12)*math.cos(i*pi/2+.4),(r+.12)*math.sin(i*pi/2+.4),.9)),q@Vector(((r+.12)*math.cos(i*pi/2+.4),(r+.12)*math.sin(i*pi/2+.4),l-.9)),.025,5)
        for z in(0,l): lathe(g,dark,[(r*.5,z-.10),(r*.62,z-.10),(r*.62,z+.10),(r*.5,z+.10)],32,q)
        return q
    module("StationCore",(-9,0,0),(-2.4,0,0),2.1); module("StationCore",(-2.4,0,0),(3.2,0,0),2.2); module("StationCore",(3.2,0,0),(8.4,0,0),1.9)
    module("StationSide",(.4,2.2,0),(.4,8.2,0),1.9); module("StationSide",(.4,-2.2,0),(.4,-7.6,0),1.9,wh); module("StationSide",(-6,0,-2.1),(-6,0,-6),1.6)
    # window dome underneath
    lathe("StationCore",gy,[(0,-3.5),(.7,-3.5),(1.25,-2.9),(1.35,-2.1)],7,T((.4,0,0))); 
    for i in range(7): boxm("StationCore",gl,(.03,.62,.62),T((.4,0,-3.18))@Rm(i*360/7+360/14,'Z')@T((.96,0,0))@Rm(43,'Y'),.01)
    # docking port at the front, with guide petals
    lathe("StationCore",dark,[(.95,8.4),(1.15,8.45),(1.15,9.0),(1.0,9.05),(.95,9.05),(.95,8.4)],40,Rm(90,'Y')); lathe("StationCore",blk,[(0,8.6),(.95,8.6)],40,Rm(90,'Y'))
    for i in range(3): boxm("StationCore",al if 0 else steel,(.5,.42,.05),Rm(i*120,'X')@T((9.15,0,.92))@Rm(12,'Y'),.02)
    for i in range(12): boxm("StationCore",org if i%2 else wh,(.03,.36,.16),Rm(i*30,'X')@T((8.52,0,1.42)),.01)
    # long truss with solar wings and radiators
    for y in(-.8,.8):
        for z in(3.2,4.7): bar("StationTruss",steel,(-.9+y,-26,z),(-.9+y,26,z),.09)
    for i in range(27):
        y=-26+i*2; [bar("StationTruss",steel,(-1.7,y,z),(-.1,y,z),.06,6) for z in(3.2,4.7)]; [bar("StationTruss",steel,(x,y,3.2),(x,y,4.7),.06,6) for x in(-1.7,-.1)]
        if i<26: s=1 if i%2 else -1; bar("StationTruss",steel,(-.1,y,3.95-.75*s),(-.1,y+2,3.95+.75*s),.05,6); bar("StationTruss",steel,(-1.7,y,3.95+.75*s),(-1.7,y+2,3.95-.75*s),.05,6)
        if i%3==1: boxm("StationTruss",random.choice((wh,gd,gy)),(1.2,1.3,1.0),T((-.9,y+1,3.95)),.06)
    for x in(-1.6,-.2): bar("StationTruss",steel,(x*.6,0,2.1),(x,0,3.2),.12)
    for sy in(-1,1):
        for k,y in enumerate((14.5,22.5)):
            bar("StationTruss",steel,(-15.5,sy*y,3.95),(14,sy*y,3.95),.10,10); cyl("StationTruss",wh,(-.9,sy*y,3.95),.7,1.2,24,axis='X',bev=0)
            for sx in(-1,1):
                c=-.9+sx*8.6
                for w in(-1,1):
                    boxm("StationWings",pnl,(13.2,2.7,.05),T((c,sy*y+w*1.62,3.95)))
                    for i in range(23): boxm("StationWings",gd,(.035,2.7,.062),T((c-6.6+i*.6,sy*y+w*1.62,3.95)))
                    for i in range(5): boxm("StationWings",steel,(13.2,.03,.062),T((c,sy*y+w*1.62-1.35+i*.675,3.95)))
        for i in range(6): boxm("StationTruss",rad,(1.55,3.0,.06),T((-3.0-i*1.6,sy*6.6,3.6+(.12 if i%2 else -.12)))@Rm(8 if i%2 else -8,'Y'),.01); 
        bar("StationTruss",steel,(-1.7,sy*6.6,3.6),(-11.6,sy*6.6,3.6),.07)
    # dish, robot arm, aerials
    lathe("StationTruss",rad,[(0,0),(.5,.05),(1.0,.22),(1.4,.48),(1.38,.52),(.98,.27),(.5,.1),(0,.05)],36,T((-.9,3.0,6.3))@Rm(35,'Y')); bar("StationTruss",steel,(-.9,3,4.7),(-.9,3,6.3),.08); bar("StationTruss",steel,(-.9,3,6.3),(-.2,3,7.3),.03)
    for a,b in(((1.8,-1.2,2.0),(3.4,-2.6,5.4)),((3.4,-2.6,5.4),(8.6,-3.2,5.0)),((8.6,-3.2,5.0),(9.8,-2.6,3.2))): bar("StationTruss",wh,a,b,.17,14)
    for p in((1.8,-1.2,2.0),(3.4,-2.6,5.4),(8.6,-3.2,5.0),(9.8,-2.6,3.2)): cyl("StationTruss",gy,p,.30,.62,20,axis='Y')
    # a visiting capsule on the side module
    lathe("StationSide",wh,[(0,0),(.7,0),(.95,.3),(1.75,2.6),(1.8,2.8),(1.8,5.4),(1.5,5.5),(0,5.5)],40,T((.4,8.3,0))@Rm(-90,'X')); [boxm("StationSide",gl,(.5,.05,.6),T((.4,0,0))@Rm(a,'Y')@T((0,9.9,1.42))@Rm(-18,'X'),.08,3) for a in(-32,0,32)]; lathe("StationSide",blk,[(1.805,2.9),(1.815,2.9),(1.815,3.3),(1.805,3.3)],40,T((.4,8.3,0))@Rm(-90,'X'))
    text("StationCore",blk,"RoSpace",(.2,-2.225,.45),.95,0,.03,R=Rm(90,'X')) if 0 else None
    # name, wrapped round the middle module on both sides
    for a0 in(-62,118):
        text("StationCore",nv_ if 0 else mat("NameBlue",(16,50,130),0,.4),"RoSPACE",(0,0,0),1.05,ext=.02,font="arialbd.ttf"); o=lib.G[("StationCore","NameBlue")][-1]
        for v in o.data.vertices:
            x,y,z=v.co; th=math.radians(a0)+(y/2.25)*(1); rr_=2.262+z*.4; f=1 if a0<0 else -1; v.co=(5.8*0-6.0*0-5.7+f*x,rr_*math.cos(th),rr_*math.sin(th)*1.0) if 0 else (.4+f*x-6.1,2.17*math.cos(th)*(1+z*.1),2.17*math.sin(th)*(1+z*.1))
    wl=glow("StationWindows",(255,226,170),8); 
    for x in(-8,-7,-4.2,4.4,5.4,6.6):
        for s in(-1,1): cyl("StationWindows",wl,(x,s*(2.13 if x<-2 else 1.93)*math.cos(.35),(2.13 if x<-2 else 1.93)*math.sin(.35)),.20,.06,20,axis='Y')
    bake.SIZE.update(dict(StationCore=2048,StationSide=2048,StationTruss=1024,StationWings=1024))
    cam=[((24,-24,9),(0,0,2),34,(1400,800)),((21,-7,3.2),(3,0,.6),42,(1200,800))]; L=[((25,-30,30),(0,0,0),6,60000,(255,248,236)),((-20,20,-30),(0,0,0),20,12000,(90,150,255))]; W0=.12; GR=.7
elif WHAT=="earth":
    m=mat("Earth",(20,60,120),0,.6); bm=bmesh.new(); bmesh.ops.create_uvsphere(bm,u_segments=128,v_segments=64,radius=10); add("Earth",m,bm)
    base_=bake.surface
    def surface(m):
        r=base_(m); nt=m.node_tree; N=nt.nodes.new; K=nt.links.new; pos=N("ShaderNodeNewGeometry").outputs["Position"]
        def nz(s,d=10,o=0,dist=0,st=(1,1,1)):
            v=N("ShaderNodeVectorMath"); v.operation='MULTIPLY_ADD'; K(pos,v.inputs[0]); v.inputs[1].default_value=st; v.inputs[2].default_value=(o,o,o); t=N("ShaderNodeTexNoise"); t.inputs["Scale"].default_value=s; t.inputs["Detail"].default_value=d; t.inputs["Roughness"].default_value=.62; t.inputs["Distortion"].default_value=dist; K(v.outputs[0],t.inputs["Vector"]); return t.outputs[0]
        def rp(x,*st):
            c=N("ShaderNodeValToRGB"); e=c.color_ramp.elements
            while len(e)<len(st): e.new(.5)
            for q,(p,cl) in zip(e,st): q.position=p; q.color=tuple(cl)+(1,)
            K(x,c.inputs[0]); return c.outputs[0]
        def mx(f,a,b):
            t=N("ShaderNodeMix"); t.data_type='RGBA'; K(f,t.inputs[0]); K(a,t.inputs[6]); K(b,t.inputs[7]); return t.outputs[2]
        land=rp(nz(.14,12,31),(.50,(0,0,0)),(.515,(1,1,1))); sea=rp(nz(.14,12,31),(.38,(.004,.018,.075)),(.50,(.012,.075,.17))); soil=rp(nz(.33,10,7),(.38,(.03,.085,.025)),(.5,(.10,.12,.045)),(.62,(.33,.24,.12)))
        cl=rp(nz(.30,14,77,1.4,(1,1,1.7)),(.50,(0,0,0)),(.68,(1,1,1))); w=N("ShaderNodeRGB"); w.outputs[0].default_value=(.88,.91,.95,1); c=mx(cl,mx(land,sea,soil),w.outputs[0]); e=N("ShaderNodeEmission"); K(c,e.inputs[0]); r["color"]=e.outputs[0]
        if MODE=="shot": K(c,nt.nodes["Principled BSDF"].inputs["Base Color"])
        return r
    bake.surface=surface; bake.SIZE["Earth"]=2048
    cam=[((0,-32,6),(0,0,0),50,(900,900))]; L=[((30,-30,20),(0,0,0),8,30000,(255,250,240))]; W0=.02
bake.SIZE.update(dict(TruckCab=2048,TruckTrailer=2048,TruckWheel=1024,TruckDual=1024,BirdBody=1024,WingInL=512,WingInR=512,WingOutL=512,WingOutR=512))
