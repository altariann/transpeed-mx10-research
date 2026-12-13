import math
from PIL import Image, ImageDraw
ACC=(226,33,86)
SS=4
def mascot(phase, run=True, kick=0.0):
    """Original 'TV box' character. phase in [0,1) for gait. returns RGBA ~ 90x90"""
    w,h=90*SS,96*SS; im=Image.new('RGBA',(w,h),(0,0,0,0)); d=ImageDraw.Draw(im)
    s=SS; bob=(math.sin(phase*4*math.pi)*2 if run else math.sin(phase*2*math.pi)*1.2)
    bx,by=18*s,(22+bob)*s; bw,bh=46*s,34*s
    # legs
    hipL=(bx+14*s,by+bh); hipR=(bx+bw-14*s,by+bh)
    def leg(hip,a):
        kx=hip[0]+math.sin(a)*10*s; ky=hip[1]+12*s
        fx=hip[0]+math.sin(a)*16*s; fy=hip[1]+(22-max(0,math.cos(a))*4)*s
        d.line([hip,(kx,ky),(fx,fy)],fill=(235,235,240,255),width=5*s,joint='curve')
        d.ellipse((fx-5*s,fy-3*s,fx+6*s,fy+3*s),fill=ACC+(255,))
    if run:
        a=phase*2*math.pi; leg(hipL,a); leg(hipR,a+math.pi)
    else:
        leg(hipL,-0.15); leg(hipR,0.15+kick*1.1)
    # arms
    a=phase*2*math.pi if run else 0
    for sh,sgn in ((bx,-1),(bx+bw,1)):
        sw=math.sin(a+(0 if sgn<0 else math.pi))*0.6 if run else 0.5
        ex=sh+sgn*10*s; ey=by+12*s+math.cos(sw)*6*s
        d.line([(sh,by+10*s),(ex,ey+sw*8*s)],fill=(235,235,240,255),width=4*s)
    # antenna
    d.line([(bx+bw*0.62,by),(bx+bw*0.62+8*s,by-12*s)],fill=(200,200,210,255),width=3*s)
    d.ellipse((bx+bw*0.62+5*s,by-16*s,bx+bw*0.62+12*s,by-9*s),fill=ACC+(255,))
    # body
    d.rounded_rectangle((bx,by,bx+bw,by+bh),radius=9*s,fill=(245,245,248,255))
    d.rounded_rectangle((bx+4*s,by+4*s,bx+bw-4*s,by+bh-12*s),radius=6*s,fill=(28,28,34,255))
    # eyes (blink-ish happy)
    for ex in (bx+15*s,bx+bw-15*s):
        d.arc((ex-5*s,by+9*s,ex+5*s,by+19*s),200,340,fill=(255,255,255,255),width=3*s)
    # LED strip
    d.rounded_rectangle((bx+12*s,by+bh-7*s,bx+bw-12*s,by+bh-4*s),radius=2*s,fill=ACC+(255,))
    return im.resize((w//SS,h//SS),Image.LANCZOS)
def ball(rot,r=9):
    S=SS; R=r*S; im=Image.new('RGBA',(2*R+4,2*R+4),(0,0,0,0)); d=ImageDraw.Draw(im)
    c=R+2; d.ellipse((2,2,2*R+2,2*R+2),fill=(250,250,250,255),outline=(40,40,40,255),width=S)
    def pent(cx,cy,rr,a0):
        return [(cx+rr*math.cos(a0+k*2*math.pi/5),cy+rr*math.sin(a0+k*2*math.pi/5)) for k in range(5)]
    d.polygon(pent(c,c,R*0.32,rot),fill=(30,30,30,255))
    for k in range(5):
        a=rot+k*2*math.pi/5+math.pi/5
        px,py=c+math.cos(a)*R*0.85,c+math.sin(a)*R*0.85
        d.polygon(pent(px,py,R*0.22,a),fill=(30,30,30,255))
    m=Image.new('L',im.size,0); ImageDraw.Draw(m).ellipse((2,2,2*R+2,2*R+2),fill=255)
    im.putalpha(Image.composite(im.getchannel('A'),Image.new('L',im.size,0),m))
    return im.resize((im.width//S,im.height//S),Image.LANCZOS)
