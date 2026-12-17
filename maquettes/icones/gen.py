import math
SQ = 'M512 32C860 32 992 164 992 512S860 992 512 992 32 860 32 512 164 32 512 32Z'
def svg(body): return f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1024 1024" width="1024" height="1024"><clipPath id="s"><path d="{SQ}"/></clipPath><g clip-path="url(#s)">{body}</g></svg>'
def hexa(r, turn, color):
    pts=[]
    for k in range(6):
        a=turn+k*math.pi/3+math.sin(k*2.1+r)*.17; d=r*(1+math.sin(k*3.3+r*.01)*.11)
        pts.append((512+math.cos(a)*d, 512+math.sin(a)*d*.94))
    mid=lambda a,b:((a[0]+b[0])/2,(a[1]+b[1])/2)
    s=mid(pts[5],pts[0]); out=f'M{s[0]:.0f} {s[1]:.0f}'
    for k in range(6):
        p=pts[k]; n=mid(p,pts[(k+1)%6]); e=mid(mid(pts[k-1],p),p); q=mid(p,n)
        out+=f'L{e[0]:.0f} {e[1]:.0f}Q{p[0]:.0f} {p[1]:.0f} {q[0]:.0f} {q[1]:.0f}L{n[0]:.0f} {n[1]:.0f}'
    return f'<path d="{out}Z" fill="{color}"/>'
# A : la créature m, un « m » de guingois qui regarde
A = ('<rect width="1024" height="1024" fill="#2f6258"/>' + hexa(520,.3,'#387064') + hexa(390,.9,'#427f71') +
  '<path d="M178 806 L232 330 C244 236 372 214 436 300 L500 386 L566 268 C640 170 806 196 818 326 L858 806 L700 822 L676 470 L566 640 L452 646 L360 482 L338 818 Z" fill="#f59e0b"/>'
  '<ellipse cx="322" cy="300" rx="112" ry="124" fill="#fff"/><ellipse cx="684" cy="262" rx="132" ry="146" fill="#fff"/>'
  '<circle cx="352" cy="322" r="44" fill="#14231c"/><circle cx="652" cy="290" r="52" fill="#14231c"/>')
# B : la lame, avant en pixels et après en courbes
face_px=''.join(f'<rect x="{200+c*78}" y="{230+r*78}" width="80" height="80" fill="#d9d2c3"/>' for r,row in enumerate(['..####..','.######.','########','########','########','.######.','..####..']) for c,v in enumerate(row) if v=='#')
B = ('<rect width="1024" height="1024" fill="#26262b"/><g>'+face_px+'<rect x="356" y="464" width="80" height="80" fill="#26262b"/></g>'
  '<clipPath id="d"><path d="M604 0H1024V1024H420Z"/></clipPath><g clip-path="url(#d)"><rect width="1024" height="1024" fill="#8b5fd6"/>'
  '<path d="M224 540C206 300 370 196 540 212C740 230 846 372 810 560C780 724 648 800 500 782C340 764 236 696 224 540Z" fill="#f0a58c"/>'
  '<ellipse cx="654" cy="440" rx="98" ry="112" fill="#fff"/><circle cx="640" cy="458" r="40" fill="#14231c"/><path d="M520 652Q640 724 740 620" fill="none" stroke="#14231c" stroke-width="34" stroke-linecap="round"/></g>'
  '<path d="M590 0H624L440 1024H406Z" fill="#fff"/>')
# C : le tourbillon, des formes emboîtées autour d'un seul pixel
C = ''.join(hexa(r, t, c) for r,t,c in [(760,0,'#1d3a44'),(560,.35,'#2a5560'),(420,.75,'#3c7a78'),(300,1.2,'#68a78f'),(196,1.7,'#c8e06a')])
C = '<rect width="1024" height="1024" fill="#14262e"/>'+C+'<rect x="440" y="440" width="144" height="144" rx="14" fill="#f59e0b" transform="rotate(14 512 512)"/>'
for n,b in (('a-creature',A),('b-lame',B),('c-tourbillon',C)): open(n+'.svg','w').write(svg(b))
