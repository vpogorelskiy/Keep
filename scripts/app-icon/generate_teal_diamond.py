"""Teal diamond app-icon concepts (KEEP-025 brainstorm, for the alternative name "Teal"), light and dark.

Run from the repo root:  python3 -I scripts/app-icon/generate_teal_diamond.py
Writes teal-<A..E>-<light|dark>.svg into design/app-icon/concepts/teal-diamond/.
"""
import math
import os
S=1024; CX,CY=512,512
def rpoly(pts,r):
    # rounded convex polygon (clockwise), arcs at corners
    n=len(pts); d=''
    for i in range(n):
        p0,p1,p2=pts[i-1],pts[i],pts[(i+1)%n]
        v1=(p0[0]-p1[0],p0[1]-p1[1]); v2=(p2[0]-p1[0],p2[1]-p1[1])
        l1,l2=math.hypot(*v1),math.hypot(*v2)
        ang=math.acos((v1[0]*v2[0]+v1[1]*v2[1])/(l1*l2)); t=r/math.tan(ang/2)
        a=(p1[0]+v1[0]/l1*t,p1[1]+v1[1]/l1*t); b=(p1[0]+v2[0]/l2*t,p1[1]+v2[1]/l2*t)
        d+=('M' if i==0 else 'L')+f'{a[0]:.1f} {a[1]:.1f}A{r} {r} 0 0 1 {b[0]:.1f} {b[1]:.1f}'
    return d+'Z'
def diamond(w,h,cx=CX,cy=CY): return [(cx,cy-h/2),(cx+w/2,cy),(cx,cy+h/2),(cx-w/2,cy)]
MODES={
 'light':dict(bg='<rect width="1024" height="1024" fill="url(#bgL)"/>',
   defs='<linearGradient id="bgL" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#FFFFFF"/><stop offset="1" stop-color="#EEF4F3"/></linearGradient>',
   f=['#6FE6D2','#3FD3BE','#25BBA7','#15A08F'], rim=0.6, shadow=0.18, deep='#0F766E', light='#99F6E4'),
 'dark':dict(bg='<rect width="1024" height="1024" fill="url(#bgD)"/>',
   defs='<radialGradient id="bgD" cx="0.5" cy="0.35" r="0.8"><stop offset="0" stop-color="#0E2523"/><stop offset="1" stop-color="#050A0A"/></radialGradient>',
   f=['#6FE6D2','#3FD3BE','#25BBA7','#16998A'], rim=0.45, shadow=0, deep='#0D9488', light='#99F6E4'),
}
W,H,R=590,720,70
D=rpoly(diamond(W,H),R)
def common_defs(m):
    return (m['defs']+
     f'<clipPath id="dc"><path d="{D}"/></clipPath>'
     f'<linearGradient id="rim" x1="0.2" y1="0" x2="0.8" y2="1"><stop offset="0" stop-color="#fff" stop-opacity="{m["rim"]}"/><stop offset="0.45" stop-color="#fff" stop-opacity="0.08"/><stop offset="1" stop-color="#fff" stop-opacity="{m["rim"]*0.5}"/></linearGradient>'
     f'<filter id="blur" x="-50%" y="-50%" width="200%" height="200%"><feGaussianBlur stdDeviation="28"/></filter>')
def shadow(m,d=D):
    return f'<path d="{d}" transform="translate(0 34)" fill="{m["deep"]}" opacity="{m["shadow"]}" filter="url(#blur)"/>' if m['shadow'] else ''
def rim(d=D,w=10): return f'<path d="{d}" fill="none" stroke="url(#rim)" stroke-width="{w}"/>'
def tile(body,m,extra=''):
    return f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1024 1024" width="1024" height="1024"><defs>{common_defs(m)}{extra}</defs>{m["bg"]}{body}</svg>'

def A(m):  # four soft facets meeting at a raised table point
    f=m['f']; c=(CX,CY-40); t,r,b,l=diamond(W+200,H+200)
    tri=lambda p,q,col: f'<path d="M{c[0]} {c[1]}L{p[0]} {p[1]}L{q[0]} {q[1]}Z" fill="{col}"/>'
    body=(shadow(m)+f'<g clip-path="url(#dc)">'+tri(l,t,f[0])+tri(t,r,f[1])+tri(l,b,f[2])+tri(r,b,f[3])
          +f'<path d="{D}" fill="url(#sheen)"/></g>'+rim(D))
    ex='<linearGradient id="sheen" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#fff" stop-opacity="0.10"/><stop offset="1" stop-color="#000" stop-opacity="0.06"/></linearGradient>'
    return tile(body,m,ex)
def B(m):  # one glass slab with a frosted inner table
    inner=rpoly(diamond(W*0.5,H*0.5,CX,CY-18),R*0.6)
    ex=(f'<linearGradient id="slab" x1="0.3" y1="0" x2="0.7" y2="1"><stop offset="0" stop-color="{m["f"][0]}"/><stop offset="0.55" stop-color="{m["f"][2]}"/><stop offset="1" stop-color="{m["deep"]}"/></linearGradient>'
        f'<linearGradient id="tbl" x1="0.3" y1="0" x2="0.7" y2="1"><stop offset="0" stop-color="#fff" stop-opacity="0.42"/><stop offset="1" stop-color="#fff" stop-opacity="0.10"/></linearGradient>')
    body=shadow(m)+f'<path d="{D}" fill="url(#slab)" fill-opacity="0.94"/><path d="{inner}" fill="url(#tbl)"/>'+rim(inner,6)+rim(D)
    return tile(body,m,ex)
def C(m):  # crown + pavilion: two layers with a soft gap
    g=26; yb=CY-90  # girdle line, above centre
    top=diamond(W,H); 
    crown=rpoly([(CX,CY-H/2),(CX+ (W/2)*(1-(CY-yb)/(H/2)) ,yb-g/2),(CX-(W/2)*(1-(CY-yb)/(H/2)),yb-g/2)],R*0.8)
    # compute girdle half-width at yb
    hw=(W/2)*(1-(CY-yb)/(H/2))
    crown=rpoly([(CX,CY-H/2),(CX+hw,yb-g/2),(CX-hw,yb-g/2)],R*0.8)
    pav=rpoly([(CX-hw,yb+g/2),(CX+hw,yb+g/2),(CX+W/2,CY),(CX,CY+H/2),(CX-W/2,CY)],R)
    # the pavilion needs clockwise: (left girdle)->(right girdle)->right corner->bottom->left corner
    ex=(f'<linearGradient id="cr" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="{m["light"]}"/><stop offset="1" stop-color="{m["f"][1]}"/></linearGradient>'
        f'<linearGradient id="pv" x1="0.3" y1="0" x2="0.7" y2="1"><stop offset="0" stop-color="{m["f"][1]}"/><stop offset="1" stop-color="{m["deep"]}"/></linearGradient>')
    body=shadow(m)+f'<path d="{pav}" fill="url(#pv)"/><path d="{crown}" fill="url(#cr)"/>'+rim(crown,6)+rim(pav,8)
    return tile(body,m,ex)
def Dd(m):  # two translucent glass panes overlapping
    p1=rpoly(diamond(W*0.82,H*0.9,CX-70,CY+10),R); p2=rpoly(diamond(W*0.82,H*0.9,CX+70,CY-10),R)
    ex=(f'<linearGradient id="g1" x1="0.3" y1="0" x2="0.7" y2="1"><stop offset="0" stop-color="{m["f"][1]}"/><stop offset="1" stop-color="{m["deep"]}"/></linearGradient>'
        f'<linearGradient id="g2" x1="0.3" y1="0" x2="0.7" y2="1"><stop offset="0" stop-color="{m["light"]}"/><stop offset="1" stop-color="{m["f"][1]}"/></linearGradient>')
    body=(shadow(m,p1)+f'<path d="{p1}" fill="url(#g1)"/><path d="{p2}" fill="url(#g2)" fill-opacity="0.62"/>'+rim(p1,8)+rim(p2,8))
    return tile(body,m,ex)
def E(m):
    f=m['f']; t,r,b,l=diamond(W+200,H+200)
    ex=(f'<linearGradient id="eL" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="{f[0]}"/><stop offset="1" stop-color="{f[2]}"/></linearGradient>'
        f'<linearGradient id="eR" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="{f[1]}"/><stop offset="1" stop-color="{f[3]}"/></linearGradient>')
    body=(shadow(m)+'<g clip-path="url(#dc)">'+f'<rect x="0" y="0" width="{CX}" height="1024" fill="url(#eL)"/><rect x="{CX}" y="0" width="{CX}" height="1024" fill="url(#eR)"/></g>'
          +f'<path d="M{CX} {CY-H/2+24}V{CY+H/2-24}" stroke="#fff" stroke-opacity="0.22" stroke-width="3"/>'+rim(D))
    return tile(body,m,ex)
OUT=os.path.join(os.path.dirname(os.path.abspath(__file__)),'..','..','design','app-icon','concepts','teal-diamond')
for k,fn in dict(A=A,B=B,C=C,D=Dd,E=E).items():
    for mode,m in MODES.items():
        open(os.path.join(OUT,f'teal-{k}-{mode}.svg'),'w').write(fn(m))
