"""Build a compact original faceted cricket mannequin, in centimetres."""
import math, struct, json
from pathlib import Path
from PIL import Image, ImageDraw

def build(color, file):
    data = bytearray()
    doc = dict(asset={'version':'2.0'}, scene=0, scenes=[dict(nodes=[0])],
               nodes=[dict(mesh=0)], meshes=[dict(primitives=[])],
               materials=[], accessors=[], bufferViews=[])
    for rgb in [color, '082144','eef6ff','ae6847','efbb75','00d4ff','27354a']:
        doc['materials'].append(dict(doubleSided=True,pbrMetallicRoughness=dict(
            baseColorFactor=[v/255 for v in bytes.fromhex(rgb)]+[1],metallicFactor=0,roughnessFactor=.65)))
    def part(x,y,z,a,b,c,m,tilt=0,box=False):
        def point(i,j):
            t=i*math.pi/8
            u=j*math.pi/8
            h,r=(2*j-1,1) if box else (-math.cos(u),math.sin(u))
            dx,dy=a*r*math.cos(t),b*h
            if box:
                dx=a*(1 if math.cos(t+.01)>0 else -1)
            return (x+dx*math.cos(tilt)-dy*math.sin(tilt),y+dx*math.sin(tilt)+dy*math.cos(tilt),z+c*(1 if math.sin(t+.01)>0 else -1) if box else z+c*r*math.sin(t))
        pts=[]
        for i in range(16):
            for j in range(1 if box else 8):
                p,q,r,s=point(i,j),point(i,j+1),point(i+1,j+1),point(i+1,j)
                pts.extend([p,q,r,p,r,s])
        if box:
            for j in [0,1]:
                pts.extend(point(i,j) for i in (0,4,8,0,8,12))
        n=len(doc['accessors'])
        doc['bufferViews'].append(dict(buffer=0,byteOffset=len(data),byteLength=len(pts)*12))
        for p in pts:
            data.extend(struct.pack('<fff',*p))
        doc['accessors'].append(dict(bufferView=n,componentType=5126,count=len(pts),type='VEC3',min=list(map(min,zip(*pts))),max=list(map(max,zip(*pts)))))
        doc['meshes'][0]['primitives'].append(dict(attributes=dict(POSITION=n),material=m))
    part(0,0,0,49,1,49,1)
    part(0,1,0,45,.4,45,5)
    part(0,2,0,44,.5,44,6)
    for s in [-1,1]:
        part(13*s,8,5,7,6,15,2)
        part(13*s,8,8,7.2,2,10,5)
        part(12*s,32,0,8,27,8,1)
        part(11*s,31,8,8,23,5,2)
        for k in [-4,0,4]:
            part(11*s+k,31,12,1.6,20,1.6,6)
        part(10*s,70,0,10,29,11,0,.08*s)
        part(22*s,131,0,8,16,9,0,.21*s)
        part(26*s,117,0,7,6,7,5)
        part(28*s,104,2,5.5,17,6,3,.14*s)
        part(30*s,88,4,6,9,7,2)
    part(0,94,0,19,14,12,1)
    part(0,115,0,18,29,12,0)
    part(0,132,0,23,20,13,0)
    part(0,148,0,10,5,10,5)
    part(0,153,0,7,9,7,3)
    part(0,166,0,10,13,10,3)
    part(0,172,0,12,11,12,1)
    part(0,170,9,12,1,9,1)
    for h in [157,161,165]:
        part(0,h,11,12,.65,3,6)
    for s in [-1,1]:
        part(s*10,162,9,.8,8,1,6)
    part(31,79,6,2,19,2,1)
    part(31,34,6,5,30,2,4,box=True)
    part(31,53,8,4,8,.4,1,box=True)
    part(31,51,9,3,1,.4,5,box=True)
    doc['buffers']=[dict(byteLength=len(data))]
    raw=json.dumps(doc).encode()
    raw+=b' '*(-len(raw)%4)
    file.parent.mkdir(parents=True,exist_ok=True)
    file.write_bytes(struct.pack('<4s4I',b'glTF',2,28+len(raw)+len(data),len(raw),0x4e4f534a)+raw+struct.pack('<II',len(data),0x004e4942)+data)

if __name__=='__main__':
    for name,color in [('blue','185ee5'),('green','007955'),('gold','e89714')]:
        build(color,Path('assets/models/generic')/(name+'.glb'))
    icon=Image.new('RGB',(512,512),'#080d1a')
    d=ImageDraw.Draw(icon)
    d.arc((58,58,454,454),120,385,'#00d4ff',25)
    for i in range(3):
        d.rounded_rectangle((147+i*77,253-i*51,199+i*77,350),14,'#00d4ff')
    d.ellipse((340,316,431,407),fill='#a3ff12')
    d.arc((306,304,395,400),-60,65,'#080d1a',6)
    for f in Path('android/app/src/main/res').glob('mipmap-*/ic_launcher.png'):
        icon.resize(Image.open(f).size,Image.Resampling.LANCZOS).save(f)
