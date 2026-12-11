import sys
NAVY='<defs><linearGradient id="navy" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#2d3a6e"/><stop offset="1" stop-color="#121733"/></linearGradient></defs>'
CARDS=[(250,200,520,380,-10,510,390),(250,280,520,380,-4,510,470),(250,370,520,420,0,510,580)]
BASE=['#dccdff','#ffd9ba','#bdeed9']
FRONT='''<path d="M640 370 H720 V560 L680 525 L640 560 Z" fill="#1a73e8"/><rect x="320" y="470" width="260" height="40" rx="20" fill="#1a6b4f"/><rect x="320" y="550" width="380" height="28" rx="14" fill="#7cc4a8"/><rect x="320" y="610" width="320" height="28" rx="14" fill="#7cc4a8"/><rect x="320" y="670" width="350" height="28" rx="14" fill="#7cc4a8"/>'''
def rect(c,extra,dy=0,grow=0):
    x,y,w,h,a,cx,cy=c
    return f'<rect x="{x-grow}" y="{y-grow+dy}" width="{w+2*grow}" height="{h+2*grow}" rx="{70+grow}" {extra} transform="rotate({a} {cx} {cy+dy})"/>'
def art(colors=BASE,stroke=None,sw=0,shadow=False,cards=CARDS):
    out=''
    for i,c in enumerate(cards):
        if shadow and i>0:
            # 흐림 필터 없이 겹쳐 그린 부드러운 그림자 (PNG 변환기에서도 동일)
            for grow,op in ((22,.05),(15,.07),(9,.09),(4,.11)):
                out+=rect(c,f'fill="#1b1440" fill-opacity="{op}"',dy=-12,grow=grow)
        s=f' stroke="{stroke}" stroke-width="{sw}"' if stroke else ''
        out+=rect(c,f'fill="{colors[i]}"{s}')
    return out+FRONT
SPREAD=[(250,160,520,380,-13,510,350),(250,265,520,380,-5.5,510,455),(250,390,520,410,0,510,595)]
VARIANTS=[
 ('현재',art()),
 ('A. 네이비 틈',art(stroke='#1f2750',sw=18)),
 ('B. 흰색 테두리',art(stroke='#ffffff',sw=14)),
 ('C. 그림자',art(shadow=True)),
 ('D. 진한 색 + 그림자',art(colors=['#b39cff','#ffbd85','#bdeed9'],shadow=True)),
 ('E. 간격 넓힘 + 네이비 틈',art(colors=['#c9b4ff','#ffcb9e','#bdeed9'],stroke='#1f2750',sw=16,cards=SPREAD)),
]
def icon(body): return NAVY+'<rect width="1024" height="1024" fill="url(#navy)"/><g transform="translate(512 512) scale(1.05) translate(-510 -495)">'+body+'</g>'
