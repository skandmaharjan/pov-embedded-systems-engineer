# Where everything sits, measured from a photo (pixels of the photo -> millimetres).
# Board centre = 0,0. +y = USB end. The photo has USB on the right, so it is turned a quarter turn.
K=17.2; T=1.6; P=2.54
W,H=57.8,105.8
def q(ix,iy): return ((iy-687.5)/K,(ix-994)/K)
OFF=dict(A=(60,170),B=(780,170),C=(1120,170),D=(60,385),E=(780,385),F=(1120,385))
def v(n,x,y): return q(OFF[n][0]+x,OFF[n][1]+y)
LEFT =["3V3","PA25","PB23","PA8","PA26","PB24","PB9","PA27","PB2","PB3"]
LEFT2=["5V","GND","PB19","PA22","PB18","PA18","PA24","PA17","PA16","PA15"]
RIGHT2=["PB4","PB1","PA28","PA31","PB20","PB13","PA10","PA11","PA12","PA13"]
RIGHT=["GND","PB12","PB17","PB15","NRST","PB8","PB7","PB6","PB0","PB16"]
HX=21.45; HY=q(820,0)[1]
JUMP=["GND","5V","3V3","RXD","TXD","NRST","SWDIO","SWCLK","BSL"]; JY=q(1226.5,0)[1]
def hdr_y(i): return HY+(4.5-i)*P
def jx(i): return q(0,560.5)[0]+(i-4)*P
MCU=q(776,724); PROBE=q(1530,467); USB=(q(0,380)[0],H/2-2.6)
S1=q(1142,225); S2=q(1141,1145); RST=q(1867,982)          # edge buttons, they press inwards from the side
LED1=q(247,703); LED2=q(266,630); PWR=q(1270,232); DBG=q(1304,232)
THERM=v('A',487,257); LDR=v('A',200,848)
HOLES=[q(122,230),q(126,1147),q(1865,225),q(1867,1142)]
# pin strips: list of pins, which two carry a cap, name
STRIPS=[([v('A',x,128) for x in(387,430,473)],None,"J11"),([v('A',x,180) for x in(387,430,473)],(1,2),"J9"),([v('A',x,310) for x in(562,606,650)],(1,2),"J15"),
([v('B',x,310) for x in(104,148,192)],(1,2),"J14"),([v('B',x,697) for x in(104,148,192)],(1,2),"J21"),([v('B',x,750) for x in(104,148,192)],(1,2),"J22"),
([v('A',x,482) for x in(450,494)],(0,1),"J13"),([v('A',x,378) for x in(254,298)],(0,1),"J5"),([v('A',x,422) for x in(254,298)],(0,1),"J6"),([v('A',x,467) for x in(254,298)],(0,1),"J7"),
([v('A',x,533) for x in(254,298)],(0,1),"J4"),([v('A',x,765) for x in(254,298)],(0,1),"J16"),([v('A',x,810) for x in(254,298)],(0,1),"J17"),([v('A',x,855) for x in(254,298)],(0,1),"J18"),
([v('A',x,910) for x in(392,436,480)],None,"J10"),([v('B',x,158) for x in(350,394)],(0,1),"J8"),
([v('A',210,625)],None,""),([v('A',298,625)],None,""),([v('A',210,669)],None,""),([v('A',298,669)],None,""),([v('A',254,y) for y in(582,625)],(0,1),""),([v('A',254,y) for y in(669,712)],(0,1),"")]
SOCK=[q(1154,969),q(1299,969)]                                   # the two 10-pin debug sockets
EDGE=[(v('A',45,257+43.6*i),v('A',88,257+43.6*i)) for i in range(16)]
EDGET=[("B27","A0"),("B26","B25"),("B23","B22"),("B21","B11"),("B10","B5"),("A23","A1"),("A21","A14"),("A7","A6"),("A5","A4"),("A3","A2"),("A12","GND"),("A13","GND"),("A10","A11"),("5V",""),("3V3",""),("GND","")]
THRU=[v('D',155+43.3*i,760) for i in range(5)]+[v('A',*p) for p in((43,118),(131,118),(88,162),(43,205),(131,205))]+[v('C',368+43.5*i,37) for i in range(7)]+[v('C',x,711) for x in(285,330,374)]
FID=[v('A',318,60),v('C',740,682),v('C',272,905)]
# small parts: photo view, x, y, long side along photo (h/v), kind (r resistor, c capacitor, e empty pads)
_s="""A 222 60 v e|A 250 60 v r|A 307 152 v r|A 172 258 v e|A 210 258 v e|A 241 258 v r|A 272 258 v r|A 302 255 v c|A 430 257 h r|A 428 312 v r|A 459 312 v e|A 490 312 v e|A 207 361 h r|A 207 391 h r|A 207 420 h r|A 213 530 v r
A 340 580 h r|A 340 710 h r|A 384 613 v r|A 384 678 v r|A 174 618 v r|A 174 675 v r|A 192 757 v c|A 217 765 v r|A 440 735 h r|A 440 765 h r|A 440 795 h r|A 440 827 h r|A 487 557 v e|A 487 605 v e|A 526 555 v c|A 526 605 v c|A 552 513 v c|A 578 525 v c
A 465 637 h e|A 504 652 v c|A 551 718 h c|A 551 745 h e|A 625 405 v r|A 650 407 v e|A 680 402 v e|A 710 402 v e|A 740 402 v e|A 736 290 h r|A 742 320 h e|A 782 380 h c|A 782 408 h r|A 615 705 v e|A 637 705 v e|A 664 738 v r|A 705 692 h r|A 692 728 v e|A 716 728 v c
B 353 112 h r|B 489 118 v r|B 524 118 v r|B 258 373 h r|B 258 403 h e|B 258 433 h r|B 258 464 h e|B 258 494 h r|B 258 525 h e|B 258 556 h r|B 258 586 h e|B 258 617 h r|B 258 647 h e|B 192 417 h r|B 192 464 h r|B 192 512 h r|B 192 560 h r|B 192 588 h r|B 192 617 h r|B 252 692 v r|B 282 695 v e|B 101 402 v e
C 473 115 v c|C 508 75 h c|C 558 75 h c|C 557 115 v c|C 579 115 v c|C 670 95 h c|C 670 126 h r|C 585 210 h c|C 627 263 v c|C 592 327 h c|C 592 351 h c|C 592 375 h c|C 592 398 h c|C 663 316 v r|C 699 318 v c|C 727 318 v c|C 709 418 h c|C 656 508 v c|C 355 487 v c
C 217 405 h c|C 440 690 h c|C 440 716 h c|C 440 760 h c|C 491 760 h c|C 543 760 h c|C 583 695 v c|C 360 845 v e|C 383 845 v e|C 551 843 v r|C 611 843 v c|C 380 885 h c|C 385 915 h c|F 343 748 v c|F 445 748 v c|F 583 750 v c|F 611 750 v c|F 637 750 v c"""
_l=[p.split() for r in _s.split("\n") for p in r.split("|")]
_l+=[("C",240+23.5*i,115,"v","r" if i==0 else "c") for i in range(8)]+[("C",217,220+24.3*i,"h","r" if i==2 else "c") for i in range(5)]+[("C",x,487,"v","r" if x==470 else "c") for x in(402,425,448,470,493,516,540,563,586)]+[("C",x,646,"v","r" if x==408 else "c") for x in(337,361,384,408,431,455)]+[("C",x,845,"v","c") for x in(407,430,454,477,502,525)]
SMALL=[(*v(n,float(x),float(y)),90 if o=='h' else 0,k) for n,x,y,o,k in _l]
# other little chips: centre, size x, size y (mm), kind
ICS=[(*v('A',235,160),4,4.6,"so8"),(*v('C',530,692),4,4,"qfn"),(*v('C',705,473),3,3,"qfn"),(*v('C',588,257),2.6,2.8,"qfn"),(*v('B',394,676),1.7,1.7,"qfn"),(*v('B',506,676),1.7,1.7,"qfn"),
(*v('C',200,360),2.9,1.6,"sot"),(*v('C',480,900),1.3,2,"sot"),(*v('C',550,900),1.3,2,"sot"),(*v('C',622,900),1.3,2,"sot"),(*v('F',388,748),2.9,1.6,"sot"),(*v('F',540,745),1.5,2,"sot"),(*v('F',482,750),2,2,"coil"),
(*v('C',618,706),3.8,1.9,"tant"),(*v('C',672,902),3.8,1.9,"tant"),(*v('A',559,582),3.2,1.5,"xtal"),(*v('A',550,668),3.2,2.5,"xtal")]
OUT=[]                                                            # outline with the two finger notches beside S1 and S2
for sx in(1,-1):
    ys=[-H/2,q(1068,0)[1],q(1090,0)[1],q(1196,0)[1],q(1218,0)[1],H/2]; xs=[W/2,W/2,W/2-.7,W/2-.7,W/2,W/2]
    pts=[(sx*a,b) for a,b in zip(xs,ys)]; OUT+=pts if sx>0 else pts[::-1]
