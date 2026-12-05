"""Rebuild the authored zoo scene and its procedural texture/sign assets."""
from pathlib import Path
import math, random
from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[2]
ASSETS = ROOT/'worldsrc/assets/vfx_zoo'
NATIVE = ROOT/'base/textures/vfx_zoo'
ASSETS.mkdir(parents=True, exist_ok=True)
NATIVE.mkdir(parents=True, exist_ok=True)

# Analytic masks, not borrowed art. Keep the same textures in the editor project
# and runtime; particle definitions reference the stable native paths.
random.seed(1729)
lobes = [(random.uniform(-.5,.5),random.uniform(-.5,.5),random.uniform(.16,.38)) for _ in range(18)]
for kind in ('glow','smoke','flame','ring','spark'):
    image=Image.new('RGBA',(128,128))
    for j in range(128):
        for i in range(128):
            x,y=(i-63.5)/63.5,(j-63.5)/63.5
            r=math.hypot(x,y)
            if kind=='glow': a=max(0,math.exp(-r*r*6)-math.exp(-6))
            elif kind=='ring': a=math.exp(-((r-.68)/.045)**2)*.9
            elif kind=='spark': a=math.exp(-(x*x*18+y*y*4))*max(0,1-r*r)
            elif kind=='smoke':
                cloud=sum(math.exp(-((x-lx)**2+(y-ly)**2)/(w*w)) for lx,ly,w in lobes)
                a=min(1,cloud*.48)*max(0,1-r*r)**.65
            else:
                width=.12+.32*(y+1)/2
                center=.09*math.sin(y*9)+.04*math.sin(y*21)
                a=math.exp(-((x-center)/width)**2*2)*max(0,1-y*y)**.8
            image.putpixel((i,j),(255,255,255,int(255*max(0,min(1,a)))))
    image.save(ASSETS/(kind+'.png'))
    image.save(NATIVE/(kind+'.png'))

fontpath='C:/Windows/Fonts/arialbd.ttf'
font=ImageFont.truetype(fontpath,65)
small=ImageFont.truetype('C:/Windows/Fonts/arial.ttf',25)
stations=[('01','EXPLOSION','Flash / fireball / debris / smoke',(255,149,61),-18),
          ('02','CHARGE ORB','Juliet-inspired core / halo / wake',(73,215,255),-6),
          ('03','BULLET IMPACT','GoldSrc-style flash / sparks / dust',(255,214,117),6),
          ('04','FIRE','Flame tongues / embers / rising smoke',(255,103,58),18)]
for number,title,subtitle,color,x in stations:
    img=Image.new('RGB',(1024,256),(17,23,31)); d=ImageDraw.Draw(img)
    d.rectangle((0,0,12,256),fill=color)
    d.text((36,24),number,fill=color,font=small)
    d.text((36,62),title,fill=(236,242,246),font=font)
    d.text((39,169),subtitle,fill=(161,182,195),font=small)
    d.text((795,25),'LIVE / LOOP',fill=color,font=small)
    img.save(ASSETS/('sign_'+number+'.png'))

ext=['[ext_resource type="Script" path="res://addons/stiletto_tools/nodes/world.gd" id="world"]',
     '[ext_resource type="Script" path="res://addons/stiletto_tools/nodes/mesh.gd" id="mesh"]',
     '[ext_resource type="Script" path="res://addons/stiletto_tools/nodes/entity.gd" id="entity"]']
sub=[]; nodes=[]; serial=0
def vec(v): return 'Vector3(%s)'%', '.join(map(str,v))
def material(name,color,unlit=False):
    sub.append('[sub_resource type="StandardMaterial3D" id="%s"]\nalbedo_color = Color(%s, 1)\n%s'%(name,', '.join(map(str,color)),'shading_mode = 0\n' if unlit else ''))
def box(name,pos,size,mat,collision=True):
    global serial
    serial+=1; mid='mesh_'+str(serial)
    sub.append('[sub_resource type="BoxMesh" id="%s"]\nsize = %s\nmaterial = SubResource("%s")\n'%(mid,vec(size),mat))
    nodes.append('[node name="%s" type="MeshInstance3D" parent="."]\nposition = %s\nmesh = SubResource("%s")\nscript = ExtResource("mesh")\nexport_mode = %d\n'%(name,vec(pos),mid,0 if collision else 1))
def entity(name,classname,pos,props=None,rotation=None):
    values=',\n'.join('"%s": "%s"'%(k,v) for k,v in (props or {}).items())
    nodes.append('[node name="%s" type="Node3D" parent="."]\nposition = %s\n%sscript = ExtResource("entity")\nclassname = "%s"\nentity_id = "%s"\nproperties = Dictionary[String, String]({%s})\n'%(name,vec(pos),('rotation_degrees = '+vec(rotation)+'\n') if rotation else '',classname,name,values))
material('floor',(.28,.32,.38)); material('wall',(.18,.21,.26)); material('plinth',(.35,.4,.46))
material('grid',(.2,.28,.34),True)
box('Floor',(0,-.3,3),(50,.6,34),'floor')
box('BackWall',(0,4,-10),(50,8,.5),'wall')
box('LeftWall',(-25,2,3),(.5,4,34),'wall');box('RightWall',(25,2,3),(.5,4,34),'wall')
for i in range(-24,25,3): box('GridX'+str(i).replace('-','N'),(i,.015,3),(.02,.012,32),'grid',False)
for i in range(-12,20,3): box('GridZ'+str(i).replace('-','N'),(0,.015,i),(49,.012,.02),'grid',False)
for number,title,subtitle,color,x in stations:
    mat='accent_'+number;material(mat,tuple(c/255 for c in color),True)
    box('Platform'+number,(x,.25,-3),(9,.5,8),'plinth')
    box('FrontStrip'+number,(x,.515,1),(9,.025,.07),mat,False)
    box('BackStrip'+number,(x,.515,-7),(9,.025,.07),mat,False)
    box('LeftStrip'+number,(x-4.5,.515,-3),(.07,.025,8),mat,False)
    box('RightStrip'+number,(x+4.5,.515,-3),(.07,.025,8),mat,False)
    ext.append('[ext_resource type="Texture2D" path="res://assets/vfx_zoo/sign_%s.png" id="sign_%s"]'%(number,number))
    sub.append('[sub_resource type="StandardMaterial3D" id="signmat_%s"]\nshading_mode = 0\nalbedo_texture = ExtResource("sign_%s")\n'%(number,number))
    sub.append('[sub_resource type="QuadMesh" id="signmesh_%s"]\nsize = Vector2(9, 2.25)\nmaterial = SubResource("signmat_%s")\n'%(number,number))
    nodes.append('[node name="Sign%s" type="MeshInstance3D" parent="."]\nposition = %s\nmesh = SubResource("signmesh_%s")\nscript = ExtResource("mesh")\nexport_mode = 1\n'%(number,vec((x,5.4,-9.65)),number))
    box('Pedestal'+number,(x,.75,-3),(2,.5,2),'wall')
    entity('zoo_'+{'01':'explosion','02':'energy','03':'impact','04':'fire'}[number],'info_particle_system',(x,1.25 if number!='02' else 2.6,-3),
           {'effect_name':'vfx_zoo.'+{'01':'explosion','02':'energy','03':'impact','04':'fire'}[number], 'start_active':'1','interval':{'01':'4','02':'0.05','03':'1.25','04':'0.055'}[number],'spawncount':'1'},
           (0,180,0) if number=='03' else (-90,0,0))
box('ImpactTarget',(6,1.6,-3.2),(2.6,2.1,.22),'plinth')
# Spawn looks toward the displays (Godot -Z / FTE +Y).
for name,kind,pos in [('spawn_single','info_player_start',(0,1.5,14)),('spawn_a','info_player_deathmatch',(0,1.5,14)),('spawn_b','info_player_deathmatch',(2,1.5,14))]: entity(name,kind,pos)
sub.append('[sub_resource type="Environment" id="environment"]\nbackground_mode = 1\nbackground_color = Color(0.025, 0.035, 0.055, 1)\nambient_light_source = 2\nambient_light_color = Color(0.8, 0.85, 1, 1)\nambient_light_energy = 1.0\n')
nodes.append('[node name="WorldEnvironment" type="WorldEnvironment" parent="."]\nenvironment = SubResource("environment")\n')
nodes.append('[node name="Sun" type="DirectionalLight3D" parent="."]\nrotation_degrees = Vector3(-55, -25, 0)\nlight_color = Color(0.62, 0.75, 1, 1)\nlight_energy = 0.65\n')
root='[node name="VFXZoo" type="Node3D"]\nscript = ExtResource("world")\nmap_name = "vfx_zoo"\ntitle = "Stiletto VFX Zoo / 01"\nmap_script = "res://maps/vfx_zoo.qc"\n'
(ROOT/'worldsrc/maps/vfx_zoo.tscn').write_text('[gd_scene format=3]\n\n'+'\n'.join(ext)+'\n\n'+'\n'.join(sub)+'\n'+root+'\n'+'\n'.join(nodes))
print('Created vfx_zoo.tscn, signs and native particle masks.')
