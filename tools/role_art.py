# Draws Lens Plates' own role symbols (our art, Blizzard-like shading) and writes them to
# LensPlates/Media as 128px TGAs. Run: python3 tools/role_art.py   (needs Pillow)
from PIL import Image, ImageDraw, ImageFilter, ImageChops
import math
N=512
def blank(): return Image.new('L',(N,N),0)
def grad(top,bot,mask,angle=0):
    g=Image.new('RGB',(N,N));d=ImageDraw.Draw(g)
    for y in range(N):
        t=y/(N-1);d.line((0,y,N,y),fill=tuple(int(top[i]+(bot[i]-top[i])*t) for i in range(3)))
    if angle: g=g.rotate(angle,resample=Image.BICUBIC)
    out=g.convert('RGBA');out.putalpha(mask);return out
def bevel(img,mask,d=10,blur=10,hi=0.55,sh=0.55):
    b=mask.filter(ImageFilter.GaussianBlur(blur))
    a=ImageChops.offset(b,d,d);c=ImageChops.offset(b,-d,-d)
    light=ImageChops.subtract(b,a)  # lit on top-left edges
    dark=ImageChops.subtract(b,c)
    light=ImageChops.multiply(light,mask);dark=ImageChops.multiply(dark,mask)
    w=Image.new('RGBA',(N,N),(255,255,240,0));w.putalpha(light.point(lambda v:int(min(255,v*hi*2))))
    k=Image.new('RGBA',(N,N),(0,0,0,0));k.putalpha(dark.point(lambda v:int(min(255,v*sh*2))))
    img.alpha_composite(w);img.alpha_composite(k);return img
def outline(mask,px,color=(10,8,6)):
    m=mask.filter(ImageFilter.MaxFilter(px*2+1)).filter(ImageFilter.GaussianBlur(1.5))
    o=Image.new('RGBA',(N,N),color+(0,));o.putalpha(m);return o
def compose(layers,mask,ol=14):
    out=Image.new('RGBA',(N,N),(0,0,0,0));out.alpha_composite(outline(mask,ol))
    for l in layers: out.alpha_composite(l)
    return out

def cross(top=(250,250,215),bot=(190,215,120)):
    m=blank();d=ImageDraw.Draw(m);w=120;L=380;c=N//2
    d.rounded_rectangle((c-w//2,c-L//2,c+w//2,c+L//2),18,fill=255)
    d.rounded_rectangle((c-L//2,c-w//2,c+L//2,c+w//2),18,fill=255)
    body=bevel(grad(top,bot,m),m,d=12,blur=12)
    return compose([body],m)
def shield(rim_top=(235,238,245),rim_bot=(120,125,140),in_top=(70,95,170),in_bot=(25,35,80)):
    def shape(s):
        m=blank();d=ImageDraw.Draw(m);c=N//2
        w=360*s;top=c-200*s;mid=c+20*s;bot=c+215*s
        pts=[(c-w/2,top+20*s),(c,top-10*s),(c+w/2,top+20*s),(c+w/2,mid-40*s),(c+w/2*0.75,mid+70*s),(c,bot),(c-w/2*0.75,mid+70*s),(c-w/2,mid-40*s)]
        # smooth via supersampled polygon + blur threshold
        d.polygon([(x,y+10) for x,y in pts],fill=255);return m.filter(ImageFilter.GaussianBlur(6)).point(lambda v:255 if v>128 else 0).filter(ImageFilter.GaussianBlur(1))
    outer=shape(1.0);inner=shape(0.74)
    rim=bevel(grad(rim_top,rim_bot,outer),outer,d=12,blur=12)
    face=grad(in_top,in_bot,inner)
    # left half lighter for a centre ridge
    half=blank();ImageDraw.Draw(half).rectangle((0,0,N//2,N),fill=255);half=ImageChops.multiply(half,inner)
    lh=Image.new('RGBA',(N,N),(255,255,255,0));lh.putalpha(half.point(lambda v:int(v*0.18)))
    face.alpha_composite(lh);face=bevel(face,inner,d=-10,blur=10,hi=0.4,sh=0.6)
    return compose([rim,face],outer)
def sword():
    m=blank();d=ImageDraw.Draw(m);c=N//2
    # horizontal sword pointing right, then rotate 45 (up-right)
    blade=blank();ImageDraw.Draw(blade).polygon([(c-70,c-30),(c+190,c-30),(c+245,c),(c+190,c+30),(c-70,c+30)],fill=255)
    guard=blank();ImageDraw.Draw(guard).rounded_rectangle((c-100,c-95,c-62,c+95),14,fill=255)
    grip=blank();ImageDraw.Draw(grip).rectangle((c-190,c-20,c-100,c+20),fill=255)
    pom=blank();ImageDraw.Draw(pom).ellipse((c-245,c-36,c-180,c+36),fill=255)
    hilt=ImageChops.lighter(ImageChops.lighter(guard,grip),pom)
    rot=lambda im:im.rotate(45,resample=Image.BICUBIC)
    blade,guard,grip,pom,hilt=map(rot,(blade,guard,grip,pom,hilt))
    allm=ImageChops.lighter(blade,hilt)
    b=bevel(grad((245,248,255),(130,140,160),blade,angle=45),blade,d=10,blur=8,hi=0.6,sh=0.6)
    # fuller line down the blade
    g=bevel(grad((255,220,120),(150,95,30),ImageChops.lighter(guard,pom)),ImageChops.lighter(guard,pom),d=8,blur=8)
    gr=grad((110,60,35),(60,30,15),grip)
    return compose([b,gr,g],allm)
ART={'HEALER':cross(),'TANK':shield(),'DAMAGER':sword()}
def flat(img,top,bot):
    # Same shape and outline, one role colour: the "Symbol only" look.
    a=img.split()[3]
    core=ImageChops.multiply(img.convert('L').point(lambda v:255 if v>40 else 0),a)
    out=Image.new('RGBA',(N,N),(10,8,6,0));out.putalpha(a);out.alpha_composite(grad(top,bot,core));return out
FLAT={'HEALER':cross((90,235,110),(40,180,60)),
      'TANK':shield((140,190,255),(70,120,220),(110,165,255),(60,110,215)),
      'DAMAGER':flat(ART['DAMAGER'],(255,110,95),(200,40,35))}
NAMES={'HEALER':'Healer','TANK':'Tank','DAMAGER':'Damager'}
if __name__=='__main__':
    import os
    media=os.path.join(os.path.dirname(os.path.abspath(__file__)),'..','LensPlates','Media')
    for role,name in NAMES.items():
        ART[role].resize((128,128),Image.LANCZOS).save(os.path.join(media,'Role'+name+'.tga'))
        FLAT[role].resize((128,128),Image.LANCZOS).save(os.path.join(media,'Role'+name+'Flat.tga'))
    print('written to',os.path.normpath(media))
