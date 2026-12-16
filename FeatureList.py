# SPDX-License-Identifier: GPL-3.0-only
from reportlab.pdfgen.canvas import Canvas
from reportlab.pdfbase import pdfmetrics as font
from reportlab.pdfbase.ttfonts import TTFont
from reportlab.lib.colors import HexColor as C
from pathlib import Path
import sys
for name,num in [('Reg',0),('Bold',1),('Med',10),('Light',7)]:
    font.registerFont(TTFont(name,'/System/Library/Fonts/HelveticaNeue.ttc',subfontIndex=num))
W,H=1200,750
ink='#1c1c20';gray='#585960';purple='#5841cf';paper='#f3f4f7';white='#ffffff'
def text(x,y,s,sz=18,face='Reg',color=ink,center=False):
    c.setFont(face,sz);c.setFillColor(C(color))
    (c.drawCentredString if center else c.drawString)(x,H-y,s)
def card(x,y,w,h,color=white,r=24):
    c.setFillColor(C(color));c.roundRect(x,H-y-h,w,h,r,fill=1,stroke=0)
def mask(x,y,w,h,r=24):
    c.saveState();p=c.beginPath();p.roundRect(x,H-y-h,w,h,r);c.clipPath(p,stroke=0)
def grad(x,y,w,h,colors,r=24):
    mask(x,y,w,h,r);c.linearGradient(x,H-y,x+w,H-y-h,[C(col) for col in colors]);c.restoreState()
def mark(x,y,s):
    grad(x,y,s,s,['#745dc7','#46378f','#1c174d'],s*.23)
    c.saveState();c.translate(x,H-y);c.scale(s/100,-s/100)
    c.setLineCap(1);c.setLineJoin(1)
    c.setStrokeColor(C('#ffdf94'));c.setLineWidth(3.7)
    for t in [36,43,57,64]:
        c.line(t,31,t,68-abs(t-50)*0.34)
    c.setStrokeColor(C('#fff5dc'));c.setLineWidth(4.6)
    c.line(50,15,50,69);c.line(27,29,73,29)
    p=c.beginPath()
    p.moveTo(32,16);p.curveTo(10,31,15,63,39,72)
    p.curveTo(44,74,48,78,50,82)
    p.curveTo(52,78,56,74,61,72);p.curveTo(85,63,90,31,68,16)
    p.curveTo(71,23,72,31,72,39)
    p.curveTo(72,55,60,62,50,62)
    p.curveTo(40,62,28,55,28,39);p.curveTo(28,31,29,23,32,16);p.close()
    c.clipPath(p,stroke=0);c.linearGradient(30,20,69,80,[C('#fff0c3'),C('#ffc260'),C('#fff0ae')])
    c.restoreState()
if 'icon' in sys.argv:
    H=1024;c=Canvas('.build/mark.pdf',pagesize=(1024,1024))
    mark(100,100,824);c.showPage();c.save();sys.exit()
def para(x,y,s,w,sz=17,lh=23):
    lines=[];line=''
    for word in s.split():
        t=(line+' '+word).strip()
        if font.stringWidth(t,'Reg',sz)>w:lines.append(line);line=word
        else:line=t
    lines.append(line)
    for i,l in enumerate(lines):text(x,y+i*lh,l,sz,'Reg',gray)
    return len(lines)
def pic(file,x,y,w,h,r=14):
    mask(x,y,w,h,r);c.drawImage(file,x,H-y-h,width=w,height=h,mask='auto');c.restoreState()
def line(x,y,xx,yy,col,width=1):
    c.setStrokeColor(C(col));c.setLineWidth(width);c.setLineCap(1);c.line(x,H-y,xx,H-yy)
def poster():
    card(0,0,W,H,'#eeeef2',0)
    grad(284,18,632,510,['#dedaef','#f9f8ff','#d4d9fa'])
    mark(480,44,57);text(553,92,'Asaph',56,'Bold')
    text(600,129,'Presentation software for churches.',21,'Med','#494457',True)
    card(311,161,578,359,'#bebed3',14)
    pic('Asaph-Console.png',311,154,578,360,13)
    card(18,18,252,248)
    text(144,63,'Service playlists',23,'Bold',ink,True)
    for i,t in enumerate(['Welcome','Worship','Message']):
        y=88+i*52
        card(35,y,218,44,'#e9e6ff' if i==1 else '#f6f6f8',11)
        text(50,y+28,'0'+str(i+1),16,'Bold',purple if i==1 else '#76767c')
        text(85,y+28,t,17,'Med',purple if i==1 else ink)
        if i==1:
            p=c.beginPath();p.moveTo(226,H-y-16);p.lineTo(236,H-y-22);p.lineTo(226,H-y-28);p.close();c.setFillColor(C(purple));c.drawPath(p,fill=1,stroke=0)
    grad(18,280,252,248,['#221644','#413499','#6450d4'])
    text(144,329,'Offline Bible',23,'Bold',white,True)
    text(144,420,'WEB',55,'Bold','#a5f5de',True)
    text(144,498,'66 books',16,'Med',white,True)
    card(930,18,252,248,'#14151b')
    text(1056,61,'Cue first',24,'Bold',white,True)
    for i,(label,col) in enumerate([('Program','#6be9c8'),('Cued','#ffcc68')]):
        y=88+74*i
        card(952,y,208,62,col,11);card(954,y+2,204,58,'#20222a',9)
        text(1005,y+38,label,19,'Med',col)
        c.setFillColor(C(col));c.circle(980,H-y-31,6,stroke=0,fill=1)
    grad(930,280,252,248,['#fafaff','#f0fbfc'])
    text(1056,327,'Screen layouts',23,'Bold',ink,True)
    for i,(title,col) in enumerate([('Audience','#6742dc'),('Stream','#047863'),('Stage','#326dcc')]):
        y=355+i*50
        card(961,y,43,29,col,5);card(964,y+3,37,23,white,3)
        if i==1:card(969,y+17,27,5,col,1)
        elif i==0:card(969,y+10,27,8,col,2)
        else:
            for z in [9,17]:card(969,y+z,27,4,col,1)
        text(1020,y+21,title,20,'Med')
    card(18,542,280,190)
    text(158,585,'Slide design',22,'Bold',ink,True)
    text(158,675,'Aa',83,'Bold',purple,True)
    for x in [82,234]:
        line(x,613,x,685,purple,1.2)
        for y in [613,685]:card(x-4,y-4,8,8,purple,2)
    grad(312,542,282,190,['#0a234e','#065066','#442884'])
    text(453,585,'Motion backgrounds',21,'Bold',white,True)
    import math
    mask(312,542,282,190)
    for i in range(30):
        pts=[(x,H-(665+24*math.sin((x-312)/49+i*.051)+i*1.36)) for x in range(310,600,2)]
        p=c.beginPath();p.moveTo(*pts[0])
        for pt in pts[1:]:p.lineTo(*pt)
        c.setStrokeColor(C('#88e6ff'));c.setStrokeAlpha(.8-i*.018);c.setLineWidth(.85);c.drawPath(p)
    c.restoreState()
    card(608,542,282,190)
    text(749,585,'Countdowns',22,'Bold',ink,True)
    text(749,674,'05:00',67,'Med','#b84b09',True)
    card(904,542,278,190)
    text(1043,585,'Backup and restore',22,'Bold',ink,True)
    c.setStrokeColor(C('#078060'));c.setLineWidth(7);c.arc(1004,H-697,1082,H-619,139,309)
    line(1014,625,1014,643,'#078060',6);line(1014,643,1031,641,'#078060',6)
    line(1043,636,1043,659,'#078060',6);line(1043,659,1058,667,'#078060',6)
    c.showPage()
def details(n,title,sections):
    card(0,0,W,H,white,0);mark(52,39,34);text(98,64,'Asaph',23,'Bold')
    text(193,63,'by Radiant Eternity',15,'Med',gray)
    text(975,62,'FEATURES     /     0'+str(n),14,'Bold',gray)
    text(50,150,title,52,'Bold')
    for col,(heading,items) in enumerate(sections):
        x=52+col*373
        text(x,219,heading,23,'Bold',purple)
        line(x,238,x+340,238,'#d8d8df',1)
        for j,(label,desc) in enumerate(items):
            y=278+j*112
            text(x,y,label,19,'Bold')
            count=para(x,y+26,desc,333,17,22)
            if count>3:print('long:',label,count)
    c.showPage()
c=Canvas('Asaph Features.pdf',pagesize=(W,H),pageCompression=1)
c.setTitle('Asaph • Features for the church media booth');c.setAuthor('Radiant Eternity')
poster()
details(2,'Prepare the service.',[
('Playlists and songs',[
('Weekly playlists','Create, name or duplicate a service. Each week keeps its own order and shares songs with the library.'),
('Song library','Search by title, add a song more than once and move it up or down in the service.'),
('OnSong sets','Match a pasted list of titles or import numbered text charts and ZIP files. Review lyrics and order before adding.'),
('SongSelect lyrics','Open SongSelect in a browser. Import an authorized text file or paste lyrics. Check credits and reporting separately.')]),
('Scripture and slides',[
('Offline Bible','Search the World English Bible by reference, phrase or keyword without internet access.'),
('Scripture formatting','Split long verses across slides with references and translation labels. Preview Audience and Stream layouts.'),
('Visual editor','Move and resize text and images. Choose a font, alignment, size and color. Undo and redo design changes.'),
('Reusable styles','Save typography, theme and logo together. Add a caption or picture to a single slide.')]),
('Files and media',[
('ProPresenter import','Read text and section labels from supported .pro files. Review arrangements. Linked media and builds stay separate.'),
('Guest presentations','Turn up to 150 unlocked PDF pages into still slides. Export PowerPoint or Keynote to PDF first.'),
('Media bin','Import local images and videos. Search thumbnails, mark favorites and group files into collections.'),
('Motion backgrounds','Loop muted video behind lyrics. Adjust the dimmer for readability or pause the motion as the song continues.')])])
details(3,'Run the service.',[
('Presentation controls',[
('Direct click','Choose a presentation on the left, then click a slide to show it. Switch between large slides, small slides and a text list.'),
('Cue first','Click a slide or use the arrow keys to preview it privately. Press Space or Take slide to put it in Program.'),
('Program preview','Check the current Audience, Stream or Stage view. See the next slide or review the one you have cued.'),
('Clear all screens','Escape clears the program and stops music, video and timers. Leave text fields first so the shortcut reaches Asaph.')]),
('Sound and timing',[
('Countdowns','Set a title and duration for the audience. The countdown holds at zero and clears the Stream feed.'),
('Speaker timer','Show the time remaining on stage while advancing slides. One timer or automatic loop runs at a time.'),
('Announcement loops','Cycle through one presentation at a chosen interval. Selecting a slide for Program ends the loop.'),
('Music and video sound','Play, pause, seek or repeat music. Standalone clips can play with sound through the Mac’s selected audio output.')]),
('Live graphics',[
('Independent layers','Hide the words while the background continues. Control logos, captions, the Stream feed and the stage view separately.'),
('Output presets','Choose Worship, Prayer, Sermon or Lyrics only. Save your own combination of layers and transition timing.'),
('Transitions','Cut or fade between still slides. Stage cues and Monitor 3G video changes use direct cuts.'),
('Private media preview','Check a photo or video without changing Program. Show sends it to the audience. Add to playlist saves it for later.')])])
details(4,'Screens and safeguards.',[
('Display views',[
('Audience','Full-screen lyrics, Scripture, photos and video. The audience layout also feeds the main TVs through Monitor 3G.'),
('Stream lower thirds','White words on black for luma keying. Choose the extended HDMI display and configure the key on the switcher.'),
('Stage','Show the current and next slide with a clock or speaker timer. A separate extended display is required.'),
('Rehearsal','Start with external outputs closed. Practice in Program while the toolbar shows Outputs off.')]),
('Booth connections',[
('Operator display','Keep the console on the main Mac display. On the booth Mac mini, built-in HDMI goes to the operator monitor.'),
('UltraStudio Monitor 3G','Send 1080p video through Thunderbolt using Blackmagic Desktop Video. Select the rate used by your TVs.'),
('Blackmagic ATEM status','Optional SDK builds can read the switcher model and input IDs without switching sources.'),
('Audio routing','Asaph plays audio through macOS. The Monitor 3G feed carries video only. Verify the actual audio path at the booth.')]),
('Library protection',[
('Booth check','See the active playlist, missing media files and screen status. Confirm the physical picture and sound separately.'),
('Volunteer mode','Limit accidental editing while keeping live controls and Bible lookup available. The toggle is not password protected.'),
('Local recovery','Keep up to 15 rolling library snapshots. Restore an earlier copy with the program clear and outputs closed.'),
('Export with media','Copy the library, media and PDF pages to a separate folder. Music loaded in Service controls needs its own backup.')])])
c.save()
