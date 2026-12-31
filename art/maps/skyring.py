"""Builds world/skyring.tscn and world/skyring_targets.tscn. Run from the project folder.
Everything is described for the red end (+Z) and turned by 180 degrees for blue."""
import math
WALL=(.62,.63,.65); PALE=(.74,.78,.83); YEL=(.80,.71,.40); TAN=(.72,.62,.48); BLU=(.45,.6,.7); GRN=(.50,.62,.50); SURF=(.40,.62,.72)
RED=(.70,.45,.41); NAVY=(.41,.52,.71); REDL=(.76,.60,.56); NAVYL=(.57,.64,.77); REDF=(.56,.47,.46); NAVYF=(.45,.49,.57); FLOOR=(.50,.51,.53)
X,Z=30,54; HIGH=37; LOW=12
HOOP=(0,11.6,37); DECK=3.9; EYRIE=12.6
out=[]; groups=[]; names=set()
f=lambda v:', '.join(f'{round(x,3):g}' for x in v)
turn=lambda a:((a+180)%360)-180
def group(g):
    if g not in groups: groups.append(g); out.append(f'[node name="{g}" type="Node3D" parent="."]\n')
def node(g,n,p,ry,script,props):
    group(g); assert (g,n) not in names,(g,n); names.add((g,n))
    pos=f'position = Vector3({f(p)})\n' if any(p) else ''
    out.append(f'[node name="{n}" type="StaticBody3D" parent="{g}"]\n{pos}rotation_degrees = Vector3(0, {turn(ry):g}, 0)\nscript = ExtResource("{script}")\n'+''.join(f'{k} = {v}\n' for k,v in props))
def add(g,n,p,size,c,ry=0,ramp=False): node(g,n,p,ry,'2',[('kind',int(ramp)),('size',f'Vector3({f(size)})'),('color',f'Color({f(c)}, 1)')])
other={RED:NAVY,REDL:NAVYL,REDF:NAVYF}
def two(g,n,p,size,c,ry=0,ramp=False):
    x,y,z=p; add(g,n+'S',p,size,c,ry,ramp); add(g,n+'N',(-x,y,-z),size,other.get(c,c),ry+180,ramp)
def box(g,n,x0,x1,y0,y1,z0,z1,c): two(g,n,((x0+x1)/2,y0,(z0+z1)/2),(x1-x0,y1-y0,z1-z0),c)
def launch(g,n,p,ry,w,h,c,top=.4):
    x,y,z=p
    for e,q,r,k in (('S',p,ry,c),('N',(-x,y,-z),ry+180,other.get(c,c))):
        node(g,n+e,q,r,'launch',[('width',f'{w:g}'),('height',f'{h:g}'),('top',f'{top:g}'),('color',f'Color({f(k)}, 1)')])
def surf(g,n,pts,w,h,c):
    line=f([v for q in pts for v in q])
    for e,r in (('S',0),('N',180)): node(g,n+e,(0,0,0),r,'surf',[('line',f'PackedVector3Array({line})'),('side_width',f'{w:g}'),('side_height',f'{h:g}'),('color',f'Color({f(c)}, 1)')])
def gable(g,n,x,y,z,w,d,h,c):
    "A roof too steep to stand on, so that nobody can wait up there."
    two(g,n+'A',(x,y,z+d/4),(w,h,d/2),c,0,True); two(g,n+'B',(x,y,z-d/4),(w,h,d/2),c,180,True)

# --- Shell: solid and high, because nothing else stops the core ---
g='Shell'; M=3
box(g,'FloorEnd',-X,X,-1,0,18,Z,REDF)
box(g,'FloorMid',-X,X,-1,0,M,18,FLOOR); box(g,'FloorSide',M,X,-1,0,-M,M,FLOOR)
add(g,'FloorKickoff',(0,-1,0),(2*M,1,2*M),YEL)
for n,y,h,c,ce in (('',0,LOW,WALL,RED),('Top',LOW,HIGH-LOW,PALE,PALE)):
    if n: box(g,'WallSide'+n,X,X+1,y,y+h,-Z-1,Z+1,c)
    box(g,'WallEnd'+n,-X,X,y,y+h,Z,Z+1,ce)

box(g,'WallSideMid',X,X+1,0,LOW,-18,18,WALL)
for n,x in (('East',X),('West',-X-1)): box(g,'WallSideEnd'+n,x,x+1,0,LOW,18,Z+1,REDL)

# --- Goal: a court around the ring, with a kicker in front and one behind ---
g='Goal'; zh=HOOP[2]; F=zh-4.2; B=zh+4.2
box(g,'FrontDeck',-11,11,DECK-.4,DECK,20,F,REDL)
two(g,'WayUp',(0,0,15.3),(8,DECK,9.4),REDL,180,True)
two(g,'WayUpEast',(15.5,0,25),(5,DECK,9),REDL,90,True)
for i,(x,z) in enumerate(((-10,21.2),(10,21.2),(-10,F-1),(10,F-1),(-5.2,25.5),(5.2,25.5))): two(g,f'Leg{i}',(x,0,z),(1,DECK-.4,1),WALL)
box(g,'RailWest',-11,-10.6,DECK,DECK+1,27,F,RED); box(g,'RailEast',10.6,11,DECK,DECK+1,28.4,F,RED)
box(g,'CoverWest',-10.4,-8.4,DECK,DECK+1.1,24.6,25.2,RED); box(g,'CoverEast',5.2,8.2,DECK,DECK+1.1,20.2,20.8,RED)
launch('Launch','Front',(0,DECK,F),180,6,3,RED)
box(g,'BackDeck',-7,7,DECK-.4,DECK,B,Z,REDL)
two(g,'BackWayEast',(12,0,51),(5.6,DECK,10),REDL,90,True); two(g,'BackWayWest',(-12,0,51),(5.6,DECK,10),REDL,-90,True)
launch('Launch','Back',(0,DECK,B),0,6,3,RED)
for s,n in ((-1,'West'),(1,'East')):
    two(g,'Bastion'+n,(s*9,0,zh),(4,5.2,4),RED); launch('Launch','Bastion'+n,(s*11,0,zh),90*s,4,3.4,REDL,.05)
    two(g,'Gate'+n,(s*6.2,0,43.8),(1.4,19.4,1.4),RED); gable(g,f'GateRoof{n}',s*6.2,19.4,43.8,1.4,1.4,1.4,RED)
two(g,'Crown',(0,13,43.8),(11,6.4,1),RED); gable(g,'CrownRoof',0,19.4,43.8,11,1,1.2,RED)
two(g,'Eave',(0,14.6,30),(7,2,2),YEL); gable(g,'EaveRoof',0,16.6,30,7,2,1.8,YEL)

# --- Works: two floors and cover, on the left as you attack ---
g='Works'
box(g,'Floor',-26,-14,DECK-.4,DECK,9,31,TAN); box(g,'Bridge',-14,-11,DECK-.4,DECK,22,26,TAN)
two(g,'StairsUp',(-23,0,5),(6,DECK,8),TAN,180,True)
two(g,'StairsBack',(-17,0,35),(4,DECK,8),TAN,0,True)
box(g,'InnerLow',-14.4,-14,0,DECK-.4,9,15,WALL); box(g,'InnerFar',-14.4,-14,0,DECK-.4,19,24,WALL)
box(g,'WindowLow',-14.4,-14,DECK,DECK+1,15.2,21,WALL); box(g,'WindowPostB',-14.4,-14,DECK,DECK+3,18.6,20.6,WALL)
box(g,'Divider',-21,-18.4,0,DECK-.4,14.6,15,WALL); box(g,'DividerB',-26,-22.8,0,DECK-.4,22,22.4,WALL)
two(g,'CrateA',(-17,0,20.5),(2.4,1.3,2),BLU); two(g,'CrateB',(-23.5,0,26.5),(2,2,2),BLU)
two(g,'CrateC',(-18.5,DECK,14),(2.4,1.3,2.4),BLU); two(g,'CrateD',(-22,DECK,22.5),(3,2.2,1.2),BLU); two(g,'CrateE',(-16.5,DECK,29),(1.4,1.2,2.6),BLU)
for i,(x,z) in enumerate(((-25.3,30.4),(-14.6,30.4),(-20,30.4))): two(g,f'Post{i}',(x,0,z),(.8,DECK-.4,.8),WALL)
# The long way up along the wall, to a deck above the middle.
two(g,'Rampart',(-28,0,21),(4,EYRIE,30),REDL,0,True)
box(g,'Eyrie',-30,-22,EYRIE-.6,EYRIE,-4,6,TAN); box(g,'EyrieRail',-30,-22.6,EYRIE,EYRIE+1,5.6,6,WALL) if 0 else None
two(g,'EyrieLegA',(-22.7,0,-3.3),(1,EYRIE-.6,1),WALL); two(g,'EyrieLegB',(-29.4,0,-3.3),(1,EYRIE-.6,1),WALL)

# --- The three ways through the air ---
g='HighRun'
def slab(n,a,b,y,h,c,g='HighRun'):
    "An upright wall from a to b, seen from above."
    dx,dz=b[0]-a[0],b[1]-a[1]; L=math.hypot(dx,dz); ry=math.degrees(math.atan2(dx,dz)); x,z=(a[0]+b[0])/2,(a[1]+b[1])/2
    two(g,n,(x,y,z),(.5,h,L),c,ry)
    for e,k in (('A',1),('B',-1)): two(g,n+'Roof'+e,(x+k*.125*dz/L,y+h,z-k*.125*dx/L),(L,.4,.25),c,ry+90*k,True)
W0,W1=(-13.9,16.8),(-5.9,33); slab('Wall',W0,W1,6.8,5.8,GRN)
two(g,'WallLegA',(-13.6,DECK,17.4),(.5,3.2,.5),GRN); two(g,'WallLegB',(-6.4,DECK,32),(.5,3.2,.5),GRN)
P=-12.4
two(g,'Perch',(P,0,0),(4,DECK,4),TAN); two(g,'PerchUp',(P,0,-6),(4,DECK,8),TAN,180,True)
box(g,'Road',P-2,P+2,DECK-.4,DECK,2,15,TAN); box(g,'RoadLink',-14,P-2,DECK-.4,DECK,9,12.6,TAN)
box(g,'RoadBend',P+2,-6,DECK-.4,DECK,9,20,TAN); two(g,'RoadBendLeg',(-6.7,0,9.7),(.8,DECK-.4,.8),WALL)
two(g,'RoadRail',(P+1.8,DECK,3),(.4,1,6),WALL); two(g,'RoadLeg',(P-.6,0,14.4),(.8,DECK-.4,.8),WALL)
launch('Launch','Run',(P,DECK,14.8),180,3.6,2.4,GRN)
def smooth(p,n):
    "Catmull-Rom through the points."
    r=[]; q=[tuple(2*a-b for a,b in zip(p[0],p[1]))]+p+[tuple(2*a-b for a,b in zip(p[-1],p[-2]))]
    for i in range(1,len(q)-2):
        for k in range(n):
            t=k/n; r.append(tuple(.5*(2*b+(c-a)*t+(2*a-5*b+4*c-d)*t*t+(-a+3*b-3*c+d)*t**3) for a,b,c,d in zip(*q[i-1:i+3])))
    return r+[p[-1]]
RIDGE=[(25,13.8,4.2),(24.4,12.2,9),(21.8,9.8,15),(16.8,9,20.5),(11.2,10.2,25.8),(7,12.6,31.6)]
surf('Surf','Ridge',smooth(RIDGE,5),3.2,4.6,SURF)
for i,(x,z,h) in enumerate(((24.4,10.5,6.6),(16.4,20.9,4))): two('Surf',f'RidgeLeg{i}',(x,0,z),(1,h+.4,1),WALL)

# --- Fast lane: wide, flat, for hopping. On the right as you attack ---
g='FastLane'
for i,(x,z) in enumerate(((17,8),(21,13.5),(26.2,17.6),(23,26),(27.4,32))): two(g,f'Hop{i}',(x,0,z),(3.4,.5,3.4),YEL)
launch('Launch','Lane',(X,0,25),-90,8,4,SURF,.05)
two(g,'CrateA',(18,0,31.5),(3,1.4,1.4),BLU)
two(g,'CornerWallWest',(-21,0,43),(5,2.6,.6),RED); two(g,'CornerWallEast',(21,0,43),(5,2.6,.6),RED)
two(g,'CornerCrateWest',(-26,0,48),(2.4,1.4,2.4),BLU); two(g,'CornerCrateEast',(26,0,48),(2.4,1.4,2.4),BLU)

# --- Middle: open around the core, cover at the same distance from both ---
g='Middle'
two(g,'LowA',(5.5,0,6.6),(3,1.1,.6),WALL); two(g,'LowB',(-8.6,0,3.8),(.6,1.1,3),WALL)
two(g,'Pillar',(9.2,0,4.4),(1.4,3.4,1.4),YEL)
g='Grapple'; FL=(1.5,1,1.5)
two(g,'FloatMid',(11,16,0),FL,YEL); two(g,'FloatWay',(3,16,14),FL,YEL); two(g,'FloatWorks',(-19,13,16),FL,YEL)
two(g,'FloatLane',(20,13,32),FL,YEL); two(g,'FloatCornerW',(-17,13,46),FL,YEL); two(g,'FloatCornerE',(17,13,46),FL,YEL)

neg=lambda p:(-p[0],p[1],-p[2]); both=lambda l:l+[neg(p) for p in l]; up=lambda l:[(p[0],p[1]+.05,p[2]) for p in l]
v=lambda l:'Array[Vector3](['+', '.join(f'Vector3({f(p)})' for p in l)+'])'
home=[(-8.4,DECK,32),(8.4,DECK,32),(8.2,0,33.8),(-12.6,0,31),(-17.5,0,27.5),(20,0,25.6)]
spawns=both([(-8.4,DECK,31),(0,DECK,50),(23,0,46),(-23,0,46),(-19,0,18),(-19.6,DECK,27),(24,0,29.5),(20,0,4)])
hills=[(0,0,0),(0,DECK,24),(0,DECK,-24),(-19.5,DECK,18),(19.5,DECK,-18)]
flag=(0,0,zh)
head=f'''[gd_scene format=3]

[ext_resource type="PackedScene" path="res://world/test_rig.tscn" id="1"]
[ext_resource type="Script" path="res://world/graybox_block.gd" id="2"]
[ext_resource type="Script" path="res://world/sky_walls.gd" id="sky"]
[ext_resource type="Script" path="res://world/match_points.gd" id="points"]
[ext_resource type="Script" path="res://world/launch_ramp.gd" id="launch"]
[ext_resource type="Script" path="res://world/surf_ramp.gd" id="surf"]
[ext_resource type="Script" path="res://world/core_hoop.gd" id="hoop"]

[node name="Skyring" type="Node3D"]

[node name="TestRig" parent="." instance=ExtResource("1")]
position = Vector3(0, {DECK+.05:g}, 24)

[node name="MatchPoints" type="Node3D" parent="."]
script = ExtResource("points")
spawns = {v(up(spawns))}
home_spawns_1 = {v(up(home))}
home_spawns_2 = {v(up([neg(p) for p in home]))}
hills = {v(hills)}
flag_1 = Vector3({f(flag)})
flag_2 = Vector3({f(neg(flag))})
core_start = Vector3(0, 0, 0)

'''
rings=''.join(f'\n[node name="Hoop{n}" type="StaticBody3D" parent="."]\nposition = Vector3({f(p)})\nscript = ExtResource("hoop")\nteam = {t}\nradius = 2.75\n' for n,p,t in (('Red',HOOP,1),('Blue',neg(HOOP),2)))
tail=f'\n[node name="SkyWalls" type="StaticBody3D" parent="."]\nscript = ExtResource("sky")\nhalf_size = Vector2({X+1}, {Z+1})\n'
open('world/skyring.tscn','w',newline='\n').write(head+'\n'.join(out)+rings+tail)
t='''[gd_scene format=3]

[ext_resource type="PackedScene" path="res://world/target_dummy.tscn" id="1"]
[ext_resource type="PackedScene" path="res://world/shooting_dummy.tscn" id="2"]

[node name="Targets" type="Node3D"]
'''
for n,p,res,extra in (('Stationary',(-4,.01,8),1,''),('Strafing',(22,.01,6),1,'strafes = true\n'),('Shooting',(0,DECK+.01,-24),2,'rotation_degrees = Vector3(0, 180, 0)\n')):
    t+=f'\n[node name="{n}" parent="." instance=ExtResource("{res}")]\nposition = Vector3({f(p)})\n{extra}'
open('world/skyring_targets.tscn','w',newline='\n').write(t)
print(len(names),'blocks')
