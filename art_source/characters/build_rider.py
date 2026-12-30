"""Sakura Post reference-inspired original courier, age 25.
Blender 4.3.2; run: blender -b --python build_rider.py -- /output/directory
All mesh geometry and palette created here. User-provided visual reference is interpreted as custom geometry; no
reference pixels, downloaded models, literal logos or weapons are embedded. Godot coordinates (x right, y up, z front) converted
to Blender (x, -z, y) and exported Y up. Standing hip pivot (0,0,0).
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
 'skin':mat('Warm porcelain skin','E7B8AA',.88),
 'lip':mat('Peach lip','C76B70',.68),
 'soft':mat('Warm facial details','A5686B',.75),
 'lash':mat('Deep cocoa lashes','442532',.65),
 'white':mat('Ivory sclera','F6E8E4',.58),
 'iris':mat('Bright blue iris','247DA6',.68),
 'irisrim':mat('Deep blue iris border','13384D',.66),
 'irislight':mat('Cyan iris fibers','3C9DBA',.68),
 'pupil':mat('Pupil','19364D',.68),
 'glint':mat('Eye highlights','FFFFFF',.32),
 'hair':mat('Red auburn hair','9E3940',.66),
 'hairlight':mat('Copper red hair highlights','B64D50',.64),
 'hairdark':mat('Deep burgundy hair','772932',.65),
 'jacket':mat('Postal blue twill','246F98',.84),
 'jacketshadow':mat('Blue twill seams','0C4068',.78),
 'teal':mat('Opaque navy safety shorts and skirt','123D65',.83),
 'teallight':mat('Blue textile accent','38779D',.8),
 'dark':mat('Ink knit and rubber','1F2732',.84),
 'coral':mat('Cognac leather accents','8F4C2D',.68),
 'corallight':mat('Caramel leather highlights','AF7543',.64),
 'metal':mat('Brushed brass fittings','D4AD69',.38,.43),
 'sole':mat('Boot sole','25252A',.9),
 'helmet':mat('Postal service cap','0C3558',.82),
 'ivory':mat('Warm ivory trims','F5EFE2',.4),
 'logo':mat('Envelope logo cream','FFF7E6',.72),
 'navy':mat('Deep navy cap band and safety shorts','152A40',.82),
 'skirt':mat('Pleated postal blue skirt','216389',.84),
 'skirtshade':mat('Pleat inner shade','114B73',.86),
 'gold':mat('Gold braid and buttons','DEB35E',.43,.35),
 'sock':mat('White knee socks','F8F3E9',.86),
 'sockshade':mat('Ivory seam and sock rib','D3D1CC',.82),
 'glove':mat('Ivory white gloves','F6F1E9',.84),
 'gloveshade':mat('Glove seam shade','D1CECA',.84),
 'shoe':mat('Polished black leather loafers','22252B',.32,.12),
 'shoeshade':mat('Black leather edge','39383D',.57),

 }
ROOT=bpy.data.objects.new('Sakura_Rider',None);scene.collection.objects.link(ROOT);ROOT.empty_display_size=.10
def empty(name,p,parent=ROOT):
    o=bpy.data.objects.new(name,None);scene.collection.objects.link(o);o.parent=parent;o.location=b(p)
    return o
# Geometry stored in global/model coordinates, converted to parent's local
# coordinates (head/ponytail pivots), preserving exact rest pose.
P_HEAD=empty('HeadPivot',(0,.492,.033))
P_HAIR=empty('PonytailPivot',(0,.710,-.064),P_HEAD)
# P_HAIR location relative to head
P_HAIR.location=b((0,.710-.492,-.064-.033))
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
JACKET_PROFILE=[(.071,.138,.093,-.003),(.098,.131,.087,.001),(.139,.107,.069,.007),(.19,.106,.073,.015),(.29,.130,.086,.021),(.365,.145,.075,.025),(.404,.14,.066,.030),(.444,.068,.046,.034),(.461,.047,.039,.036)]
loft('Tailored jacket',JACKET_PROFILE,'jacket',steps=32,n=48)
def jacket_surface(x,y,front=True,margin=.006):
    w,d,cz=interpolate(JACKET_PROFILE,y)
    return cz+(1 if front else -1)*(d*sqrt(max(.01,1-(x/w)**2))+margin)
loft('Opaque safety shorts seat',[( -.055,.105,.079,.014),(-.025,.139,.091,.005),(.03,.142,.096,.005),(.064,.121,.079,.004),(.107,.111,.073,.005)],'navy',n=36,steps=14)
# Standing pleats over opaque safety shorts. Thick double
# wall fabric avoids backface holes; opaque safety shorts guarantee coverage.
def skirt_shell():
    n=120;steps=11;v=[];f=[]
    # every pleat has a ridge, sharp valley and asymmetric tuck, actual geometry
    for j in range(steps+1):
        u=j/steps
        for k in range(n):
            t=2*pi*k/n;front=max(0,cos(t));back=max(0,-cos(t))
            # hem is high/forward over bent thighs, lower at sides; full coverage
            w=.137+(.216-.137)*u**.54
            dep=.095+(.148-.095)*u**.60 + .044*front*u**.84
            cy=.079+(-.141+.010*front+.010*back-.079)*u
            phase=(k%6)/6.0
            ridge=.82*sin(2*pi*phase)+.18*sin(4*pi*phase)
            amp=(.001+.011*u**1.2)*ridge
            z=.010+(dep+amp)*cos(t)+.012*front*u
            x=(w+amp)*sin(t)
            v.append((x,cy+.003*ridge*u,z))
    for j in range(steps):
        for k in range(n):a=j*n+k;bb=j*n+(k+1)%n;f.append((a,bb,bb+n,a+n))
    o=mesh('Standing hand-sculpted pleated skirt',v,f,'skirt',ROOT,smooth=False)
    # Weighted normals produce softened folded panels; true thick textile.
    o.data.materials.append(M['skirtshade'])
    for j in range(steps):
        for k in range(n):o.data.polygons[j*n+k].material_index=1 if k%6 in [4] else 0
    bpy.context.view_layer.objects.active=o;o.select_set(True)
    mo=o.modifiers.new('Fabric hem thickness','SOLIDIFY');mo.thickness=.0028;bpy.ops.object.modifier_apply(modifier=mo.name)
    o.select_set(False)
skirt_shell()
# Belt with gold rectangular buckle, rounded dark leather ring. Jacket lower hem has pale piping.
loft('Black waist belt',[(.133,.111,.075,.007),(.141,.111,.075,.007),(.167,.112,.077,.01),(.172,.109,.075,.011)],'dark',n=48,steps=6)
bevelbox('Gold belt buckle',(0,.153,.087),(.037,.026,.008),'gold',bevel=.0028)
bevelbox('Dark buckle center',(0,.153,.092),(.023,.015,.004),'dark',bevel=.0015)
line('Buckle tongue',[(-.009,.153,.095),(.010,.153,.095)],.0016,'gold')
# Gold shoulder cords and original mail pin, not police/military insignia.

# Hem and knit collar, front inset zipper panel
loft('Jacket lower hem ivory piping',[(.069,.139,.094,-.003),(.073,.138,.094,0),(.077,.137,.093,.001)],'logo',n=42,steps=4)
loft('High navy service collar',[(.459,.050,.042,.034),(.472,.05,.041,.035),(.488,.046,.038,.035)],'navy',n=36,steps=8)
loft('Collar fine white piping',[(.484,.047,.039,.035),(.487,.047,.039,.035),(.490,.046,.038,.035)],'logo',n=32,steps=4)
loft('Neck',[(.461,.039,.034,.032),(.480,.034,.033,.033),(.499,.032,.032,.034),(.527,.033,.031,.027),(.542,.026,.025,.026),(.550,.020,.022,.031)],'skin',n=40,steps=20)
line('Continuous tailored ivory piping',[(.012,.080+i*.365/40,jacket_surface(.012,.080+i*.365/40,margin=.0055)) for i in range(41)],.0023,'logo',steps=64)
line('Collar angled ivory piping',[(.012,.445,jacket_surface(.012,.445,margin=.0055)),(.009,.454,.082),(-.005,.465,.081),(-.028,.475,.072)],.0023,'logo',steps=22)
for y,z in [(.193,.09),(.247,.103),(.300,.112),(.351,.107),(.401,.092)]:
    ell('Gold service button',(-.008,y,jacket_surface(-.008,y,margin=.007)),(.0058,.0058,.003),'gold',seg=16,rings=9)
for zz in [-1,1]:
    # diagonal lapel from knit collar to shoulder and inner line down
    # Layered fitted shoulder epaulet and garment piping.
    bevelbox('Blue shoulder epaulet',(zz*.117,.424,.040),(.074,.012,.056),'navy',bevel=.004)
    line('Epaulet gold edge',[(zz*.083,.430,.065),(zz*.118,.431,.068),(zz*.151,.424,.063)],.0024,'gold')
    ell('Epaulet button',(zz*.091,.431,.055),(.007,.004,.006),'gold',seg=14,rings=8)
    line('Jacket tailored shoulder seam',[(zz*.039,.443,jacket_surface(zz*.039,.443,margin=.005)),(zz*.075,.420,jacket_surface(zz*.075,.420,margin=.005)),(zz*.126,.387,jacket_surface(zz*.126,.387,margin=.005))],.0014,'jacketshadow')
    # chest pocket and sleeve shoulder patch
    bevelbox('Chest pocket', (zz*.078,.261,.091),(.064,.056,.007),'jacketshadow',bevel=.006)
    bevelbox('Pocket face',(zz*.078,.264,.097),(.059,.049,.006),'jacket',bevel=.005)
    line('Pocket flap',[(zz*.049,.286,.102),(zz*.078,.289,.104),(zz*.106,.286,.102)],.0017,'jacketshadow')
    bevelbox('Pocket snap',(zz*.078,.279,.104),(.009,.009,.004),'gold',bevel=.002)
    line('Side seam',[(zz*.111,.09,.046),(zz*.103,.17,.048),(zz*.122,.31,.061),(zz*.14,.37,.054)],.0016,'jacketshadow')
    # Independent rigid mesh segments joined by overlapped curved anatomical forms.
    # Game solves a two-link knee, both segment lengths 0.43m.
    hx=zz*.077; hy=-.025
    prefix='Left' if zz==1 else 'Right'
    thigh=empty(prefix+'Thigh',(hx,hy,0))
    shin=empty(prefix+'Shin',(hx,hy-.43,0))
    foot=empty(prefix+'Foot',(hx,hy-.86,0))
    bpy.context.view_layer.update()
    tube('Standing tailored shorts '+prefix,[(hx,hy+.035,0),(hx,hy-.062,0),(hx,hy-.115,0)],[.076,.067,.055],'navy',thigh,sides=30,steps=18)
    # One continuous rounded thigh and knee surface. No co-planar sphere/cap
    # intersection and no high-contrast ring around the flexing joint.
    # The rounded tip extends 4 cm past the hinge and stays inside the sock
    # through the full IK range. All geometry is tied to its original pivot.
    points=[(hx,hy-.106,0),(hx,hy-.24,.001),(hx,hy-.34,.003),
            (hx,hy-.40,.002),(hx,hy-.43,0),(hx,hy-.455,0),(hx,hy-.473,0)]
    tube('Continuous anatomical thigh and knee '+prefix,points,
         [(.057,.060),(.055,.057),(.050,.051),(.049,.050),(.048,.048),(.035,.035),(.002,.002)],
         'skin',thigh,sides=44,steps=54)
    # Rounded sock top wraps the joint just below the center. A low contrast
    # finely ribbed single hem avoids the old stacked hard silver bracelets.
    tube('White knee sock '+prefix,[(hx,hy-.438,0),(hx,hy-.47,0),(hx,hy-.56,-.007),(hx,hy-.67,.005),(hx,hy-.78,.004),(hx,hy-.86,0)],[.047,.048,.045,.043,.031,.030],'sock',shin,sides=36,steps=38)
    tube('Ribbed sock hem '+prefix,[(hx,hy-.444,0),(hx,hy-.462,0)],[.0486,.0487],'sock',shin,sides=34,steps=6)
    for rib in range(18):
        a=rib*2*pi/18
        line('Sock vertical knit',[(hx+.0487*cos(a),hy-.444,.0487*sin(a)),(hx+.0489*cos(a),hy-.461,.0489*sin(a))],.00045,'sockshade',shin)
    fy=hy-.86
    ell('Sculpted riding loafer', (hx,fy-.015,.048),(.049,.040,.101),'shoe',foot,seg=28,rings=20)
    bevelbox('Loafer layered outsole',(hx,fy-.047,.045),(.102,.017,.193),'sole',foot,bevel=.008)
    bevelbox('Loafer penny strap',(hx,fy+.012,.062),(.078,.014,.034),'shoeshade',foot,bevel=.004)
    line('Toe seam',[(hx-.038,fy-.01,.095),(hx,fy+.002,.134),(hx+.038,fy-.01,.095)],.002,'shoeshade',foot)
    # Sleeves with bend at elbow and articulated glove grip
    arm_existing=set(scene.objects)
    tube('Continuous jacket sleeve '+str(zz),[(zz*.128,.378,.022),(zz*.177,.35,.086),(zz*.226,.279,.179),(zz*.257,.267,.26),(zz*.26,.303,.35),(zz*.257,.368,.45),(zz*.251,.428,.55)],[(.050,.048),(.049,.045),(.043,.040),(.043,.041),(.042,.04),(.036,.035),(.032,.032)],'jacket',sides=25,steps=36)
    # sleeve accent at wrist, small offset strip and cuff
    tube('Uniform navy cuff '+str(zz),[(zz*.253,.409,.514),(zz*.251,.428,.547),(zz*.25,.442,.572)],[(.036,.036),(.034,.034),(.030,.031)],'navy',sides=22,steps=10)
    for i in [0,1]:
        y=.416+.012*i;z=.526+.021*i
        tube('Gold cuff braid '+str(zz),[(zz*.252,y,z),(zz*.251,y+.004,z+.006)],[(.036,.036),(.035,.035)],'gold',sides=22,steps=3)
    line('Ivory cuff seam',[(zz*.234,.441,.564),(zz*.251,.455,.566),(zz*.27,.441,.565)],.0015,'logo')
    tube('Glove wrist '+str(zz),[(zz*.25,.441,.565),(zz*.249,.446,.585),(zz*.249,.452,.60)],[(.028,.027),(.027,.025),(.029,.024)],'glove',sides=16,steps=9)
    ell('Gloved palm',(zz*.25,.453,.603),(.028,.027,.038),'glove',seg=20,rings=10)
    # Fingers curl around the horizontal invisible handlebar, each sculpted tube.
    for fi in range(4):
        xx=zz*(.229+fi*.013)
        tube('Gripping finger',[(xx,.461,.621),(xx,.454,.635),(xx,.434,.636),(xx,.425,.621),(xx,.436,.605)],[.008,.008,.0075,.0065,.006],'glove',sides=10,steps=10)
    tube('Gloved thumb',[(zz*.225,.45,.585),(zz*.215,.436,.599),(zz*.222,.429,.619)],[.011,.009,.008],'glove',sides=11,steps=8)
    line('Glove back seam',[(zz*.234,.475,.593),(zz*.249,.479,.605),(zz*.268,.473,.615)],.0010,'gloveshade')
    # Lower grip from seated moped height to upright scooter bar height.
    for ob in [o for o in scene.objects if o not in arm_existing and o.type=='MESH']:
        for vx in ob.data.vertices:
            w=ob.matrix_world @ vx.co
            # Blender -Y corresponds to front (+Z in Godot).
            amount=max(0,min(1,(-w.y-.10)/.50))
            w.z-=.160*amount
            vx.co=ob.matrix_world.inverted() @ w
    # shoulder embroidered logo panel in dark teal, stitched decorative edge
    ell('Shoulder badge',(zz*.187,.35,.052),(.007,.028,.024),'teal',seg=14,rings=8)
    ell('Shoulder badge center',(zz*.192,.35,.052),(.005,.015,.013),'gold',seg=12,rings=7)
# strap and satchel, snug right hip offset so no interference with knee/handlebars
strapxy=[(-.088,.427),(-.079,.391),(-.055,.347),(-.026,.296),(.006,.244),(.039,.198),(.073,.151),(.106,.106)]
frontstrap=[(x,y,jacket_surface(x,y,margin=.010)) for x,y in strapxy]+[(.137,.036,.038)]
ribbon('Leather diagonal satchel strap',frontstrap,.029,'coral',steps=45)
ribbon('Shoulder leather wrap',[(-.088,.427,jacket_surface(-.088,.427,margin=.010)),(-.096,.435,.025),(-.099,.426,-.015),(-.095,.39,-.045)],.028,'coral',steps=24)
ribbon('Back strap',[(-.102,.417,-.001),(-.095,.37,-.050),(-.047,.281,-.062),(.035,.16,-.070),(.133,.045,-.035)],.029,'coral',steps=20)
for p in [(-.075,.38,jacket_surface(-.075,.38,margin=.018)),(.033,.205,jacket_surface(.033,.205,margin=.018))]:
    bevelbox('Strap adjuster',p,(.035,.02,.009),'metal',bevel=.003,rot=.38)
bag=(.162,.036,-.065)
bevelbox('Postal satchel body',bag,(.136,.180,.104),'coral',bevel=.012,rot=-.07)
bevelbox('Satchel gusset',(.162,.037,-.103),(.118,.163,.029),'corallight',bevel=.009,rot=-.07)
bevelbox('Satchel flap',(.163,.085,-.009),(.130,.078,.019),'corallight',bevel=.009,rot=-.07)
for x in [.121,.205]:
    bevelbox('Leather keeper strap',(x,.053,.004),(.013,.056,.005),'coral',bevel=.002)
    bevelbox('Brass keeper clasp',(x,.037,.009),(.019,.016,.006),'gold',bevel=.0025)
    bevelbox('Clasp opening',(x,.037,.013),(.011,.009,.002),'coral',bevel=.001)
bevelbox('Satchel handle base',(.162,.124,-.05),(.052,.009,.013),'gold',bevel=.002)
tube('Satchel leather carry handle',[(.137,.127,-.053),(.143,.145,-.055),(.181,.145,-.055),(.187,.127,-.053)],[.004,.005,.005,.004],'coral',sides=10,steps=12)
line('Satchel seam',[(.105,-.024,-.009),(.111,-.039,-.007),(.16,-.042,-.003),(.216,-.035,-.002),(.226,-.018,-.01)],.0025,'corallight')
# Envelope logo, molded patch on back/top of satchel
bevelbox('Postal enamel patch',(.161,.073,.001),(.04,.025,.004),'logo',bevel=.003)
line('Envelope motif',[(.144,.081,.005),(.161,.069,.006),(.178,.081,.005)],.0013,'coral')
# Flexible independent satchel body hinge; the shoulder strap remains fixed.
bpy.context.view_layer.update()
BAG_PIVOT=empty('SatchelPivot',(.162,.130,-.060));bpy.context.view_layer.update()
for ob in [o for o in scene.objects if o.type=='MESH' and (o.name.lower().startswith(('postal satchel','satchel ','leather keeper','brass keeper','clasp opening','postal enamel patch','envelope motif')))]:
    world=ob.matrix_world.copy();ob.parent=BAG_PIVOT;ob.matrix_world=world
# Back postal patch reads from third-person view, away from strap.
bevelbox('Back courier logo',(.068,.337,-.059),(.050,.031,.005),'teal',bevel=.005)
line('Back courier envelope',[(.048,.343,-.063),(.068,.33,-.064),(.088,.343,-.063)],.002,'logo')
# A chest enamel badge and small zipper pull
bevelbox('Original Sakura Post enamel patch',(-.072,.312,.116),(.043,.027,.004),'navy',bevel=.005)
line('Postal gold braid left', [(-.10,.408,.061),(-.138,.356,.092),(-.10,.306,.104),(-.08,.324,.116)],.0024,'gold',steps=20)
line('Postal gold braid second', [(-.103,.403,.064),(-.143,.355,.089),(-.11,.31,.102),(-.085,.327,.114)],.0016,'gold',steps=20)
line('Patch envelope',[(-.088,.318,.119),(-.072,.307,.120),(-.055,.318,.119)],.0015,'gold')
bevelbox('Postal badge bar',(.072,.318,.116),(.036,.009,.006),'gold',bevel=.0025)
# Fine tailored folds and topstitching, kept subdued rather than hard carved ridges.
for sx in [-1,1]:
    for j in range(3):
        yy=.091+j*.015
        tube('Waist drape fold',[(sx*.108,yy,.051),(sx*.090,yy+.006,.064),(sx*.065,yy+.004,.082)],[(.0002,.0002),(.0018,.0009),(.0002,.0002)],'jacketshadow',sides=7,steps=10)
    for j in range(2):
        tube('Shoulder cloth drape',[(sx*.075,.409-j*.009,.061),(sx*.109,.394-j*.009,.067),(sx*.132,.379-j*.009,.060)],[(.0002,.0002),(.0015,.0007),(.0002,.0002)],'teallight',sides=7,steps=10)
# Head surface: continuous carefully tapered jaw, brow and cranial contours.
PROFILE=[(.535,.002,.003,.053),(.539,.011,.014,.053),(.545,.025,.026,.052),(.554,.040,.041,.050),(.566,.057,.057,.046),(.580,.071,.072,.040),(.593,.081,.080,.035),(.618,.087,.083,.034),(.647,.089,.083,.033),(.677,.086,.081,.032),(.708,.081,.077,.030),(.741,.065,.067,.025),(.769,.036,.044,.022),(.779,.007,.012,.019)]
def bump(x,y):
    return .009*exp(-(x/.011)**2-((y-.615)/.0155)**2)+.0042*exp(-(x/.011)**2-((y-.639)/.029)**2)+.0018*(exp(-((x-.043)/.021)**2)+exp(-((x+.043)/.021)**2))*exp(-((y-.602)/.020)**2)
def face_z(x,y):
    w,d,cz=interpolate(PROFILE,y)
    return cz+d*sqrt(max(0.0,1-(x/max(w,.0003))**2))+bump(x,y)
def sculp(x,y,t,z):
    return z+bump(x,y)*max(0,cos(t))**3
# Painted complexion atlas: original tessellated face with UV-mapped,
# deliberately muted porcelain color fields rather than uniform shiny plastic.
# Front is texture center; seam sits entirely under the posterior hair.
v=[];f=[];n=112;steps=76
for j in range(steps+1):
    y=PROFILE[0][0]+(PROFILE[-1][0]-PROFILE[0][0])*j/steps
    w,d,cz=interpolate(PROFILE,y)
    for i in range(n):
        t=-pi+2*pi*i/n;x=w*sin(t);v.append((x,y,sculp(x,y,t,cz+d*cos(t))))
for j in range(steps):
    for i in range(n):a=j*n+i;bb=j*n+(i+1)%n;f.append((a,a+n,bb+n,bb))
f += [tuple(reversed(range(n))),tuple(steps*n+i for i in range(n))]
face_mat=bpy.data.materials.new('Hand-painted porcelain complexion');face_mat.use_nodes=True
p=face_mat.node_tree.nodes.get('Principled BSDF');p.inputs['Roughness'].default_value=.92;p.inputs['Specular IOR Level'].default_value=.09
tex=bpy.data.images.new('Sakura painted face atlas',width=512,height=512,alpha=False)
tex.colorspace_settings.name='sRGB'
base=(.925,.785,.747); blush=(.90,.58,.60); shadow=(.80,.64,.63); hi=(.98,.875,.80)
def mixrgb(c,d,a):
    a=max(0,min(1,a));return tuple(c[k]*(1-a)+d[k]*a for k in range(3))
pixels=[]
for j in range(512):
    y=PROFILE[0][0]+(PROFILE[-1][0]-PROFILE[0][0])*j/511
    w,depth,cz=interpolate(PROFILE,y)
    for i in range(512):
        t=(i/511-.5)*2*pi;x=w*sin(t);front=max(0,cos(t))
        cr=mixrgb(base,shadow,.13*(1-front)+.055*exp(-((y-.536)/.018)**2))
        cr=mixrgb(cr,blush,.26*exp(-((abs(x)-.047)/.024)**2-((y-.609)/.019)**2)*front)
        cr=mixrgb(cr,shadow,.23*exp(-((abs(x)-.035)/.032)**2-((y-.665)/.011)**2)*front)
        cr=mixrgb(cr,hi,.37*exp(-(x/.022)**2-((y-.632)/.042)**2)*front)
        cr=mixrgb(cr,blush,.20*exp(-(x/.009)**2-((y-.613)/.010)**2)*front)
        cr=mixrgb(cr,hi,.12*exp(-(x/.035)**2-((y-.557)/.012)**2)*front)
        # very subtle fine-grain pigment, non-noisy at normal game size
        grain=.002*sin(i*1.19+j*.77)*sin(i*.31-j*1.03)
        pixels.extend(tuple(linear(max(0,min(1,c+grain))) for c in cr)+(1,))
tex.pixels.foreach_set(pixels);tex.pack()
node=face_mat.node_tree.nodes.new('ShaderNodeTexImage');node.image=tex
face_mat.node_tree.links.new(node.outputs['Color'],p.inputs['Base Color'])
face=mesh('Sculpted continuous face and cranium',v,f,face_mat,P_HEAD)
uv=face.data.uv_layers.new(name='ComplexionUV')
for poly in face.data.polygons:
    ids=[face.data.loops[li].vertex_index for li in poly.loop_indices]
    seam=(len(ids)==4 and any(k%n==0 for k in ids) and any(k%n==n-1 for k in ids))
    for li,k in zip(poly.loop_indices,ids):
        u=(k%n)/n
        if seam and k%n==0:u=1.
        uv.data[li].uv=(u,(k//n)/steps)
# Ear forms and subtle interiors; mostly visible inside open helmet
for sx in [-1,1]:
    ell('Ear',(sx*.084,.612,.03),(.013,.031,.016),'skin',P_HEAD,seg=18,rings=12)
    ell('Outer ear concha',(sx*.093,.611,.038),(.004,.018,.009),'soft',P_HEAD,seg=12,rings=9)
    ell('Ear lobe',(sx*.086,.589,.037),(.009,.012,.012),'skin',P_HEAD,seg=14,rings=8)
    ell('Brass stud',(sx*.091,.588,.046),(.0045,.0045,.0035),'metal',P_HEAD,seg=10,rings=6)
# Almond-shaped ocular surface conforms exactly to sculpted head.
EYE_Y=.646; EYEX=.0345; EW=.0275; EH=.0125
def eyesurf(sx,px,py):
    center=EYEX*sx; dx=(px-center)/EW;dy=(py-EYE_Y-.004*dx*sx)/EH
    # eyeball slight convex relief, mapped to surface; true curved polygon mesh.
    return face_z(px,py)+.0024+.0037*max(0,1-dx*dx-dy*dy)
def almond(sx,t,r=1):
    # pointed inner and outer corners, fuller upper lid and calm lower lid
    dx=EW*cos(t)*r; dy=EH*sin(t)*(.90 if sin(t)>0 else .72)*(.78+.22*abs(sin(t)))*r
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
def ellipse_patch(name,cx,cy,rx,ry,zfn,ma,n=32,rings=4,parent=P_HEAD):
    def contour(t):
        x=cx+rx*cos(t);y=cy+ry*sin(t)
        if name.startswith('Iris') or name=='Deep pupil':
            dx=max(-.999,min(.999,(x-(EYEX if cx>0 else -EYEX))/EW))
            s=sqrt(1-dx*dx)
            mid=EYE_Y+.004*dx*(1 if cx>0 else -1)
            y=max(mid-EH*.72*s*(.78+.22*s)+.00065,min(mid+EH*.90*s*(.78+.22*s)-.0012,y))
        return x,y
    return patch(name,(cx,cy),contour,zfn,ma,parent=parent,n=n,rings=rings)
EYE_PIVOTS=[]
for sx in [-1,1]:
    eye=empty('BlinkLeft' if sx>0 else 'BlinkRight',(0,0,0),P_HEAD)
    eye.location=b((sx*EYEX,EYE_Y-.492,face_z(sx*EYEX,EYE_Y)-.033))
    bpy.context.view_layer.update();EYE_PIVOTS.append(eye)
    # Sclera, almond face-mounted lens opening, not button spheres.
    patch('Sculpted eye white',(sx*EYEX,EYE_Y),lambda t:almond(sx,t)[:2],lambda x,y:eyesurf(sx,x,y),'white',parent=eye,n=52,rings=9)
    ix=sx*EYEX-.0042*sx;iy=EYE_Y+.0038
    ellipse_patch('Iris limbal ring',ix,iy,.0146,.0154,lambda x,y:eyesurf(sx,x,y)+.0008,'irisrim',parent=eye)
    ellipse_patch('Iris sea glass',ix,iy,.0134,.0145,lambda x,y:eyesurf(sx,x,y)+.00125,'iris',parent=eye)
    # Irises feature faint radial flecks, multi-layer pupil and painted depth
    V=[];F=[]
    for n0 in range(64):
        aa=2*pi*n0/64;rr=.0088+.00075*sin(n0*4.1);aa2=aa+.045
        for rr0,tt in [(.008,aa),(rr*1.16,aa2),(rr*1.16,aa2+.015),(.008,aa+.01)]:
            xx=ix+rr0*cos(tt);yy=iy+rr0*.98*sin(tt);V.append((xx,yy,eyesurf(sx,xx,yy)+.0017))
        F.append(tuple(range(len(V)-4,len(V))))
    mesh('Iris hand-crafted radial fibers',V,F,'irislight',eye)
    ellipse_patch('Deep pupil',ix,iy+.0002,.0072,.0095,lambda x,y:eyesurf(sx,x,y)+.002,'pupil',parent=eye)
    ellipse_patch('Upper catchlight',ix-.0040,iy+.0032,.00265,.0023,lambda x,y:eyesurf(sx,x,y)+.0028,'glint',parent=eye,n=20,rings=2)
    ellipse_patch('Lower catchlight',ix+.0042,iy-.0048,.00125,.0010,lambda x,y:eyesurf(sx,x,y)+.0028,'glint',n=16,rings=2)
    # Upper lash shaped from almond, tapered thick at outside corner.
    pts=[almond(sx,pi*i/14) for i in range(15)]
    pts=[(x,y+.0006,z+.0006) for x,y,z in pts]
    if sx<0:pts=list(reversed(pts))
    # Painted tapered eyelid ribbon lies almost flush to face, avoiding toy-like rope lashes.
    vv=[];ff=[]
    for k,(x,y,z) in enumerate(pts):
        press=.00055+.0027*sin(pi*k/14)**.72
        vv.extend([(x,y-.0003,z+.00035),(x,y+press,face_z(x,y+press)+.0018)])
    for k in range(14):ff.append((2*k,2*k+1,2*k+3,2*k+2))
    mesh('Tapered painted upper eyelid',vv,ff,'lash',eye)
    pts=[almond(sx,pi+pi*i/14) for i in range(15)]
    line('Lower lash subtle',[ (x,y-.0003,z+.0005) for x,y,z in pts],.00042,'soft',eye,steps=20)
    for j in range(3):
        x=sx*(EYEX+EW*(.82+j*.047));y=EYE_Y+.005-j*.0011
        start=(x,y,face_z(x,y)+.003);end=(x+sx*(.0028+j*.0006),y+.003+j*.0006,face_z(x,y)+.0035)
        tube('Tapered outer lash',[start,((start[0]+end[0])/2,(start[1]+end[1])/2+.001,start[2]+.0008),end],[.00065,.00045,.00008],'lash',eye,sides=6,steps=6)
    # Broad sculpted eyebrow, tapered Korean-inspired anime silhouette
    xs=[sx*.012,sx*.025,sx*.042,sx*.061]
    ys=[.670,.675,.674,.670]
    pts=[(x,y,face_z(x,y)+.0028) for x,y in zip(xs,ys)]
    tube('Shaped eyebrow',pts,[.00055,.00165,.0019,.0003],'hairdark',P_HEAD,sides=8,steps=16,flat=.5)
# Nose is part of face displacement, with tiny warm marks only for alar shading.
for sx in [-1,1]:
    x=sx*.006;y=.608
    tube('Nose alar subtle shading',[(x*.75,y-.001,face_z(x*.75,y-.001)+.0004),(x,y,face_z(x,y)+.0005),(x*1.28,y+.0017,face_z(x*1.28,y+.0017)+.0003)],[.00015,.0004,.0001],'lip',P_HEAD,sides=6,steps=7)
# Mouth curved relaxed smile; subtle peach lower lip with sculpted shape.
mouth=[]
for i in range(13):
    x=-.018+.036*i/12;y=.578+.0055*(x/.018)**2+.0003*cos(x/.018*pi)
    mouth.append((x,y,face_z(x,y)+.0012))
tube('Gentle expression mouth',mouth,[.0002,.0009,.0011,.0002],'soft',P_HEAD,sides=8,steps=20,flat=.6)
lippts=[(x,y-.003,face_z(x,y-.003)+.0016) for x,y,z in mouth[2:-2]]
tube('Soft lower lip',lippts,[.0003,.0011,.0012,.0002],'lip',P_HEAD,sides=8,steps=16,flat=.52)
# Sculpted red layered anime hair and original deep blue service cap.
# Hair cap is a shallow closed dome; side locks frame the face and stay under brim.
def dome(name,ma,rx,ry,rz,cy,cz,lowerfn,parent=P_HEAD,n=50,steps=20,exponent=1.0):
    v=[];f=[];n=max(32,round(n*.9));steps=max(12,round(steps*.85))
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
def hairline(t):return .613+.084*max(0,cos(t))-.025*max(0,-cos(t))
dome('Sculpted red hair crown','hair',.094,.132,.095,.652,.027,hairline,n=60,steps=22,exponent=.90)
# Thick flattened locks have curved centerlines, oblong sections and pointed tips.
# Their silhouette follows the user reference: lengthy bangs and loose wisps.
for sx in [-1,1]:
    for j in range(2):
        pts=[(sx*(.042+.014*j),.738,.072),(sx*(.069+.007*j),.716,.091),(sx*(.079+.005*j),.675-.009*j,.085-.013*j),(sx*(.080+.005*j),.628-.014*j,.069-.015*j),(sx*(.067+.006*j),.579-.018*j,.084-.014*j)]
        tube('Face-framing long red lock',pts,[(.004,.002),(.016,.006),(.013,.0055),(.009,.004),(.00045,.0004)],'hairlight' if j==0 else 'hair',P_HEAD,sides=22,steps=36)
    # outward tufts are intentional stylized swept points at temple
    pts=[(sx*.064,.709,.095),(sx*.086,.682,.079),(sx*.096,.666,.061),(sx*.109,.679,.048)]
    tube('Wind swept temple wisp',pts,[(.004,.002),(.013,.006),(.009,.005),(.0004,.0004)],'hairlight',P_HEAD,sides=12,steps=18)
    pts=[(sx*.055,.710,.100),(sx*.072,.686,.107),(sx*.079,.64,.082),(sx*.076,.602,.073),(sx*.06,.567,.085)]
    # Existing broad side-framing locks carry this silhouette without a third overlapping strip.
fringes=[
[(-.066,.749,.072),(-.055,.724,.107),(-.036,.702,.128),(-.044,.679,.125),(-.066,.657,.101)],
[(-.039,.757,.073),(-.028,.726,.111),(-.012,.705,.131),(-.021,.680,.127),(-.039,.664,.108)],
[(-.012,.759,.073),(.003,.736,.108),(.018,.712,.129),(.007,.683,.131),(-.014,.667,.119)],
[(.010,.757,.071),(.027,.731,.111),(.043,.710,.122),(.045,.684,.117),(.026,.672,.126)],
[(.037,.751,.069),(.057,.727,.097),(.071,.705,.107),(.074,.679,.100),(.064,.659,.103)]
]
for j,pts in enumerate(fringes):
    # Central fringe opens eyebrows; long temple locks keep the elegant silhouette.
    if j in (1,2,3):
        pts=pts.copy()
        pts[-1]=(pts[-1][0]+(.003 if j==2 else -.001),pts[-1][1]+.018,pts[-1][2])
        pts[-2]=(pts[-2][0],pts[-2][1]+.007,pts[-2][2])
    tube('Tapered asymmetric red bang '+str(j),pts,[(.003,.002),(.020,.008),(.019,.007),(.011,.005),(.0003,.00035)],'hairlight' if j in (0,3) else 'hair',P_HEAD,sides=24,steps=39)
# A side swept asymmetry: a longer lifted fringe on one temple. Very fine
# flyaways follow broad sculpted locks instead of spaghetti-like detached tubes.
for pts in [
    [(-.067,.719,.092),(-.095,.693,.076),(-.115,.668,.046),(-.105,.636,.035),(-.092,.621,.055)],
    [(.057,.724,.102),(.090,.697,.083),(.108,.668,.065),(.104,.630,.081),(.092,.596,.095)],
    [(.072,.700,.091),(.105,.682,.069),(.125,.672,.043),(.118,.659,.039)] ]:
    tube('Windswept tapered side lock',pts,[(.002,.002),(.013,.006),(.009,.005),(.004,.002),(.0003,.0003)] if len(pts)==5 else [(.002,.002),(.008,.004),(.005,.003),(.0002,.0003)],'hair',P_HEAD,sides=14,steps=24)
# Feathered nape under high tied ponytail, visible from third-person camera.
for sx in [-1,1]:
    for j in range(3):
        x=sx*(.012+.020*j)
        pts=[(x,.66,-.051),(x,.626,-.063),(x+sx*.009,.599,-.047),(x+sx*.016,.576-.006*j,-.035)]
        tube('Feathered nape hair lock',pts,[(.003,.003),(.010,.006),(.009,.005),(.0004,.0004)],'hair' if j%2 else 'hairdark',P_HEAD,sides=13,steps=18)
# Three fine painted copper highlight ridges follow existing hair, in matching
# warm red color (not separate high-contrast lumps).
for j,pts in enumerate(fringes[1:4]):
    pp=[(x,y+.001,z+.0042) for x,y,z in pts[1:4]]
    tube('Copper strand subtle highlight',pp,[.0003,.0018,.0002],'hairlight',P_HEAD,sides=7,steps=16,flat=.45)
# High ponytail wraps from back of crown. Curving overlapping locks and free
# tapered ends recreate the energetic red silhouette from the supplied sheet.
ell('Navy ponytail ribbon tie',(0,.706,-.070),(.031,.018,.027),'navy',P_HAIR,seg=20,rings=11)
for j in range(9):
    a=2*pi*j/9;x=.019*cos(a);z=-.075+.017*sin(a)
    phase=sin(a);tailshift=.012*cos(a)
    pts=[(x,.707,z),(x*.7+tailshift,.735,-.117+.012*phase),(x*.9+tailshift,.669,-.163+.018*phase),(x*.8+tailshift,.595,-.182+.018*phase),(x*.7+tailshift,.537+.011*cos(a),-.166+.013*phase),(x*.65+tailshift-.011,.505+.02*sin(a*2),-.124)]
    tube('Sculpted ponytail strand '+str(j),pts,[(.007,.007),(.020,.013),(.021,.017),(.019,.015),(.012,.010),(.0006,.0006)],'hairlight' if j in [0,2,5] else 'hair',P_HAIR,sides=23,steps=37)
for sx in [-1,1]:
    pts=[(sx*.022,.716,-.086),(sx*.049,.696,-.124),(sx*.053,.628,-.159),(sx*.069,.585,-.169),(sx*.049,.539,-.127)]
    tube('Ponytail outward sweep',pts,[(.006,.004),(.014,.009),(.013,.008),(.008,.006),(.0005,.0005)],'hairlight',P_HAIR,sides=20,steps=31)
# Peaked cap. The crown is asymmetric and broad as in the reference, navy
# band, black curved visor and gold piping. No military badge or name/logo.
def cap_crown():
    keys=[(.711,.092,.088,.023),(.724,.095,.092,.021),(.741,.107,.103,.020),(.755,.109,.105,.017),(.774,.098,.093,.011),(.786,.071,.067,.006),(.791,.019,.027,.003)]
    v=[];f=[];n=64;steps=24
    for j in range(steps+1):
        y=keys[0][0]+(keys[-1][0]-keys[0][0])*j/steps;w,d,cz=interpolate(keys,y)
        for i in range(n):
            t=2*pi*i/n
            v.append((w*sin(t),y+.010*cos(t),cz+d*cos(t)))
    for j in range(steps):
        for i in range(n):a=j*n+i;bb=j*n+(i+1)%n;f.append((a,a+n,bb+n,bb))
    f += [tuple(reversed(range(n))),tuple(steps*n+i for i in range(n))]
    return mesh('Tailored peaked cap crown',v,f,'helmet',P_HEAD)
cap_crown()
# Band follows cap base with slight front rise.
def cap_band():
    v=[];f=[];n=64
    for j in range(5):
        u=j/4
        for i in range(n):
            t=2*pi*i/n;v.append(((.091+.010*u)*sin(t),.704+.024*u+.010*cos(t),.022+(.089+.008*u)*cos(t)))
    for j in range(4):
        for i in range(n):a=j*n+i;bb=j*n+(i+1)%n;f.append((a,bb,bb+n,a+n))
    return mesh('Deep navy tailored hat band',v,f,'navy',P_HEAD)
cap_band()
# Sculpted black visor over forehead: true curved 3D brim, thickness and gold edge.
v=[];f=[];n=48;steps=7
for j in range(steps+1):
    u=j/steps
    for i in range(n+1):
        t=-pi/2+pi*i/n
        xx=(.091+.016*u)*sin(t);zz=.022+(.089+.073*u)*cos(t)
        # narrower at edges, bowed forward/down toward middle
        yy=.714+.010*cos(t)-.022*u*cos(t)+.003*sin(t)**2
        v.append((xx,yy,zz))
for j in range(steps):
    for i in range(n):a=j*(n+1)+i;f.append((a,a+n+1,a+n+2,a+1))
visor=mesh('Curved black leather visor',v,f,'shoe',P_HEAD)
bpy.context.view_layer.objects.active=visor;visor.select_set(True)
mo=visor.modifiers.new('Visor physical thickness','SOLIDIFY');mo.thickness=.005;bpy.ops.object.modifier_apply(modifier=mo.name);visor.select_set(False)
pts=[]
for i in range(49):
    t=-pi/2+pi*i/48;pts.append((.107*sin(t),.714-.012*cos(t)+.003*sin(t)**2,.022+.162*cos(t)))
line('Visor subtle gold edge',pts,.00165,'gold',P_HEAD,steps=60)
# Thin gold cord across front band, two real gold fasteners.
pts=[]
for i in range(49):
    t=-pi/2+pi*i/48;pts.append((.097*sin(t),.716+.010*cos(t),.022+.095*cos(t)))
line('Cap braided gold cord',pts,.0028,'gold',P_HEAD,steps=54)
for sx in [-1,1]: ell('Cap cord gold fastener',(sx*.096,.717,.028),(.006,.007,.007),'gold',P_HEAD,seg=16,rings=8)
# Original gold envelope/sakura crest — only original postal insignia.
ell('Cap enamel medallion',(0,.766,.123),(.015,.017,.005),'gold',P_HEAD,seg=24,rings=12)
bevelbox('Cap navy enamel',(0,.764,.128),(.020,.013,.003),'navy',P_HEAD,bevel=.002)
line('Cap stylized envelope',[(-.008,.768,.131),(0,.761,.132),(.008,.768,.131)],.0014,'gold',P_HEAD,steps=8)
for j in range(5):
    t=2*pi*j/5;ell('Sakura petal crest',(.010*cos(t),.778+.004*sin(t),.126),(.0033,.004,.0018),'gold',P_HEAD,seg=12,rings=7)
# Ear earrings and original high collar already sculpted; no helmet straps.
# A taller service cap opens the brow/face silhouette. Move all cap details with it.
bpy.context.view_layer.update()
for ob in [o for o in scene.objects if o.type=='MESH' and o.parent==P_HEAD and
           (any(k in o.name.lower() for k in ('cap ','visor','sakura petal crest')) or 'band' in o.name.lower())]:
    ob.location.z+=.010
# The standing rider no longer needs the previous seated lower-body deformation.
# A fuller high ponytail silhouette is readable at chase-camera distance,
# while the original hinge and sway animation remain unchanged.
bpy.context.view_layer.update()
for o in [o for o in scene.objects if o.type=='MESH' and o.parent==P_HAIR and 'ribbon' not in o.name.lower()]:
    for vtx in o.data.vertices:
        # Blender local x is world x, local z is height, local y is rearward.
        vtx.co.x *= 1.28
        vtx.co.y *= 1.22
        if vtx.co.z < 0:
            vtx.co.z *= 1.22
# Hair above the navy band remains under the crown; cap is intentionally
# broader than scalp. Crop extruding tips only above band so fringe stays visible.
bpy.context.view_layer.update()
for o in [o for o in scene.objects if o.type=='MESH' and o.parent==P_HEAD and o.data.materials and o.data.materials[0] in [M['hair'],M['hairlight'],M['hairdark']] and 'eyebrow' not in o.name.lower()]:
    world=o.matrix_world;inv=world.inverted()
    for vtx in o.data.vertices:
        q=world @ vtx.co;x,y,z=q.x,q.z,-q.y
        # Above the local visor/band lower edge, clamp hair inside crown.
        # Whole strand remains a mesh; lower red bangs and loose side locks
        # remain visible, no crimson patches protrude through the visor.
        xx=x/.090; zz=(z-.022)/.088; angle=math.atan2(xx,zz)
        rim=.704+.010*cos(angle)-.003
        if y>rim:
            q=sqrt(xx*xx+zz*zz)
            if q>.94:
                blend=max(0,min(1,(y-rim)/.006));fac=1+( .94/q-1)*blend
                vtx.co=inv @ Vector(b((x*fac,y,.022+(z-.022)*fac)))
# Consolidate per parent and material; keep vertex-colored face separate.
# Surface groups preserve palette and reduce per-object overhead/draw calls.
bpy.context.view_layer.update()
# Smooth garment junctions using union of overlapping closed meshes.
# Pocket decorations, zippers and strap remain separate detail.
for material,names,voxel in [('jacket',('Tailored jacket','Continuous jacket sleeve'),.0075),('navy',('Opaque safety shorts seat','Opaque safety shorts leg'),.0065)]:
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
for o in parts:groups[(o.parent.name, o.data.materials[0].name+(('::'+o.name) if len(o.data.materials)>1 else ''))].append(o)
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
    if 'postal_blue_twill' in name: ratio=min(.68,3400/max(1,count))
    elif 'sakura_rider_deep_navy' in name: ratio=min(.62,2600/max(1,count))
    elif 'pleated skirt' in name or 'pleated_skirt' in name:ratio=.63
    elif 'auburn_hair' in name or 'hair_highlights' in name or 'burgundy_hair' in name: ratio=.84
    elif 'gold_braid' in name: ratio=.52
    elif 'white_knee_socks' in name:ratio=.62
    elif 'loafers' in name:ratio=.75
    elif 'peaked cap crown' in name:ratio=.52
    elif 'curved black leather visor' in name:ratio=.65
    elif 'ink_knit_and_rubber' in name:ratio=min(.63,2000/max(1,count))
    elif 'helmet' in name and count>600:ratio=.62
    elif 'boot_sole' in name:ratio=.58
    elif count>800 and 'sculpted continuous face' not in name and 'skirt' not in name:ratio=.70
    if ratio<.99:
        bpy.ops.object.select_all(action='DESELECT');o.select_set(True);bpy.context.view_layer.objects.active=o
        m=o.modifiers.new('Mobile triangle budget','DECIMATE');m.ratio=ratio;m.use_collapse_triangulate=True
        bpy.ops.object.modifier_apply(modifier=m.name);o.select_set(False)
# fix face winding globally with edit mode normal recalculation for every mesh
for o in [o for o in scene.objects if o.type=='MESH']:
    bpy.context.view_layer.objects.active=o;o.select_set(True);bpy.ops.object.mode_set(mode='EDIT');bpy.ops.mesh.select_all(action='SELECT');bpy.ops.mesh.normals_make_consistent(inside=False);bpy.ops.object.mode_set(mode='OBJECT');o.select_set(False)
# GPU draw-call budget: bake original palette into vertex corner colors and
# combine opaque surfaces by roughness/metal class and actual moving pivot.
# Preserves distinct navy fabric, gold piping, red locks and hand-painted eyes.
def batch_material(name,rough,metal=0):
    m=bpy.data.materials.new(name);m.diffuse_color=(1,1,1,1);m.use_nodes=True
    p=m.node_tree.nodes.get('Principled BSDF');p.inputs['Roughness'].default_value=rough;p.inputs['Metallic'].default_value=metal;p.inputs['Specular IOR Level'].default_value=.17 if rough>.7 else .34
    v=m.node_tree.nodes.new('ShaderNodeVertexColor');v.layer_name='Palette'
    m.node_tree.links.new(v.outputs['Color'],p.inputs['Base Color']);return m
batch_mats={
 'matte':batch_material('Postal palette — matte cloth skin hair',.76),
 'smooth':batch_material('Postal palette — eyes and leather',.43,.03),
 'metal':batch_material('Postal palette — gold fittings',.45,.36),
}
smooth_mats={M[x].name for x in ('iris','irisrim','irislight','pupil','glint','white','shoe','shoeshade','coral','corallight')}
metal_mats={M[x].name for x in ('gold','metal')}
def class_for(m):return 'metal' if m.name in metal_mats else 'smooth' if m.name in smooth_mats else 'matte'
batch_groups=defaultdict(list)
for o in [o for o in scene.objects if o.type=='MESH']:
    d=o.data; original=list(d.materials)
    if original[0]==face_mat: continue
    group=class_for(original[0]);assert all(class_for(m)==group for m in original)
    src=d.color_attributes.get('Tint');tint=[tuple(c.color) for c in src.data] if src and src.domain=='POINT' else None
    a=d.color_attributes.new(name='Palette',type='FLOAT_COLOR',domain='CORNER')
    for p in d.polygons:
        matcol=tuple(original[p.material_index].diffuse_color)
        for li in p.loop_indices:
            vi=d.loops[li].vertex_index
            c=tint[vi] if tint else matcol
            q=o.matrix_world@d.vertices[vi].co;x,y,z=q.x,q.z,-q.y
            mn=original[p.material_index].name
            # Painted shape-dependent palette accents read clearly on mobile
            # with no added texture lookups for all non-face meshes.
            factor=1.0
            if 'hair' in mn.lower():
                # Broad copper sheen and layered directional strand detail.
                factor=.78+.44*exp(-((y-.700)/.044)**2)
                # Fine curved painted highlights emphasize flow along the locks,
                # not glossy blobs; color modulation survives mobile lighting.
                stripe=max(0,sin(x*263+z*74+y*38))**6
                sheen=exp(-((y-.686+.035*sin(x*19))/ .041)**2)
                amount=.28*stripe*sheen+.18*sheen
                c=tuple(c[k]*(1-amount)+col('D45A53')[k]*amount for k in range(3))+(1,)
            elif 'iris' in mn.lower():
                factor=.30+.90*max(0,min(1,(.658-y)/.019))+.04*sin(105*x+65*y)
            elif 'sclera' in mn.lower():
                factor=.91+.09*max(0,min(1,(.660-y)/.025))
            elif 'twill' in mn.lower() or 'skirt' in mn.lower():
                factor=.88+.16*exp(-((y-.31)/.25)**2)+.025*sin(x*95+y*32)
            elif 'leather' in mn.lower():
                factor=.9+.13*exp(-((y-.12)/.10)**2)+.018*sin(x*109+y*87)
            elif 'skin' in mn.lower():
                factor=.93+.07*exp(-((z-.04)/.1)**2)
            a.data[li].color=tuple(max(0,min(1,c[k]*factor)) for k in range(3))+(1,)
    if src:d.color_attributes.remove(src)
    d.color_attributes.active_color=a
    d.materials.clear();d.materials.append(batch_mats[group])
    for p in d.polygons:p.material_index=0
    batch_groups[(o.parent.name,group)].append(o)
bpy.ops.object.select_all(action='DESELECT')
for (pn,group),items in batch_groups.items():
    for o in items:o.select_set(True)
    bpy.context.view_layer.objects.active=items[0]
    if len(items)>1:bpy.ops.object.join()
    o=bpy.context.object;o.name=pn+'_'+group+'_batch';o.select_set(False)
# Small explicit loop clip: the standing rider glances and ponytail softly sways.
# Hands stay in fixed ride grip; gameplay owns whole-rider/scooter lean.
scene.render.fps=30;scene.frame_start=1;scene.frame_end=91
for frame,head_y,head_x,hair in [(1,0,0,0),(23,-1.5,1.0,2.7),(46,0,0,0),(69,1.5,-1.0,-2.7),(91,0,0,0)]:
    P_HEAD.rotation_euler=(math.radians(head_x),math.radians(1.6*sin((frame-1)/90*2*pi)),math.radians(head_y));P_HEAD.keyframe_insert('rotation_euler',frame=frame,group='RideIdle')
    P_HAIR.rotation_euler=(math.radians(hair*.6),math.radians(hair*.3),math.radians(hair));P_HAIR.keyframe_insert('rotation_euler',frame=frame,group='RideIdle')
# Natural quick blink, staggered from the head glance; local Blender Z maps to eye height.
for eye in EYE_PIVOTS:
    for f,sy in [(1,1),(39,1),(43,.035),(47,1),(79,1),(82,.045),(86,1),(91,1)]:
        eye.scale=(1,1,sy);eye.keyframe_insert('scale',frame=f,group='RideIdle')
for o in [P_HEAD,P_HAIR]+EYE_PIVOTS:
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
stats={'meshes':0,'vertices':0,'triangles':0,'material_slots':0,'materials':[],'axis':'Godot +Y up, +Z forward','hip_origin':[0,0,0],'age':25}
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
area('Warm key',(-1.6,2.3,2.7),(0,.3,0),110,(1,.92,.86),2.6)
area('Cool fill',(1.8,1.0,2.0),(0,.3,0),78,(.89,.96,1),3.0)
area('Coral rim',(0,1.8,-1.4),(0,.3,0),90,(1,.77,.72),2.2)
# Save editable .blend source after studio setup but export contains only game asset.
scene.render.engine='CYCLES';scene.cycles.samples=36;scene.cycles.use_denoising=True
scene.view_settings.view_transform='AgX';scene.view_settings.look='AgX - Medium High Contrast'
scene.render.image_settings.file_format='PNG';scene.render.resolution_percentage=100
scene.render.resolution_x=1024;scene.render.resolution_y=1024
scene.camera=camera('Portrait front',(.12,.68,2.5),(0,.662,.055),.34)
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT,'sakura_rider.blend'), compress=True)
scene.render.filepath=os.path.join(OUT,'rider_portrait.png');bpy.ops.render.render(write_still=True)
scene.camera=camera('Three-quarter body', (2.3,.63,3.3),(0,-.04,.09),1.90)
scene.render.resolution_x=950;scene.render.resolution_y=950;scene.render.filepath=os.path.join(OUT,'rider_three_quarter.png');bpy.ops.render.render(write_still=True)
scene.camera=camera('Rear suited courier',(-2.8,.50,-3.1),(0,-.04,.09),1.90)
scene.render.resolution_x=850;scene.render.resolution_y=850;scene.render.filepath=os.path.join(OUT,'rider_rear.png');bpy.ops.render.render(write_still=True)
