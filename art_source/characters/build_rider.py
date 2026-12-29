"""Original Sakura Post courier, age 24.
Blender 4.3.2; run: blender -b --python build_rider.py -- /output/directory
All mesh geometry and palette created here. No downloaded art, character likeness,
textures or third party models. Godot coordinates (x right, y up, z front) converted
to Blender (x, -z, y) and exported Y up. Seat pivot (0,0,0).
"""
import bpy, math, sys, os, json, random
from mathutils import Vector
from math import sin, cos, pi, exp, sqrt
from collections import defaultdict
OUT = sys.argv[sys.argv.index('--')+1] if '--' in sys.argv else '.'
os.makedirs(OUT,exist_ok=True)
random.seed(24)
bpy.ops.object.select_all(action='SELECT'); bpy.ops.object.delete(use_global=False)
for m in list(bpy.data.materials): bpy.data.materials.remove(m)
scene=bpy.context.scene
def b(v): return (v[0],-v[2],v[1])
def gv(v): return Vector(v)
def linear(x): return x/12.92 if x<=.04045 else ((x+.055)/1.055)**2.4
def col(h):
    h=h.lstrip('#'); raw=[int(h[i:i+2],16)/255 for i in (0,2,4)]
    return tuple(linear(x) for x in raw)+(1.0,)
def mat(name,h,rough=.7,metal=0):
    m=bpy.data.materials.new(name); m.diffuse_color=col(h);m.use_nodes=True
    p=m.node_tree.nodes.get('Principled BSDF');p.inputs['Base Color'].default_value=col(h);p.inputs['Roughness'].default_value=rough;p.inputs['Metallic'].default_value=metal
    return m
M={
 'skin':mat('Warm porcelain skin','F4BA9F',.72),
 'lip':mat('Peach lip','DB8778',.68),
 'soft':mat('Warm facial details','BB6A5D',.75),
 'lash':mat('Deep cocoa lashes','34242A',.65),
 'white':mat('Ivory sclera','FFF4EA',.37),
 'iris':mat('Sea-glass iris','5EAA99',.37),
 'irisrim':mat('Dark teal iris border','29595A',.38),
 'irislight':mat('Amber iris flecks','B7C87B',.36),
 'pupil':mat('Pupil','182B31',.38),
 'glint':mat('Eye highlights','FFFFFF',.32),
 'hair':mat('Chestnut espresso hair','61373D',.47),
 'hairlight':mat('Warm chestnut hair','75474D',.48),
 'hairdark':mat('Deep auburn hair','482B35',.5),
 'jacket':mat('Porcelain courier twill','F4DFBA',.84),
 'jacketshadow':mat('Sand twill seams','C0A985',.78),
 'teal':mat('Petrol tailored trousers','285D63',.83),
 'teallight':mat('Teal textile accent','568E89',.8),
 'dark':mat('Ink knit and rubber','26353D',.84),
 'coral':mat('Persimmon courier accent','D76856',.68),
 'corallight':mat('Peach leather highlight','EF9A70',.64),
 'metal':mat('Brushed brass fittings','D4AD69',.38,.43),
 'sole':mat('Boot sole','51454B',.9),
 'helmet':mat('Sage enamel helmet','B1D2BF',.39),
 'ivory':mat('Helmet ivory panels','FFF1D9',.4),
 'logo':mat('Envelope logo cream','FFF7E6',.72),
 }
ROOT=bpy.data.objects.new('Sakura_Rider',None);scene.collection.objects.link(ROOT);ROOT.empty_display_size=.10
def empty(name,p,parent=ROOT):
    o=bpy.data.objects.new(name,None);scene.collection.objects.link(o);o.parent=parent;o.location=b(p)
    return o
# Geometry stored in global/model coordinates, converted to parent's local
# coordinates (head/ponytail pivots), preserving exact rest pose.
P_HEAD=empty('HeadPivot',(0,.492,.033))
P_HAIR=empty('PonytailPivot',(0,.606,-.062),P_HEAD)
# P_HAIR location relative to head
P_HAIR.location=b((0,.606-.492,-.062-.033))
bpy.context.view_layer.update()
def mesh(name,verts,faces,material,parent=ROOT,smooth=True,colors=None):
    inv=parent.matrix_world.inverted()
    vv=[tuple(inv @ Vector(b(v))) for v in verts]
    d=bpy.data.meshes.new(name);d.from_pydata(vv,[],faces);d.update()
    o=bpy.data.objects.new(name,d);scene.collection.objects.link(o);o.parent=parent
    o.data.materials.append(M[material] if isinstance(material,str) else material)
    if smooth:
        for f in d.polygons:f.use_smooth=True
    if colors:
        a=d.color_attributes.new(name='Tint',type='FLOAT_COLOR',domain='POINT')
        for i,c in enumerate(colors):a.data[i].color=c
    return o
def ell(name,p,s,ma,parent=ROOT,seg=18,rings=10):
    seg=max(10,round(seg*.72));rings=max(5,round(rings*.68))
    verts=[(p[0],p[1]-s[1],p[2])]
    for j in range(1,rings):
        phi=-pi/2+pi*j/rings
        for i in range(seg):
            t=2*pi*i/seg
            verts.append((p[0]+s[0]*cos(phi)*cos(t),p[1]+s[1]*sin(phi),p[2]+s[2]*cos(phi)*sin(t)))
    top=len(verts);verts.append((p[0],p[1]+s[1],p[2]))
    faces=[]
    for i in range(seg):faces.append((0,1+(i+1)%seg,1+i))
    for j in range(rings-2):
        for i in range(seg):
            a=1+j*seg+i;c=1+j*seg+(i+1)%seg;faces.append((a,c,c+seg,a+seg))
    for i in range(seg):faces.append((top,1+(rings-2)*seg+i,1+(rings-2)*seg+(i+1)%seg))
    return mesh(name,verts,faces,ma,parent)
def interpolate(keys,t):
    # Catmull-Rom interpolation with endpoint clamp; avoids visible ring edges
    if t<=keys[0][0]:return keys[0][1:]
    if t>=keys[-1][0]:return keys[-1][1:]
    i=next(j for j in range(len(keys)-1) if keys[j][0]<=t<=keys[j+1][0])
    a=keys[max(0,i-1)];bb=keys[i];c=keys[i+1];d=keys[min(len(keys)-1,i+2)]
    u=(t-bb[0])/(c[0]-bb[0])
    return tuple(.5*((2*bb[n])+(-a[n]+c[n])*u+(2*a[n]-5*bb[n]+4*c[n]-d[n])*u*u+(-a[n]+3*bb[n]-3*c[n]+d[n])*u*u*u) for n in range(1,len(bb)))
def loft(name,keys,ma,parent=ROOT,n=36,steps=20,asym=None):
    # profiles: y, half-width, half-depth, center-z
    n=max(14,round(n*.75));steps=max(5,round(steps*.7))
    v=[];faces=[]
    for j in range(steps+1):
        y=keys[0][0]+(keys[-1][0]-keys[0][0])*j/steps
        w,d,c=interpolate(keys,y)
        for i in range(n):
            t=2*pi*i/n;x=w*sin(t);z=c+d*cos(t)
            if asym:z=asym(x,y,t,z)
            v.append((x,y,z))
    for j in range(steps):
        for i in range(n):a=j*n+i;bb=j*n+(i+1)%n;faces.append((a,a+n,bb+n,bb))
    faces += [tuple(reversed(range(n))),tuple(steps*n+i for i in range(n))]
    return mesh(name,v,faces,ma,parent)
def path_interp(points,steps):
    pts=[gv(p) for p in points];out=[]
    for j in range(steps+1):
        t=(len(pts)-1)*j/steps;i=min(len(pts)-2,int(t));u=t-i
        a=pts[max(0,i-1)];bb=pts[i];c=pts[i+1];d=pts[min(len(pts)-1,i+2)]
        out.append(.5*(2*bb+(-a+c)*u+(2*a-5*bb+4*c-d)*u*u+(-a+3*bb-3*c+d)*u*u*u))
    return out
def tube(name,points,radii,ma,parent=ROOT,sides=12,steps=16,flat=1,ref=(0,0,1)):
    sides=max(6,round(sides*.72));steps=max(5,round(steps*.68))
    centers=path_interp(points,steps);v=[];f=[]
    rkeys=[(i/(len(radii)-1), float(r) if not isinstance(r,(list,tuple)) else r[0], (float(r)*flat if not isinstance(r,(list,tuple)) else r[1])) for i,r in enumerate(radii)]
    for j,p in enumerate(centers):
        t=(centers[min(steps,j+1)]-centers[max(0,j-1)]).normalized()
        u=t.cross(gv(ref)).normalized()
        if u.length<.2:u=t.cross(gv((1,0,0))).normalized()
        w=t.cross(u).normalized()
        ra,rb=interpolate(rkeys,j/steps);ra=max(.00008,ra);rb=max(.00008,rb)
        for i in range(sides):
            th=2*pi*i/sides;v.append(tuple(p+u*(ra*cos(th))+w*(rb*sin(th))))
    for j in range(steps):
        for i in range(sides):a=j*sides+i;bb=j*sides+(i+1)%sides;f.append((a,bb,bb+sides,a+sides))
    f += [tuple(reversed(range(sides))),tuple(steps*sides+i for i in range(sides))]
    return mesh(name,v,f,ma,parent)
def line(name,points,r,ma,parent=ROOT,steps=None):
    return tube(name,points,[r,r],ma,parent,sides=6,steps=steps or max(5,len(points)*3))
def bevelbox(name,p,s,ma,parent=ROOT,bevel=.006,rot=0):
    bpy.ops.mesh.primitive_cube_add(size=1,location=b(p));o=bpy.context.object;o.name=name;o.dimensions=(s[0],s[2],s[1])
    o.rotation_euler[1]=rot
    bpy.ops.object.transform_apply(location=False,rotation=False,scale=True)
    mod=o.modifiers.new('Rounded tailored edges','BEVEL');mod.width=bevel;mod.segments=2
    bpy.ops.object.modifier_apply(modifier=mod.name)
    for f in o.data.polygons:f.use_smooth=True
    mo=o.modifiers.new('Normal weighting','WEIGHTED_NORMAL');bpy.ops.object.modifier_apply(modifier=mo.name)
    o.data.materials.append(M[ma]);world=o.matrix_world.copy();o.parent=parent;o.matrix_world=world
    return o
def ribbon(name,path,width,ma,parent=ROOT,front=True,steps=16):
    """Flat tailored strap on a curved garment."""
    pp=path_interp(path,steps);v=[];f=[]
    for j,p in enumerate(pp):
        t=(pp[min(steps,j+1)]-pp[max(0,j-1)]).normalized();q=t.cross(gv((0,0,1))).normalized()*width*.5
        for w in (-1,1):v.append(tuple(p+q*w))
    for j in range(steps):f.append((j*2,j*2+1,j*2+3,j*2+2))
    o=mesh(name,v,f,ma,parent)
    # physical leather thickness, rather than single-sided plane
    m=o.modifiers.new('Leather thickness','SOLIDIFY');m.thickness=.003
    bpy.context.view_layer.objects.active=o;o.select_set(True);bpy.ops.object.modifier_apply(modifier=m.name);o.select_set(False)
    return o
# Body: shaped tailored garment, not primitive limbs or uncovered anatomy.
loft('Tailored jacket',[(.072,.119,.082,-.003),(.095,.118,.079,.001),(.126,.109,.073,.007),(.205,.104,.073,.015),(.29,.125,.086,.021),(.365,.148,.075,.025),(.404,.14,.066,.030),(.444,.068,.046,.034),(.461,.047,.039,.036)],'jacket',steps=26,n=42)
loft('Trouser seat',[( -.055,.105,.079,.014),(-.025,.139,.091,.005),(.03,.142,.096,.005),(.064,.121,.079,.004),(.086,.111,.073,.005)],'teal',n=30,steps=10)
# Hem and knit collar, front inset zipper panel
loft('Jacket hem',[(.067,.120,.083,-.003),(.078,.120,.083,0),(.089,.119,.081,.001)],'jacketshadow',n=36,steps=4)
loft('Knit collar',[(.459,.050,.042,.034),(.472,.05,.041,.035),(.488,.046,.038,.035)],'dark',n=26,steps=6)
loft('Neck',[(.461,.034,.033,.034),(.491,.032,.033,.033),(.534,.038,.038,.034)],'skin',n=28,steps=8)
line('Central zipper seam',[(0,.085,.085),(0,.13,.084),(0,.26,.101),(0,.36,.101),(0,.448,.079)],.0022,'dark')
for zz in [-1,1]:
    # diagonal lapel from knit collar to shoulder and inner line down
    ribbon('Lapel '+str(zz),[(zz*.041,.438,.07),(zz*.068,.405,.084),(zz*.068,.365,.1),(zz*.041,.315,.111)],.025,'teal',steps=12)
    line('Lapel piping',[(zz*.039,.444,.074),(zz*.049,.408,.087),(zz*.04,.359,.105)],.0018,'coral')
    # chest pocket and sleeve shoulder patch
    bevelbox('Chest pocket', (zz*.078,.261,.091),(.064,.056,.007),'jacketshadow',bevel=.006)
    bevelbox('Pocket face',(zz*.078,.264,.097),(.059,.049,.006),'jacket',bevel=.005)
    line('Pocket flap',[(zz*.049,.286,.102),(zz*.078,.289,.104),(zz*.106,.286,.102)],.002,'teal')
    bevelbox('Pocket snap',(zz*.078,.279,.104),(.009,.009,.004),'metal',bevel=.002)
    line('Side seam',[(zz*.111,.09,.046),(zz*.103,.17,.048),(zz*.122,.31,.061),(zz*.14,.37,.054)],.0016,'jacketshadow')
    # continuous seat-to-knee and calf mesh, closes in boots
    tube('Continuous tailored trouser leg '+str(zz),[(zz*.083,.027,.018),(zz*.105,-.024,.13),(zz*.136,-.117,.245),(zz*.138,-.171,.332),(zz*.145,-.245,.315),(zz*.147,-.409,.239),(zz*.146,-.568,.207)],[(.074,.077),(.074,.068),(.064,.063),(.056,.055),(.053,.05),(.044,.041),(.036,.036)],'teal',sides=25,steps=36)
    # tailored trouser seam follows the upper panel
    line('Trouser outside seam',[(zz*.147,.012,.02),(zz*.171,-.052,.151),(zz*.193,-.146,.28),(zz*.192,-.207,.33),(zz*.183,-.376,.27),(zz*.18,-.53,.217)],.0018,'teallight',steps=20)
    # Folds are geometric contour and cloth color, not seams across the joint.
    # Boot shaft and sculpted foot, broad flat outsole
    tube('Boot shaft '+str(zz),[(zz*.146,-.481,.224),(zz*.145,-.55,.214),(zz*.144,-.608,.22)],[(.042,.043),(.043,.046),(.047,.05)],'dark',sides=22,steps=12)
    # Shoe upper built as longitudinal shaped rings; flatter sole and clean toe cap silhouette.
    def shoe_surface(name,keys,material):
        v=[];f=[];n=18;steps=14
        for j in range(steps+1):
            z=keys[0][0]+(keys[-1][0]-keys[0][0])*j/steps
            w,h,cy=interpolate(keys,z)
            for k in range(n):
                t=2*pi*k/n; yy=cy+h*sin(t);v.append((zz*.145+w*cos(t),max(-.665,yy),z))
        for j in range(steps):
            for k in range(n):a=j*n+k;bb=j*n+(k+1)%n;f.append((a,bb,bb+n,a+n))
        f.extend([tuple(reversed(range(n))),tuple(steps*n+k for k in range(n))])
        return mesh(name+' '+str(zz),v,f,material)
    shoe_surface('Sculpted boot upper',[(.171,.015,.025,-.619),(.184,.041,.045,-.610),(.216,.048,.064,-.6),(.26,.047,.046,-.615),(.307,.047,.031,-.634),(.346,.041,.022,-.64),(.373,.01,.012,-.645)],'dark')
    shoe_surface('Rounded boot outsole',[(.168,.013,.005,-.666),(.184,.043,.011,-.664),(.216,.05,.013,-.664),(.31,.05,.013,-.664),(.347,.044,.012,-.664),(.375,.01,.006,-.664)],'sole')
    loft('Boot collar detail '+str(zz),[(0.0,.001,.001,0),(.001,.001,.001,0)],'dark',steps=1,n=3) if False else None
    line('Boot toe welt',[(zz*.109,-.65,.327),(zz*.117,-.65,.350),(zz*.146,-.648,.368),(zz*.174,-.65,.35),(zz*.181,-.65,.327)],.0024,'coral')
    for i in range(3):
        cy=-.585-i*.012;cz=.264+i*.018
        line('Boot lace',[(zz*.123,cy,cz),(zz*.146,cy+.002,cz+.008),(zz*.166,cy,cz)],.0018,'jacketshadow')
    # Sleeves with bend at elbow and articulated glove grip
    tube('Continuous jacket sleeve '+str(zz),[(zz*.128,.378,.022),(zz*.177,.35,.086),(zz*.226,.279,.179),(zz*.257,.267,.26),(zz*.26,.303,.35),(zz*.257,.368,.45),(zz*.251,.428,.55)],[(.06,.058),(.058,.05),(.047,.043),(.043,.041),(.042,.04),(.036,.035),(.032,.032)],'jacket',sides=25,steps=36)
    # sleeve accent at wrist, small offset strip and cuff
    tube('Knit cuff '+str(zz),[(zz*.251,.42,.532),(zz*.25,.437,.559),(zz*.25,.442,.572)],[(.034,.034),(.032,.033),(.029,.029)],'teal',sides=18,steps=6)
    tube('Glove wrist '+str(zz),[(zz*.25,.441,.565),(zz*.249,.446,.585),(zz*.249,.452,.60)],[(.028,.027),(.027,.025),(.029,.024)],'dark',sides=16,steps=9)
    ell('Gloved palm',(zz*.25,.453,.603),(.028,.027,.038),'teal',seg=18,rings=10)
    # Fingers curl around the horizontal invisible handlebar, each sculpted tube.
    for fi in range(4):
        xx=zz*(.229+fi*.013)
        tube('Gripping finger',[(xx,.461,.621),(xx,.454,.635),(xx,.434,.636),(xx,.425,.621),(xx,.436,.605)],[.008,.008,.0075,.0065,.006],'dark',sides=9,steps=10)
    tube('Gloved thumb',[(zz*.225,.45,.585),(zz*.215,.436,.599),(zz*.222,.429,.619)],[.011,.009,.008],'dark',sides=10,steps=8)
    bevelbox('Glove wrist tab',(zz*.255,.477,.593),(.025,.006,.022),'coral',bevel=.004)
    # shoulder embroidered logo panel in dark teal, stitched decorative edge
    ell('Shoulder badge',(zz*.187,.35,.052),(.007,.028,.024),'teal',seg=14,rings=8)
    ell('Shoulder badge center',(zz*.192,.35,.052),(.005,.015,.013),'corallight',seg=12,rings=7)
# strap and satchel, snug right hip offset so no interference with knee/handlebars
ribbon('Diagonal satchel strap',[(-.102,.417,.055),(-.075,.379,.097),(-.026,.296,.115),(.039,.198,.102),(.102,.106,.075),(.137,.036,.036)],.033,'dark',steps=26)
ribbon('Back strap',[(-.102,.417,-.001),(-.095,.37,-.050),(-.047,.281,-.062),(.035,.16,-.070),(.133,.045,-.035)],.033,'dark',steps=20)
for p in [(-.083,.38,.105),(.033,.205,.11)]:
    bevelbox('Strap adjuster',p,(.035,.02,.009),'metal',bevel=.003,rot=.38)
bag=(.162,.036,-.065)
bevelbox('Postal satchel body',bag,(.134,.17,.103),'coral',bevel=.022,rot=-.07)
bevelbox('Satchel flap',(.163,.084,-.012),(.128,.068,.02),'corallight',bevel=.014,rot=-.07)
bevelbox('Satchel clasp',(.162,.049,.004),(.027,.024,.012),'metal',bevel=.004)
line('Satchel seam',[(.105,-.024,-.009),(.111,-.039,-.007),(.16,-.042,-.003),(.216,-.035,-.002),(.226,-.018,-.01)],.0025,'corallight')
# Envelope logo, molded patch on back/top of satchel
bevelbox('Postal enamel patch',(.161,.073,.001),(.04,.025,.004),'logo',bevel=.003)
line('Envelope motif',[(.144,.081,.005),(.161,.069,.006),(.178,.081,.005)],.0013,'coral')
# Back postal patch reads from third-person view, away from strap.
bevelbox('Back courier logo',(.068,.337,-.059),(.050,.031,.005),'teal',bevel=.005)
line('Back courier envelope',[(.048,.343,-.063),(.068,.33,-.064),(.088,.343,-.063)],.002,'logo')
# A chest enamel badge and small zipper pull
bevelbox('Sakura Post patch',(-.072,.312,.116),(.043,.027,.004),'coral',bevel=.005)
line('Patch envelope',[(-.088,.318,.119),(-.072,.307,.120),(-.055,.318,.119)],.0015,'logo')
bevelbox('Zipper pull',(0,.348,.116),(.011,.023,.008),'metal',bevel=.003)
# Head surface: continuous carefully tapered jaw, brow and cranial contours.
PROFILE=[(.516,.016,.018,.057),(.528,.034,.039,.054),(.544,.051,.058,.046),(.566,.068,.073,.04),(.589,.081,.082,.035),(.616,.087,.083,.034),(.646,.089,.083,.033),(.677,.086,.081,.032),(.708,.081,.077,.030),(.741,.065,.067,.025),(.769,.036,.044,.022),(.779,.007,.012,.019)]
def bump(x,y):
    return .021*exp(-(x/.012)**2-((y-.615)/.014)**2)+.010*exp(-(x/.013)**2-((y-.639)/.028)**2)+.0034*(exp(-((x-.043)/.021)**2)+exp(-((x+.043)/.021)**2))*exp(-((y-.602)/.020)**2)
def face_z(x,y):
    w,d,cz=interpolate(PROFILE,y)
    return cz+d*sqrt(max(0.0,1-(x/max(w,.0003))**2))+bump(x,y)
def sculp(x,y,t,z):
    return z+bump(x,y)*max(0,cos(t))**3
# Fine enough mesh to capture nose and contour, point tint blush gradient.
v=[];f=[];colors=[];n=56;steps=38
skin=col('F4BEA4');bl=col('E8A18C')
for j in range(steps+1):
    y=PROFILE[0][0]+(PROFILE[-1][0]-PROFILE[0][0])*j/steps
    w,d,cz=interpolate(PROFILE,y)
    for i in range(n):
        t=2*pi*i/n;x=w*sin(t);z=sculp(x,y,t,cz+d*cos(t));v.append((x,y,z))
        a=.42*(exp(-((x-.052)/.023)**2)+exp(-((x+.052)/.023)**2))*exp(-((y-.598)/.014)**2)*max(0,cos(t))**3
        colors.append(tuple(skin[k]*(1-a)+bl[k]*a for k in range(3))+(1,))
for j in range(steps):
    for i in range(n):a=j*n+i;bb=j*n+(i+1)%n;f.append((a,a+n,bb+n,bb))
f += [tuple(reversed(range(n))),tuple(steps*n+i for i in range(n))]
skinmat=M['skin']; tintmat=skinmat.copy();tintmat.name='Face complexion with painted cheek gradient'
vc=tintmat.node_tree.nodes.new('ShaderNodeVertexColor');vc.layer_name='Tint'
tintmat.node_tree.links.new(vc.outputs['Color'],tintmat.node_tree.nodes.get('Principled BSDF').inputs['Base Color'])
face=mesh('Sculpted continuous face and cranium',v,f,tintmat,P_HEAD,colors=colors)
# Ear forms and subtle interiors; mostly visible inside open helmet
for sx in [-1,1]:
    ell('Ear',(sx*.084,.612,.03),(.013,.031,.016),'skin',P_HEAD,seg=18,rings=12)
    ell('Outer ear concha',(sx*.093,.611,.038),(.004,.018,.009),'soft',P_HEAD,seg=12,rings=9)
    ell('Ear lobe',(sx*.086,.589,.037),(.009,.012,.012),'skin',P_HEAD,seg=14,rings=8)
    ell('Brass stud',(sx*.091,.588,.046),(.0045,.0045,.0035),'metal',P_HEAD,seg=10,rings=6)
# Almond-shaped ocular surface conforms exactly to sculpted head.
EYE_Y=.645; EYEX=.036; EW=.029; EH=.0126
def eyesurf(sx,px,py):
    center=EYEX*sx; dx=(px-center)/EW;dy=(py-EYE_Y-.004*dx*sx)/EH
    # eyeball slight convex relief, mapped to surface; true curved polygon mesh.
    return face_z(px,py)+.0026+.006*max(0,1-dx*dx-dy*dy)
def almond(sx,t,r=1):
    # pointed inner and outer corners, fuller upper lid and calm lower lid
    dx=EW*cos(t)*r; dy=EH*sin(t)*(1.0 if sin(t)>0 else .78)*(.78+.22*abs(sin(t)))*r
    x=sx*EYEX+dx;y=EYE_Y+dy+.004*(dx/EW)*sx
    return (x,y,eyesurf(sx,x,y))
def patch(name,centre,boundary,zfn,ma,parent=P_HEAD,n=44,rings=6):
    n=max(16,round(n*.78));rings=max(2,round(rings*.67))
    cx,cy=centre;v=[(cx,cy,zfn(cx,cy))];f=[]
    for j in range(1,rings+1):
        for i in range(n):
            x,y=boundary(i*2*pi/n);xx=cx+(x-cx)*j/rings;yy=cy+(y-cy)*j/rings
            v.append((xx,yy,zfn(xx,yy)))
    for i in range(n):f.append((0,1+i,1+(i+1)%n))
    for j in range(rings-1):
        for i in range(n):a=1+j*n+i;bb=1+j*n+(i+1)%n;f.append((a,a+n,bb+n,bb))
    return mesh(name,v,f,ma,parent)
def ellipse_patch(name,cx,cy,rx,ry,zfn,ma,n=32,rings=4):
    return patch(name,(cx,cy),lambda t:(cx+rx*cos(t),cy+ry*sin(t)),zfn,ma,n=n,rings=rings)
for sx in [-1,1]:
    # Sclera, almond face-mounted lens opening, not button spheres.
    patch('Sculpted eye white',(sx*EYEX,EYE_Y),lambda t:almond(sx,t)[:2],lambda x,y:eyesurf(sx,x,y),'white',n=48,rings=6)
    ix=sx*EYEX-.001*sx;iy=EYE_Y+.0008
    ellipse_patch('Iris limbal ring',ix,iy,.0141,.0115,lambda x,y:eyesurf(sx,x,y)+.0008,'irisrim')
    ellipse_patch('Iris sea glass',ix,iy,.0127,.0102,lambda x,y:eyesurf(sx,x,y)+.00125,'iris')
    # Irises feature faint radial flecks, multi-layer pupil and painted depth
    V=[];F=[]
    for n0 in range(30):
        aa=2*pi*n0/30;rr=.0098+.0015*sin(n0*4.1);aa2=aa+.045
        for rr0,tt in [(.007,aa),(rr,aa2),(rr,aa2+.035),(.007,aa+.023)]:
            xx=ix+rr0*cos(tt);yy=iy+rr0*.82*sin(tt);V.append((xx,yy,eyesurf(sx,xx,yy)+.0017))
        F.append(tuple(range(len(V)-4,len(V))))
    mesh('Iris hand-crafted radial fibers',V,F,'irislight',P_HEAD)
    ellipse_patch('Deep pupil',ix,iy+.0002,.0066,.0078,lambda x,y:eyesurf(sx,x,y)+.002,'pupil')
    ellipse_patch('Upper catchlight',ix-.004,iy+.005,.0040,.0034,lambda x,y:eyesurf(sx,x,y)+.0028,'glint',n=20,rings=2)
    ellipse_patch('Lower catchlight',ix+.0045,iy-.0045,.0016,.0018,lambda x,y:eyesurf(sx,x,y)+.0028,'glint',n=16,rings=2)
    # Upper lash shaped from almond, tapered thick at outside corner.
    pts=[almond(sx,pi*i/14) for i in range(15)]
    pts=[(x,y+.0006,z+.0006) for x,y,z in pts]
    if sx<0:pts=list(reversed(pts))
    tube('Upper eyelid lash',pts,[.001,.0023,.0025,.0012],'lash',P_HEAD,sides=9,steps=24,flat=.75)
    pts=[almond(sx,pi+pi*i/14) for i in range(15)]
    line('Lower lash subtle',[ (x,y-.0003,z+.0005) for x,y,z in pts],.00042,'soft',P_HEAD,steps=20)
    for j in range(3):
        x=sx*(EYEX+EW*(.87+j*.032));y=EYE_Y+.008-j*.002
        start=(x,y,face_z(x,y)+.003);end=(x+sx*(.004+j*.001),y+.005+j*.001,face_z(x,y)+.0035)
        tube('Tapered outer lash',[start,((start[0]+end[0])/2,(start[1]+end[1])/2+.001,start[2]+.0008),end],[.0014,.0009,.0001],'lash',P_HEAD,sides=6,steps=6)
    # Broad sculpted eyebrow, tapered Korean-inspired anime silhouette
    xs=[sx*.012,sx*.025,sx*.042,sx*.061]
    ys=[.675,.679,.680,.674]
    pts=[(x,y,face_z(x,y)+.0028) for x,y in zip(xs,ys)]
    tube('Shaped eyebrow',pts,[.0008,.0028,.0029,.0004],'hairdark',P_HEAD,sides=8,steps=16,flat=.5)
# Nose is part of face displacement, with tiny warm marks only for alar shading.
for sx in [-1,1]:
    x=sx*.006;y=.608
    tube('Nose alar subtle shading',[(x*.75,y-.001,face_z(x*.75,y-.001)+.0004),(x,y,face_z(x,y)+.0005),(x*1.28,y+.0017,face_z(x*1.28,y+.0017)+.0003)],[.00015,.0004,.0001],'lip',P_HEAD,sides=6,steps=7)
# Mouth curved relaxed smile; subtle peach lower lip with sculpted shape.
mouth=[]
for i in range(13):
    x=-.019+.038*i/12;y=.573+.0038*(x/.019)**2+.0006*cos(x/.019*pi)
    mouth.append((x,y,face_z(x,y)+.0012))
tube('Gentle expression mouth',mouth,[.0002,.00115,.00135,.0002],'soft',P_HEAD,sides=8,steps=20,flat=.6)
lippts=[(x,y-.003,face_z(x,y-.003)+.0016) for x,y,z in mouth[2:-2]]
tube('Soft lower lip',lippts,[.0003,.0020,.002,.0002],'lip',P_HEAD,sides=8,steps=16,flat=.52)
# Original hair: full shaped occipital cap, overlapping thick tapered locks,
# sculpted sweeping fringe with highlighted strands, ponytail.
# Dome defined by head contour from crown to varied hairline. Back hair extends lower.
def dome(name,ma,rx,ry,rz,cy,cz,lowerfn,parent=P_HEAD,n=50,steps=20,exponent=1.0):
    v=[];f=[];n=max(32,round(n*.85));steps=max(12,round(steps*.8))
    # Rounded crown, a single pole; bottom varies for open-face helmet.
    v.append((0,cy+ry,cz))
    for j in range(1,steps+1):
        u=j/steps
        for i in range(n):
            t=2*pi*i/n;end=math.acos(max(-.999,min(.999,(lowerfn(t)-cy)/ry)));phi=end*u
            v.append((rx*sin(phi)**exponent*sin(t),cy+ry*cos(phi),cz+rz*sin(phi)**exponent*cos(t)))
    for i in range(n):f.append((0,1+i,1+(i+1)%n))
    for j in range(steps-1):
        for i in range(n):a=1+j*n+i;bb=1+j*n+(i+1)%n;f.append((a,bb,bb+n,a+n))
    return mesh(name,v,f,ma,parent)
def hairline(t):
    return .616+.09*max(0,cos(t))-.033*max(0,-cos(t))
dome('Hair crown under helmet','hair',.094,.13,.099,.653,.028,hairline)
# Side locks are broad, flattened, tapered strands rather than spheres.
for sx in [-1,1]:
    for j in range(2):
        pts=[(sx*(.046+.015*j),.737,.088),(sx*(.068+.006*j),.716,.093),(sx*(.078+.005*j),.687-.011*j,.083-.012*j),(sx*(.083+.005*j),.637-.015*j,.054-.012*j),(sx*(.069+.008*j),.581-.008*j,.056-.015*j)]
        tube('Layered temple lock',pts,[(.004,.003),(.015,.007),(.012,.006),(.009,.004),(.0006,.0006)],'hairlight' if j==0 else 'hair',P_HEAD,sides=13,steps=26)
    pts=[(sx*.058,.719,.105),(sx*.074,.687,.099),(sx*.084,.647,.071),(sx*.079,.606,.061),(sx*.065,.581,.073)]
    tube('Fine tapered side tendril',pts,[(.008,.004),(.011,.005),(.008,.004),(.005,.003),(.0004,.0004)],'hairdark',P_HEAD,sides=11,steps=24)
fringes=[
[(-.055,.742,.080),(-.045,.727,.101),(-.027,.711,.126),(-.039,.696,.122),(-.064,.677,.099)],
[(-.033,.746,.079),(-.013,.731,.108),(.006,.713,.129),(.003,.699,.127),(-.021,.686,.116)],
[(-.002,.747,.075),(.022,.731,.108),(.043,.714,.118),(.046,.697,.108),(.029,.687,.109)],
[(.024,.745,.073),(.047,.73,.098),(.063,.712,.095),(.071,.692,.083),(.066,.673,.084)],
]
for j,pts in enumerate(fringes):
    tube('Swept sculpted bang '+str(j),pts,[(.003,.002),(.017,.009),(.019,.008),(.010,.005),(.0004,.0004)],'hair' if j%2 else 'hairlight',P_HEAD,sides=15,steps=29)
# Rear ponytail ties; curves softly down shoulder/back, visible from gameplay camera.
ell('Ponytail band',(0,.605,-.063),(.033,.016,.027),'coral',P_HAIR,seg=18,rings=8)
for j in range(7):
    a=2*pi*j/7;x=.021*cos(a);z=-.069+.02*sin(a)
    pts=[(x,.604,z),(x*.7-.014,.575,-.103+.013*sin(a)),(x*.8-.025,.522,-.143+.013*sin(a)),(x*.9-.038,.467,-.149+.009*sin(a)),(x*.35-.022,.414+(.008 if j%2 else 0),-.118)]
    tube('Ponytail layered lock '+str(j),pts,[(.012,.013),(.021,.020),(.024,.018),(.018,.012),(.001,.001)],'hairlight' if j in [0,3] else 'hair',P_HAIR,sides=12,steps=23)
# OPEN-FACE HELMET: actual convex curved shell, leaving eyes/fringe uncovered.
# Thin painted shell follows above hair, covers rear and temples; front raised.
def helmetline(t):
    front=max(0,cos(t));back=max(0,-cos(t));return .629+.105*front-.018*back
HELMET_RX=.111;HELMET_RY=.146;HELMET_RZ=.115;HELMET_CY=.651;HELMET_CZ=.031;HELMET_EXP=.72
helmet=dome('Helmet enamel shell','helmet',HELMET_RX,HELMET_RY,HELMET_RZ,HELMET_CY,HELMET_CZ,helmetline,n=64,steps=22,exponent=HELMET_EXP)
# Solid raised ivory lower trim conforms to the curved shell.
pts=[]
for i in range(81):
    t=2*pi*i/80;y=helmetline(t);phi=math.acos((y-HELMET_CY)/HELMET_RY);q=sin(phi)**HELMET_EXP
    pts.append(((HELMET_RX+.001)*q*sin(t),y,HELMET_CZ+(HELMET_RZ+.001)*q*cos(t)))
line('Helmet ivory perimeter',pts,.0032,'ivory',P_HEAD,steps=96)
# Center postal emblem on rounded shell face.
bevelbox('Helmet postal crest',(0,.758,.124),(.033,.020,.007),'ivory',P_HEAD,bevel=.004)
line('Helmet emblem',[(-.011,.761,.129),(0,.754,.13),(.011,.761,.129)],.0015,'coral',P_HEAD)
# Side hardware and chin strap (not covering mouth).
for sx in [-1,1]:
    ell('Helmet ear guard',(sx*.094,.644,.023),(.012,.036,.028),'helmet',P_HEAD,seg=18,rings=11)
    ell('Helmet side fastener',(sx*.107,.65,.035),(.006,.010,.010),'metal',P_HEAD,seg=14,rings=8)
    line('Helmet side trim',[(sx*.101,.671,.019),(sx*.108,.654,.029),(sx*.102,.633,.027)],.0026,'ivory',P_HEAD)
    line('Helmet retention strap',[(sx*.097,.62,.039),(sx*.084,.575,.055),(sx*.053,.543,.075),(sx*.023,.519,.086),(0,.514,.089)],.0036,'dark',P_HEAD,steps=18)
# Contrast rear/side painted stripe, follows actual shell curvature.
for sx in [-1,1]:
    pts=[]
    for i in range(20):
        t=sx*(.67+i*(2.16/19)); y=helmetline(t)+.025
        phi=math.acos((y-HELMET_CY)/HELMET_RY);q=sin(phi)**HELMET_EXP
        pts.append(((HELMET_RX+.0015)*q*sin(t),y,HELMET_CZ+(HELMET_RZ+.0015)*q*cos(t)))
    line('Helmet coral identity stripe',pts,.0024,'coral',P_HEAD,steps=30)
bevelbox('Chin strap buckle',(0,.514,.091),(.017,.009,.005),'metal',P_HEAD,bevel=.003)
# Small coral scarf tails at rear collar, subtle flutter accent
tube('Scarf folded tail',[(-.035,.433,-.005),(-.054,.405,-.041),(-.075,.367,-.064),(-.091,.346,-.08)],[(.018,.006),(.022,.008),(.018,.006),(.002,.002)],'coral',sides=10,steps=13)
# Scooter fit: shift visible knee back from front fairing and raise the sole
# to the actual deck surface (seat origin y=.94, deck upper y=.325). Apply
# a smooth local deformation to all lower-body geometry including seams, boot
# trims and soles. Hands/seat/face and satchel are untouched.
bpy.context.view_layer.update()
for o in [o for o in scene.objects if o.type=='MESH' and o.parent==ROOT]:
    world=o.matrix_world;inv=world.inverted()
    for vtx in o.data.vertices:
        q=world @ vtx.co;x,y,z=q.x,q.z,-q.y
        if y<.028 and z>.035:
            # Center at bent knee; ease back to neutral at pelvis and ankle.
            knee=-.062*exp(-((y+.171)/.145)**2)*max(0,min(1,(z-.035)/.10))
            t=max(0,min(1,(-.34-y)/.27));lift=.053*t*t*(3-2*t)
            vtx.co=inv @ Vector(b((x,y+lift,z+knee)))
# Eliminate hair poking through helmet: map vertices above the open rim to
# the inside of the shell. Hair below the rim is unchanged and freely visible.
bpy.context.view_layer.update()
for o in [o for o in scene.objects if o.type=='MESH' and o.parent==P_HEAD and o.data.materials and o.data.materials[0] in [M['hair'],M['hairlight'],M['hairdark']] and 'eyebrow' not in o.name.lower()]:
    world=o.matrix_world;inv=world.inverted()
    for vtx in o.data.vertices:
        vx=world @ vtx.co;x,y,z=vx.x,vx.z,-vx.y
        ux=x/HELMET_RX;uz=(z-HELMET_CZ)/HELMET_RZ;angle=math.atan2(ux,uz)
        rim=helmetline(angle)
        if y>=rim-.002:
            yy=min(y,HELMET_CY+HELMET_RY-.003)
            q=sqrt(max(.0005,1-((yy-HELMET_CY)/HELMET_RY)**2))**HELMET_EXP
            r=sqrt(ux*ux+uz*uz)
            if r>q*.956 and r>1e-6:
                fac=q*.956/r; vtx.co=inv @ Vector(b((x*fac,yy,HELMET_CZ+(z-HELMET_CZ)*fac)))
# Consolidate per parent and material; keep vertex-colored face separate.
# Surface groups preserve palette and reduce per-object overhead/draw calls.
bpy.context.view_layer.update()
# Smooth garment junctions using union of overlapping closed meshes.
# Pocket decorations, zippers and strap remain separate detail.
for material,names,voxel in [('jacket',('Tailored jacket','Continuous jacket sleeve'),.0075),('teal',('Trouser seat','Continuous tailored trouser leg'),.0075),('dark',('Boot shaft -1','Sculpted boot upper -1'),.0045),('dark',('Boot shaft 1','Sculpted boot upper 1'),.0045)]:
    group=[o for o in scene.objects if o.type=='MESH' and any(o.name.startswith(x) for x in names)]
    if len(group)>1:
        bpy.ops.object.select_all(action='DESELECT')
        for o in group:o.select_set(True)
        bpy.context.view_layer.objects.active=group[0];bpy.ops.object.join();o=bpy.context.object
        # Convert to manifold surface; generous voxel size limits mobile complexity.
        mod=o.modifiers.new('Seamless sculpted garment','REMESH');mod.mode='VOXEL';mod.voxel_size=voxel;mod.use_smooth_shade=True
        bpy.ops.object.modifier_apply(modifier=mod.name)
        sm=o.modifiers.new('Relax tailored surface','SMOOTH');sm.factor=.6;sm.iterations=3;bpy.ops.object.modifier_apply(modifier=sm.name)
        for p in o.data.polygons:p.use_smooth=True
        o.select_set(False)
parts=[o for o in scene.objects if o.type=='MESH']
groups=defaultdict(list)
for o in parts:groups[(o.parent.name, o.data.materials[0].name)].append(o)
bpy.ops.object.select_all(action='DESELECT')
for (pn,mn),items in groups.items():
    if len(items)>1:
        for o in items:o.select_set(True)
        bpy.context.view_layer.objects.active=items[0];bpy.ops.object.join();o=bpy.context.object;o.name=pn+'_'+mn.replace(' ','_');o.select_set(False)
# Reduce expensive garment and hair tessellation for mobile. Curves, ocular
# silhouette and hand-made face details are preserved; planar tiny trims simplify.
for o in [o for o in scene.objects if o.type=='MESH']:
    o.data.calc_loop_triangles();count=len(o.data.loop_triangles);name=o.name.lower()
    ratio=1.0
    if 'porcelain_courier_twill' in name or 'petrol_tailored_trousers' in name: ratio=min(.65,2700/max(1,count))
    elif 'espresso_hair' in name or 'warm_chestnut_hair' in name or 'deep_auburn_hair' in name: ratio=.53
    elif 'ink_knit_and_rubber' in name:ratio=min(.63,2000/max(1,count))
    elif 'helmet' in name and count>600:ratio=.62
    elif 'boot_sole' in name:ratio=.68
    elif count>650 and 'sculpted continuous face' not in name:ratio=.72
    if ratio<.99:
        bpy.ops.object.select_all(action='DESELECT');o.select_set(True);bpy.context.view_layer.objects.active=o
        m=o.modifiers.new('Mobile triangle budget','DECIMATE');m.ratio=ratio;m.use_collapse_triangulate=True
        bpy.ops.object.modifier_apply(modifier=m.name);o.select_set(False)
# fix face winding globally with edit mode normal recalculation for every mesh
for o in [o for o in scene.objects if o.type=='MESH']:
    bpy.context.view_layer.objects.active=o;o.select_set(True);bpy.ops.object.mode_set(mode='EDIT');bpy.ops.mesh.select_all(action='SELECT');bpy.ops.mesh.normals_make_consistent(inside=False);bpy.ops.object.mode_set(mode='OBJECT');o.select_set(False)
# Small explicit loop clip: the seated rider glances and ponytail softly sways.
# Hands stay in fixed ride grip; gameplay owns whole-rider/scooter lean.
scene.render.fps=30;scene.frame_start=1;scene.frame_end=91
for frame,head_y,head_x,hair in [(1,0,0,0),(23,-1.5,1.0,2.7),(46,0,0,0),(69,1.5,-1.0,-2.7),(91,0,0,0)]:
    P_HEAD.rotation_euler=(math.radians(head_x),0,math.radians(head_y));P_HEAD.keyframe_insert('rotation_euler',frame=frame,group='RideIdle')
    P_HAIR.rotation_euler=(math.radians(hair*.6),math.radians(hair*.3),math.radians(hair));P_HAIR.keyframe_insert('rotation_euler',frame=frame,group='RideIdle')
for o in [P_HEAD,P_HAIR]:
    if o.animation_data and o.animation_data.action:
        data=o.animation_data;action=data.action;action.name='RideIdle_'+o.name
        data.action=None;track=data.nla_tracks.new();track.name='RideIdle';track.strips.new('RideIdle',1,action)
scene.frame_set(1)
# Actual GLB export with only asset, no studio cameras/lights.
bpy.ops.object.select_all(action='DESELECT')
for o in scene.objects:o.select_set(o.type in ['EMPTY','MESH'])
bpy.context.view_layer.objects.active=ROOT
bpy.ops.export_scene.gltf(filepath=os.path.join(OUT,'sakura_rider.glb'),export_format='GLB',use_selection=True,export_yup=True,export_animations=True,export_animation_mode='NLA_TRACKS',export_frame_range=True,export_apply=False)
# Report actual triangle/surface counts from generated mesh.
stats={'meshes':0,'vertices':0,'triangles':0,'material_slots':0,'materials':[],'axis':'Godot +Y up, +Z forward','seat_origin':[0,0,0],'age':24}
for o in scene.objects:
    if o.type=='MESH':
        o.data.calc_loop_triangles();stats['meshes']+=1;stats['vertices']+=len(o.data.vertices);stats['triangles']+=len(o.data.loop_triangles);stats['material_slots']+=len(o.data.materials)
        stats['materials'].extend(m.name for m in o.data.materials)
stats['materials']=sorted(set(stats['materials']))
with open(os.path.join(OUT,'rider_mesh_stats.json'),'w') as f:json.dump(stats,f,indent=2)
print('RIDER_STATS',json.dumps(stats))
# Studio presentation: original actual rendered geometry, no AI mockup.
def camera(name,p,target,ortho):
    d=bpy.data.cameras.new(name);o=bpy.data.objects.new(name,d);scene.collection.objects.link(o);o.location=b(p);o.rotation_euler=(Vector(b(target))-o.location).to_track_quat('-Z','Y').to_euler();d.type='ORTHO';d.ortho_scale=ortho;return o
def area(name,pos,target,power,color,size):
    d=bpy.data.lights.new(name,'AREA');d.energy=power;d.color=color;d.shape='DISK';d.size=size;o=bpy.data.objects.new(name,d);scene.collection.objects.link(o);o.location=b(pos);o.rotation_euler=(Vector(b(target))-o.location).to_track_quat('-Z','Y').to_euler();return o
scene.world.color=(.13,.15,.18);scene.world.use_nodes=True;scene.world.node_tree.nodes['Background'].inputs['Color'].default_value=(.32,.43,.48,1);scene.world.node_tree.nodes['Background'].inputs['Strength'].default_value=.55
area('Warm key',(-1.6,2.3,2.7),(0,.3,0),155,(1,.86,.79),2.0)
area('Cool fill',(1.8,1.0,2.0),(0,.3,0),95,(.78,.91,1),2.5)
area('Coral rim',(0,1.8,-1.4),(0,.3,0),145,(1,.65,.55),1.5)
# Save editable .blend source after studio setup but export contains only game asset.
scene.render.engine='CYCLES';scene.cycles.samples=84;scene.cycles.use_denoising=False
scene.view_settings.view_transform='AgX';scene.view_settings.look='AgX - Medium High Contrast'
scene.render.image_settings.file_format='PNG';scene.render.resolution_percentage=100
scene.render.resolution_x=820;scene.render.resolution_y=820
scene.camera=camera('Portrait front',(.14,.70,2.5),(0,.65,.055),.40)
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT,'sakura_rider.blend'))
scene.render.filepath=os.path.join(OUT,'rider_portrait.png');bpy.ops.render.render(write_still=True)
scene.camera=camera('Three-quarter body', (2.3,.63,3.3),(0,.055,.12),1.76)
scene.render.resolution_x=950;scene.render.resolution_y=950;scene.render.filepath=os.path.join(OUT,'rider_three_quarter.png');bpy.ops.render.render(write_still=True)
scene.camera=camera('Rear suited courier',(-2.8,.50,-3.1),(0,.075,.12),1.76)
scene.render.resolution_x=850;scene.render.resolution_y=850;scene.render.filepath=os.path.join(OUT,'rider_rear.png');bpy.ops.render.render(write_still=True)
