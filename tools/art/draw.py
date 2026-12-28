import math,random,glob,subprocess
from fontTools.ttLib import TTFont
from fontTools.pens.recordingPen import DecomposingRecordingPen
CREME,PAPIER,FEU,NOIR,BLANC,BLEU,OMBRE='#F6E7C9','#EBD5AC','#F2501E','#15110F','#FFFAEE','#1F6F78','#B93412'
F=TTFont(glob.glob('x_fontsource-anton*/package/files/anton-latin-400-normal.woff2')[0]); G=F.getGlyphSet(); C=F.getBestCmap(); UPM=F['head'].unitsPerEm
def contours(t):
    """Text as polylines, y down, unit: em."""
    x=0; out=[]
    for ch in t:
        g=G[C[ord(ch)]]; p=DecomposingRecordingPen(G); g.draw(p); cur=[]; last=(0,0)
        def seg(a,b,n):
            for i in range(1,n+1): cur.append((a[0]+(b[0]-a[0])*i/n,a[1]+(b[1]-a[1])*i/n))
        for op,a in p.value:
            if op=='moveTo': cur=[a[0]]; last=a[0]
            elif op=='lineTo': seg(last,a[0],10); last=a[0]
            elif op=='qCurveTo':
                pts=list(a); on=[]; q=last
                for i in range(len(pts)-1):
                    c=pts[i]; e=pts[i+1] if i==len(pts)-2 else((pts[i][0]+pts[i+1][0])/2,(pts[i][1]+pts[i+1][1])/2)
                    for k in range(1,9): u=k/8; cur.append(((1-u)**2*q[0]+2*u*(1-u)*c[0]+u*u*e[0],(1-u)**2*q[1]+2*u*(1-u)*c[1]+u*u*e[1]))
                    q=e
                last=q
            elif op in('closePath','endPath'):
                if cur: seg(last,cur[0],10); out.append([((x+X)/UPM,-Y/UPM) for X,Y in cur])
                cur=[]
        x+=g.width
    return out
def boite(c): X=[p[0] for q in c for p in q]; Y=[p[1] for q in c for p in q]; return min(X),min(Y),max(X),max(Y)
def poser(c,x,y,w,h=None):
    a,b,d,e=boite(c); s=w/(d-a); t=s if h is None else h/(e-b); return [[(x+(p[0]-a)*s,y+(p[1]-b)*t) for p in q] for q in c]
def d(c): return ''.join('M'+'L'.join('%.1f %.1f'%p for p in q)+'Z' for q in c)
def P(c,f,extra=''): return '<path d="%s" fill="%s" fill-rule="nonzero" %s/>'%(d(c),f,extra)
def poly(pts,f,extra=''): return P([pts],f,extra)
def plis(x,y,w,h,froisse=1.0,graine=3):
    """Dent: the right side of the word was hit. Facets, like sheet metal."""
    r=random.Random(graine); nx,ny=9,4; g={}
    for i in range(nx+1):
        for j in range(ny+1):
            k=min((i/nx)**1.3,.72)*froisse; dx=(r.uniform(-1,1)*.034-.20*max(0,i/nx-.45)**1.3)*w*k; dy=(r.uniform(-1,1)*.13+(.10 if i%2 else -.10)*(1 if j<2 else -.6))*h*k; g[i,j]=(dx,dy)
    def f(p):
        u=min(max((p[0]-x)/w,0),.99999)*nx; v=min(max((p[1]-y)/h,0),.99999)*ny; i,j=int(u),int(v); a,b=u-i,v-j
        if a+b<=1: q=[(1-a-b,g[i,j]),(a,g[i+1,j]),(b,g[i,j+1])]
        else: q=[(a+b-1,g[i+1,j+1]),(1-a,g[i,j+1]),(1-b,g[i+1,j])]
        return p[0]+sum(z*e[0] for z,e in q),p[1]+sum(z*e[1] for z,e in q)
    cells=[]
    for i in range(nx):
        for j in range(ny):
            pt=lambda I,J:(x+w*I/nx,y+h*J/ny)
            for T in([(i,j),(i+1,j),(i,j+1)],[(i+1,j+1),(i,j+1),(i+1,j)]): cells.append(([pt(*t) for t in T],[g[t] for t in T],i/nx))
    return f,cells
def cabosse(t,x,y,w,h,f,ident):
    c=poser(contours(t),x,y,w,h); m,cells=plis(x,y,w,h); q=[[m(p) for p in k] for k in c]; r=random.Random(8)
    s='<clipPath id="%s"><path d="%s"/></clipPath>'%(ident,d(q))+P(q,f)+'<g clip-path="url(#%s)">'%ident
    for tri,dep,k in cells:
        gx=(dep[1][0]-dep[0][0]); gy=(dep[2][1]-dep[0][1]); n=(gx*.6-gy)/h*2.6*(1 if k>.1 else 0)
        o=min(abs(n),.62); 
        if o>.05: s+=poly([(p[0]+e[0],p[1]+e[1]) for p,e in zip(tri,dep)],'#fff' if n>0 else '#000','fill-opacity="%.2f"'%(o*.75))
    return s+'</g>'
def collerette(cx,cy,rx,ry,n,ep,trait):
    """Ruff: rounded pleats around an ellipse, far ones first."""
    o=[]
    for i in range(n):
        a=2*math.pi*(i+.25)/n; o.append((math.sin(a),a))
    s=''
    for si,a in sorted(o):
        x,y=cx+rx*math.cos(a),cy+ry*si+ep*.35*max(si,0); ix,iy=cx+rx*.50*math.cos(a),cy+ry*.05*si-ep*.35
        ux,uy=x-ix,y-iy; l=math.hypot(ux,uy) or 1; ux/=l; uy/=l; w=max(rx*math.pi/n*(.50+.72*abs(si)),ep*.42); px,py=-uy,ux
        A=(x-px*w,y-py*w); B=(x+px*w,y+py*w)
        s+='<path d="M%.1f %.1fL%.1f %.1fA%.1f %.1f 0 0 0 %.1f %.1fL%.1f %.1fZ" fill="%s" stroke="%s" stroke-width="%.1f" stroke-linejoin="round"/>'%(ix-px*w*.35,iy-py*w*.35,A[0],A[1],w,w,B[0],B[1],ix+px*w*.35,iy+py*w*.35,BLANC,NOIR,trait)
        s+='<path d="M%.1f %.1fL%.1f %.1f" stroke="%s" stroke-width="%.1f" stroke-linecap="round"/>'%(x+ux*w*.35,y+uy*w*.35,x-ux*w*.9,y-uy*w*.9,NOIR,w*.42)
    return s
def casque(cx,cy,r,inc=0):
    """Full-face racing helmet, profile, looking right."""
    k=r/100
    s='<g transform="translate(%.1f %.1f) rotate(%.1f) scale(%.4f)">'%(cx,cy,inc,k)
    coque='M-98 28C-112 -52 -62 -108 8 -106C66 -104 100 -66 104 -14C106 6 110 22 118 40C124 56 116 74 96 82L42 100C10 110 -52 108 -76 92C-90 80 -95 56 -98 28Z'
    s+='<clipPath id="cq"><path d="%s"/></clipPath><path d="%s" fill="%s"/>'%(coque,coque,BLANC)
    s+='<g clip-path="url(#cq)"><path d="M-120 -40C-60 -92 20 -100 60 -140L10 -160L-140 -120Z" fill="%s"/><path d="M-120 -14C-56 -66 34 -74 92 -96L74 -126C20 -92 -56 -88 -124 -38Z" fill="%s"/><path d="M-120 70C-70 60 -20 66 20 120L-120 130Z" fill="%s"/>'%(FEU,NOIR,FEU)
    s+='<path d="M-98 28C-112 -52 -62 -108 8 -106C-50 -90 -78 -44 -70 20C-66 60 -52 84 -20 104L-90 110Z" fill="#000" fill-opacity=".13"/></g>'
    s+='<path d="M112 -30C74 -46 34 -46 4 -34C-6 -18 -4 14 8 34C44 44 86 42 122 30C120 10 118 -10 112 -30Z" fill="%s"/>'%NOIR
    s+='<path d="M104 -20C74 -32 44 -33 18 -25C13 -16 13 -6 16 4C44 -10 76 -12 107 -6Z" fill="%s"/>'%BLEU
    s+='<path d="M96 -17C78 -24 62 -26 46 -25L38 -16C58 -18 78 -16 98 -11Z" fill="%s" fill-opacity=".85"/>'%BLANC
    s+='<circle cx="-2" cy="0" r="9" fill="%s"/><circle cx="-2" cy="0" r="4" fill="%s"/>'%(BLANC,NOIR)
    s+='<g stroke="%s" stroke-width="6" stroke-linecap="round"><path d="M70 58L98 52M68 72L94 65"/></g>'%NOIR
    return s+'<path d="%s" fill="none" stroke="%s" stroke-width="6" stroke-linejoin="round"/></g>'%(coque,NOIR)
def roue(x,y,r,a=1): return '<g transform="translate(%.1f %.1f) scale(%.2f 1)"><circle r="%.1f" fill="%s"/><circle r="%.1f" fill="%s"/><circle r="%.1f" fill="%s"/>'%(x,y,a,r,NOIR,r*.55,BLANC,r*.40,NOIR)+''.join('<rect x="%.1f" y="%.1f" width="%.1f" height="%.1f" fill="%s" transform="rotate(%d)"/>'%(-r*.05,-r*.5,r*.1,r,BLANC,q) for q in(0,45,90,135))+'</g>'
def epave(cx,cy,w,inc=-8):
    """Wrecked stock car, side view, nose crushed to the left (towards the helmet)."""
    k=w/400
    s='<g transform="translate(%.1f %.1f) rotate(%.1f) scale(%.4f)">'%(cx,cy,inc,k)
    corps=[(-168,8),(-186,-14),(-160,-30),(-150,-14),(-134,-46),(-118,-26),(-104,-52),(-84,-46),(-50,-92),(-8,-104),(48,-98),(66,-84),(104,-50),(150,-54),(196,-44),(200,-22),(192,-14),(198,8),(186,30),(150,34),(-60,36),(-150,32),(-166,24)]
    s+=poly(corps,FEU,'stroke="%s" stroke-width="7" stroke-linejoin="round"'%NOIR)
    s+=poly([(-168,8),(-186,-14),(-160,-30),(-150,-14),(-150,32),(-166,24)],OMBRE)+poly([(-134,-46),(-118,-26),(-112,34),(-150,32),(-150,-14)],'#FF7A45')+poly([(-118,-26),(-104,-52),(-84,-46),(-92,34),(-112,34)],OMBRE)
    s+=poly([(-84,6),(198,2),(186,30),(-86,34)],BLANC)+poly([(-84,6),(198,2),(197,9),(-84,14)],NOIR)
    s+=poly([(-70,-46),(-44,-82),(-10,-93),(-8,-50)],NOIR)+poly([(4,-51),(2,-94),(42,-89),(86,-52)],NOIR)
    s+='<path d="M-54 -54L-34 -78M-40 -50L-20 -84M-54 -66L-22 -62M20 -56L30 -86" stroke="%s" stroke-width="3"/>'%BLANC
    s+='<path d="M-3 -48L-6 32M94 -46C90 -20 92 4 84 30M-84 -46L-90 34" stroke="%s" stroke-width="5" fill="none"/>'%NOIR
    s+=poly([(110,-30),(140,-34),(132,-20),(150,-12),(118,-10)],OMBRE)+poly([(192,-14),(214,-8),(206,2),(224,14),(196,10)],NOIR)
    s+='<circle cx="42" cy="-20" r="25" fill="%s" stroke="%s" stroke-width="5"/>'%(BLANC,NOIR)
    n=poser(contours('?'),31,-37,20); s+=P(n,NOIR)
    s+=poly([(-198,30),(-150,22),(-146,34),(-190,44)],NOIR)
    for x in(-100,134): s+='<circle cx="%d" cy="32" r="42" fill="%s"/>'%(x,NOIR)
    s+=roue(134,34,33)+roue(-104,40,33,.72)
    return s+'</g>'
def fumee(x,y,k,f,o=1):
    r=random.Random(5); s='<g fill="%s" opacity="%s">'%(f,o)
    for i in range(15): t=i/14; s+='<circle cx="%.1f" cy="%.1f" r="%.1f"/>'%(x+k*(math.sin(t*5.2)*34*(.35+t)+r.uniform(-14,14)*t),y-k*t*185,k*(10+40*t**1.2))
    return s+'</g>'
def bras(k=1):
    """Doublet sleeve and gauntlet, palm up. Origin: palm centre."""
    s='<g transform="scale(%.3f)" stroke="%s" stroke-width="12" stroke-linejoin="round" stroke-linecap="round">'%(k,NOIR)
    s+='<path d="M-640 700C-600 470 -440 380 -290 372C-210 366 -150 330 -110 250L70 330C40 470 -50 560 -180 600C-300 640 -380 700 -400 800Z" fill="%s"/>'%NOIR
    for a in range(5): t=a/4; x,y=-520+t*400,520-t*150-(t**3)*40; s+='<path d="M%.0f %.0fq46 70 20 150q-52 -58 -20 -150Z" fill="%s" stroke="none"/>'%(x,y,FEU)
    s+='<path d="M-138 262C-96 222 -30 224 30 252C76 274 96 304 92 340C40 330 -80 316 -138 262Z" fill="%s"/>'%BLANC
    for a in range(6): t=a/5; s+='<path d="M%.0f %.0fq6 22 -6 44" fill="none" stroke-width="7"/>'%(-104+t*168,250+t*40)
    s+='<path d="M-104 236C-120 150 -150 96 -196 44C-216 18 -190 -8 -160 10C-130 30 -106 48 -80 58C-20 70 60 66 128 40C170 20 208 34 196 60C176 104 124 128 96 170C80 200 78 230 66 262C10 262 -60 256 -104 236Z" fill="%s"/>'%BLANC
    s+='<path d="M-62 62C-54 92 -40 108 -20 118M4 68C8 94 18 108 34 114M66 58C66 80 72 92 86 100" fill="none" stroke-width="8"/>'
    return s+'</g>'
def scene(cx,cy,k,ident=''):
    """Hamlet and the wreck; cx, cy: centre of the group; k: scale (1 = 2000 px wide)."""
    s='<g transform="translate(%.1f %.1f) scale(%.4f)">'%(cx,cy,k)
    s+=fumee(190,-150,2.0,NOIR)
    s+='<path d="M-1060 900C-1040 640 -900 500 -700 452L-120 452C40 500 120 640 130 900Z" fill="%s"/>'%NOIR
    for i in range(6): x=-930+i*150; s+='<path d="M%d %dq40 110 8 250q-56 -110 -8 -250Z" fill="%s"/>'%(x,560-(20 if 0<i<5 else 0),FEU)
    s+='<g transform="translate(470 40)">'+bras(1.0)+'</g>'
    s+=collerette(-410,395,400,92,23,64,9)+casque(-410,40,330,-7)
    s+=epave(480,-62,900,-7)
    s+='<g transform="translate(470 40)"><path d="M-196 44C-216 18 -190 -8 -160 10C-140 24 -124 40 -128 62C-150 84 -176 70 -196 44Z" fill="%s" stroke="%s" stroke-width="12"/></g>'%(BLANC,NOIR)
    for x,y,a in((60,-190,20),(-20,-70,70),(-90,-240,130),(-60,-330,45)): s+='<g transform="translate(%d %d) rotate(%d)">'%(x,y,a)+poly([(-20,-8),(18,-14),(24,8),(-10,14)],BLANC if a%20 else FEU,'stroke="%s" stroke-width="6"'%NOIR)+'</g>'
    return s+'</g>'
def damier(x,y,w,h,n,l=2):
    c=w/n; return ''.join('<rect x="%.1f" y="%.1f" width="%.2f" height="%.2f" fill="%s"/>'%(x+i*c,y+j*h/l,c+.4,h/l+.4,NOIR if (i+j)%2 else BLANC) for i in range(n) for j in range(l))
def rayons(cx,cy,R,n,f,o): return '<g fill="%s" fill-opacity="%s">'%(f,o)+''.join('<path d="M%.1f %.1fL%.1f %.1fL%.1f %.1fZ"/>'%(cx,cy,cx+R*math.cos(a),cy+R*math.sin(a),cx+R*math.cos(a+math.pi/n),cy+R*math.sin(a+math.pi/n)) for a in [2*math.pi*i/n for i in range(n)])+'</g>'
def titre(x,y,w,ident='t',coul=NOIR):
    """Three lines, w wide. Returns svg, height."""
    h=w*.275; m=w*.028; h2=w*.118; s=P(poser(contours('DERBY'),x,y,w,h),coul)
    y2=y+h+m; t=poser(contours('OR NOT'),0,0,w*.40,h2); s+='<g transform="translate(%.1f %.1f)">'%(x+w*.30,y2)+P(t,FEU)+'</g>'
    for a in(0,.735): s+='<rect x="%.1f" y="%.1f" width="%.1f" height="%.1f" fill="%s"/>'%(x+a*w,y2+h2*.40,w*.265,h2*.20,coul)
    y3=y2+h2+m*1.5; s+=cabosse('DERBY',x,y3,w,h,coul,ident); return s,y3+h-y
def svg(w,h,b,fond=True): return '<svg xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink" width="%d" height="%d" viewBox="0 0 %d %d">'%(w,h,w,h)+b+'</svg>'
def rendre(nom,w,h,b,W=None):
    open(nom+'.svg','w').write(svg(w,h,b)); subprocess.run(['rsvg-convert','-w',str(W or w),nom+'.svg','-o',nom+'.png'],check=True)
def affiche():
    b='<rect width="2000" height="3000" fill="%s"/>'%CREME; b+=rayons(1000,2230,2600,28,PAPIER,.75)
    b+='<circle cx="1000" cy="2230" r="800" fill="%s"/>'%FEU
    t,h=titre(130,130,1740); b+=t+scene(1010,2270,.93); b+=damier(0,2900,2000,100,40); return b
def icone(petit=False): # 1024
    b='<defs><clipPath id="r"><rect width="1024" height="1024" rx="210"/></clipPath></defs><g clip-path="url(#r)"><rect width="1024" height="1024" fill="%s"/>'%FEU+rayons(512,480,900,18,'#FF7238',.8)
    b+='<path d="M20 1100C40 900 200 800 400 790L640 790C840 800 990 900 1010 1100Z" fill="%s"/>'%NOIR
    return b+(collerette(505,815,420,80,9,130,34) if petit else collerette(505,800,420,96,17,96,14))+casque(505,430,372,-6)+'</g>'
def fond(w,h,cx,cy,R): return '<rect width="%d" height="%d" fill="%s"/>'%(w,h,CREME)+rayons(cx,cy,max(w,h)*1.5,32,PAPIER,.75)+'<circle cx="%.0f" cy="%.0f" r="%.0f" fill="%s"/>'%(cx,cy,R,FEU)
def large(w,h):
    """Wide picture: title left, scene right."""
    b=fond(w,h,w*.70,h*.62,h*.50); lt=min(w*.40,h*.62/.70); t,ht=titre(w*.05,0,lt); b+='<g transform="translate(0 %.1f)">'%((h*.95-ht)/2)+t+'</g>'
    return b+scene(w*.70,h*.62,h/1720)+damier(0,h*.95,w,h*.05,int(w/(h*.025)),2)
def panorama(w,h): return fond(w,h,w*.64,h*.66,h*.60)+scene(w*.64,h*.62,h/1450)+damier(0,h*.95,w,h*.05,int(w/(h*.025)),2)
def ligne():
    """One-line logo for the menu, 2400 x 330."""
    s=P(poser(contours('DERBY'),20,40,840,250),BLANC)+P(poser(contours('OR NOT'),910,40,560,250),FEU)
    return s+cabosse('DERBY',1520,40,840,250,BLANC,'u')
def decor(): # 1400 x 1000, transparent
    return '<clipPath id="b"><rect width="1400" height="1000"/></clipPath><g clip-path="url(#b)"><circle cx="700" cy="640" r="560" fill="%s"/>'%FEU+scene(690,640,.62)+'</g>'
if __name__=='__main__':
    rendre('affiche',2000,3000,affiche()); rendre('cover',2000,3000,affiche(),600); rendre('icone',1024,1024,icone()); rendre('icone_petite',1024,1024,icone(True))
    rendre('backdrop',2560,827,panorama(2560,827)); rendre('grid',1840,860,large(1840,860)); rendre('social',1280,640,large(1280,640))
    t,h=titre(20,20,1160,'l',BLANC); rendre('logo',1200,int(h)+40,t)
    rendre('menu_logo',2400,330,ligne(),1600); rendre('menu_scene',1400,1000,decor())
