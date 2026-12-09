import numpy as np, matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
from matplotlib.colors import LightSource
from matplotlib import font_manager

SIZE=1024; HALF=512; SEED=4242
BASEH=30; HS=28; RH=45; INSET=150; BR=70
rng=np.random.default_rng(SEED)

# 3D Perlin (gradient) noise, vectorized
perm=np.arange(256); rng.shuffle(perm); perm=np.concatenate([perm,perm])
grads=np.array([[1,1,0],[-1,1,0],[1,-1,0],[-1,-1,0],[1,0,1],[-1,0,1],[1,0,-1],[-1,0,-1],[0,1,1],[0,-1,1],[0,1,-1],[0,-1,-1]],float)
def fade(t): return t*t*t*(t*(t*6-15)+10)
def pnoise(x,y,z):
    xi=np.floor(x).astype(int)&255; yi=np.floor(y).astype(int)&255; zi=int(np.floor(z))&255
    xf=x-np.floor(x); yf=y-np.floor(y); zf=z-np.floor(z)
    u,v,w=fade(xf),fade(yf),fade(zf)
    def g(h,dx,dy,dz):
        gr=grads[h%12]; return gr[...,0]*dx+gr[...,1]*dy+gr[...,2]*dz
    def H(a,b,c): return perm[perm[perm[a]+b]+c]
    res=0
    out=[]
    for cx in (0,1):
        for cy in (0,1):
            for cz in (0,1):
                h=H((xi+cx)&255,(yi+cy)&255,(zi+cz)&255)
                out.append(((cx,cy,cz),g(h,xf-cx,yf-cy,zf-cz)))
    d={k:v_ for k,v_ in out}
    lerp=lambda a,b,t:a+t*(b-a)
    x00=lerp(d[(0,0,0)],d[(1,0,0)],u); x10=lerp(d[(0,1,0)],d[(1,1,0)],u)
    x01=lerp(d[(0,0,1)],d[(1,0,1)],u); x11=lerp(d[(0,1,1)],d[(1,1,1)],u)
    return lerp(lerp(x00,x10,v),lerp(x01,x11,v),w)

N=512
xs=np.linspace(-HALF,HALF,N); X,Z=np.meshgrid(xs,xs)
def rawfbm(x,z):
    t=0;a=1;f=1/220
    for i in range(1,5):
        t+=pnoise(x*f,z*f,(SEED%97)+i*17.3)*a; a*=.5; f*=2
    return t
def sym(fn,x,z):
    w=np.clip(0.5+(x+z)/300,0,1); w=w*w*(3-2*w)
    return fn(x,z)*w+fn(-x,-z)*(1-w)
H=BASEH+sym(rawfbm,X,Z)*HS
ridge=sym(lambda x,z:1-np.abs(pnoise(x/300,z/300,(SEED%97)+99)),X,Z); H+=ridge**3*RH
d=HALF-INSET; bases=[(-d,-d),(d,d)]
for bx,bz in bases:
    dist=np.hypot(X-bx,Z-bz); t=np.clip((dist-BR)/60,0,1); H=BASEH*(1-t)+H*t
edge=np.maximum(abs(X),abs(Z)); H=np.where(edge>HALF-60,H+(edge-(HALF-60))*1.5,H)
H=np.clip(H,4,196)

n2=sym(lambda x,z:pnoise(x/90,z/90,(SEED%97)+5),X,Z)
C={"lava":(0.85,0.32,0.12),"glacier":(0.72,0.86,0.95),"snow":(0.93,0.94,0.98),"slate":(0.42,0.44,0.5),"salt":(0.82,0.78,0.74),"basalt":(0.25,0.25,0.29)}
img=np.zeros(H.shape+(3,))
def put(mask,c): img[mask]=C[c]
put(np.ones_like(H,bool),"basalt"); put((n2>0.25),"salt")
mid=(H>BASEH+25); put(mid&(n2>0),"snow"); put(mid&(n2<=0),"slate")
put(H>BASEH+45,"glacier"); put(H<BASEH-8,"lava")

# objects (mirrored)
def far(x,z,m): return all(np.hypot(x-bx,z-bz)>=m for bx,bz in bases)
def mirrored(count,m):
    pts=[];tries=0
    while len(pts)<count*2 and tries<count*30:
        tries+=1; x,z=rng.uniform(-HALF+80,HALF-80,2)
        if far(x,z,m) and abs(x+z)>40: pts+= [(x,z),(-x,-z)]
    return pts
nodes=mirrored(7,160); spires=mirrored(24,120)

ls=LightSource(azdeg=300,altdeg=35)
shaded=ls.shade_rgb(img,H,vert_exag=2.5,blend_mode="soft")

fp=sorted([f for f in font_manager.findSystemFonts() if "Noto" in f and "CJK" in f and "Sans" in f and "Bold" not in f])
if fp: font_manager.fontManager.addfont(fp[0]); plt.rcParams["font.family"]=font_manager.FontProperties(fname=fp[0]).get_name()

# 1) overview
fig,ax=plt.subplots(figsize=(10,10),dpi=130); fig.patch.set_facecolor("#14101e")
ax.imshow(shaded,extent=[-HALF,HALF,HALF,-HALF])
for x,z in spires: ax.plot(x,z,marker="^",color="#bfe6ff",ms=6,mec="#2b4660")
for x,z in nodes: ax.plot(x,z,marker="*",color="#be5aff",ms=17,mec="white",mew=.8)
cols=["#00d8ff","#ff6a1a"]; names=["TIDE 포지","EMBER 포지"]
for (bx,bz),c,nm in zip(bases,cols,names):
    ax.add_patch(plt.Circle((bx,bz),BR,fill=False,ec=c,lw=2.5,ls="--"))
    ax.plot(bx,bz,"s",color=c,ms=16,mec="white",mew=1.5)
    ax.text(bx,bz+(45 if bz<0 else -45),nm,color="white",ha="center",fontsize=13,weight="bold",bbox=dict(fc=c,ec="none",alpha=.85,pad=3))
ax.set_xlim(-HALF,HALF); ax.set_ylim(HALF,-HALF); ax.axis("off")
ax.set_title("Shardfall: Hover Front — 맵 프리뷰 (시드 4242, 1024×1024 stud)",color="white",fontsize=15,pad=12)
from matplotlib.lines import Line2D
leg=[Line2D([],[],marker="*",ls="",color="#be5aff",ms=14,label="샤드 광맥"),Line2D([],[],marker="^",ls="",color="#bfe6ff",ms=9,label="얼음 첨탑"),Line2D([],[],marker="s",ls="",color=(0.85,0.32,0.12),ms=10,label="지열 균열"),Line2D([],[],marker="s",ls="",color=C["glacier"],ms=10,label="빙하 능선")]
ax.legend(handles=leg,loc="lower left",facecolor="#14101e",labelcolor="white",fontsize=11,framealpha=.85)
plt.savefig("/home/claude/render/map_overview.png",bbox_inches="tight",facecolor=fig.get_facecolor()); plt.close()

# 2) in-game-like perspective (voxel space raycast)
W,Hh=1280,720
sky_top=np.array([0.20,0.13,0.33]); sky_bot=np.array([0.80,0.62,0.78])
fogc=np.array([0.62,0.50,0.72])
frame=np.zeros((Hh,W,3))
tt=np.linspace(0,1,Hh)[:,None]
frame[:]=(sky_top*(1-tt)+sky_bot*tt)[:,None,:]
depth=np.full((Hh,W),np.inf)
bx,bz=bases[0]
cam=np.array([bx+95,bz+95]); camh=BASEH+20; yaw=np.arctan2(-cam[1]*0+(-cam[1]),-cam[0]) # toward center
fov=np.radians(75); horizon=Hh*0.40; scale=W*0.55
ang=yaw+np.linspace(-fov/2,fov/2,W)
dirx,dirz=np.cos(ang),np.sin(ang)
corr=np.cos(ang-yaw)
ybuf=np.full(W,Hh)
cell=SIZE/N
def sampleH(px,pz):
    ix=np.clip(((px+HALF)/cell).astype(int),0,N-1); iz=np.clip(((pz+HALF)/cell).astype(int),0,N-1)
    return H[iz,ix],shaded[iz,ix]
z=2.0
cols=np.arange(W)
while z<1100:
    px=cam[0]+dirx*z; pz=cam[1]+dirz*z
    h,c=sampleH(px,pz)
    dz=z*corr
    sy=((camh-h)/dz*scale+horizon).astype(int)
    sy=np.clip(sy,0,Hh)
    f=1-np.exp(-z/520); c=c*(1-f[...,None] if np.ndim(f) else 1-f)+fogc*f
    for x in np.nonzero(sy<ybuf)[0]:
        frame[sy[x]:ybuf[x],x]=c[x]; depth[sy[x]:ybuf[x],x]=dz[x]
    ybuf=np.minimum(ybuf,sy)
    z+= 1.0 if z<200 else (2.0 if z<500 else 4.0)

def project(wx,wz,wy):
    vx,vz=wx-cam[0],wz-cam[1]
    fwd=vx*np.cos(yaw)+vz*np.sin(yaw); side=-vx*np.sin(yaw)+vz*np.cos(yaw)
    if fwd<5: return None
    a=np.arctan2(side,fwd)
    if abs(a)>fov/2: return None
    sx=int((a/(fov/2)+1)/2*W); sy=(camh-wy)/fwd*scale+horizon
    return sx,sy,fwd
def hat(wx,wz):
    return sampleH(np.array([wx]),np.array([wz]))[0][0]
def draw_rect(cx,top,bot,half,col,d,glow=False):
    x0,x1=max(0,int(cx-half)),min(W,int(cx+half)+1); y0,y1=max(0,int(top)),min(Hh,int(bot)+1)
    if x0>=x1 or y0>=y1: return
    m=depth[y0:y1,x0:x1]>d
    f=1-np.exp(-d/520); cc=np.array(col)*(1-f)+fogc*f
    reg=frame[y0:y1,x0:x1]; reg[m]=cc; depth[y0:y1,x0:x1][m]=d
# shard crystals
r2=np.random.default_rng(7)
for (x,zz) in nodes:
    g=hat(x,zz)
    for k in range(5):
        ox,oz=r2.uniform(-6,6,2); hh=r2.uniform(6,14)
        p0=project(x+ox,zz+oz,g); p1=project(x+ox,zz+oz,g+hh)
        if p0 and p1: draw_rect(p0[0],p1[1],p0[1],max(1,2.2/p0[2]*scale),(0.78,0.40,1.0),p0[2])
# spires
for (x,zz) in spires:
    g=hat(x,zz); hh=45
    p0=project(x,zz,g); p1=project(x,zz,g+hh)
    if p0 and p1 and p0[2]>60: draw_rect(p0[0],p1[1],p0[1],max(1,5/p0[2]*scale),(0.62,0.80,0.92),p0[2])
# forges
for (fx,fz),c in zip(bases,[(0,0.85,1),(1,0.42,0.1)]):
    for (yb,yt,hw,col) in [(BASEH,BASEH+4,20,(0.22,0.22,0.26)),(BASEH+4,BASEH+18,13,c),(BASEH+18,BASEH+30,6,(1,1,1))]:
        p0=project(fx,fz,yb); p1=project(fx,fz,yt)
        if p0 and p1: draw_rect(p0[0],p1[1],p0[1],hw/p0[2]*scale,col,p0[2])
# player hovercraft (foreground, simple shapes)
hx=W//2; hy=int(Hh*0.80)
frame[hy-28:hy+18, hx-120:hx+120]=(0.33,0.35,0.39)
frame[hy-34:hy-26, hx-123:hx+123]=(0,0.85,1)
frame[hy+18:hy+24, hx-110:hx-60]=(0,0.95,1); frame[hy+18:hy+24, hx+60:hx+110]=(0,0.95,1)
frame[hy-60:hy-28, hx-7:hx+7]=(0.12,0.12,0.13)
fig=plt.figure(figsize=(W/100,Hh/100),dpi=100)
ax=fig.add_axes([0,0,1,1]); ax.imshow(np.clip(frame,0,1)); ax.axis("off")
ax.text(W/2,Hh/2,"+",color="white",fontsize=26,ha="center",va="center")
ax.text(18,20,"팀 Tide   샤드 42   선체 300\n[1] 하베스터 10  [2] 드론 15  [3] 포탑 20\n[C] 지휘 모드  [Q] 드론 집결  [Shift] 부스트  [Space] 점프",color="white",fontsize=12,va="top",weight="bold")
ax.text(W-14,Hh-12,"프리뷰 렌더 (인게임 캡처 아님)",color=(1,1,1,0.6),fontsize=10,ha="right",va="bottom")
plt.savefig("/home/claude/render/gameplay_view.png",dpi=100); plt.close()
print("ok")
