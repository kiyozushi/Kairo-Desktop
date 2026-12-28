# Kairo Kōkei • Contact Sheet and personal photo editor.
from rolls import *
from PySide6.QtWidgets import (QApplication,QWidget,QPushButton,QLabel,QLineEdit,QGridLayout,QHBoxLayout,QVBoxLayout,QFileDialog,QColorDialog,QMessageBox,QStackedWidget,QSizePolicy)
from PySide6.QtGui import QPixmap,QColor,QImageReader,QFontDatabase,QFont,QShortcut,QKeySequence,QPainter,QPen
from PySide6.QtCore import Qt,QUrl,QSize,QRect,QLockFile

def pathof(t):return QUrl(t['image']).toLocalFile()
def photo(path,w):
    reader=QImageReader(str(path))
    reader.setAutoTransform(True)
    size=reader.size()
    if size.isValid():reader.setScaledSize(size.scaled(w,w,Qt.KeepAspectRatio))
    return QPixmap.fromImage(reader.read())
def draw(p,r,pix):
    if pix.isNull():return
    size=pix.size().scaled(r.size(),Qt.KeepAspectRatioByExpanding)
    p.save();p.setClipRect(r);p.setRenderHint(QPainter.SmoothPixmapTransform)
    p.drawPixmap(QRect(r.center().x()-size.width()//2,r.center().y()-size.height()//2,size.width(),size.height()),pix);p.restore()
def button(label,fn):
    b=QPushButton(label);b.setCursor(Qt.PointingHandCursor);b.clicked.connect(lambda:fn());return b
def row(*widgets):
    l=QHBoxLayout()
    for x in widgets:
        if x is None:l.addStretch()
        else:l.addWidget(x)
    return l

class Tile(QPushButton):
    def __init__(self,i,t,ui):
        super().__init__()
        self.i=i;self.t=t;self.ui=ui;self.pic=photo(pathof(t),800) if t else QPixmap()
        self.setSizePolicy(QSizePolicy.Expanding,QSizePolicy.Expanding)
        self.setCursor(Qt.PointingHandCursor); self.setMouseTracking(True)
        self.clicked.connect(self.pick)
    def pick(self):
        if self.t:self.ui.apply(self.i)
        else:self.ui.edit()
    def enterEvent(self,e):
        self.update()
    def mousePressEvent(self,e):
        if e.button()==Qt.RightButton and self.t:
            self.ui.focusTile(self.i)
            self.ui.edit(self.i)
        else:super().mousePressEvent(e)
    def leaveEvent(self,e):self.update()
    def paintEvent(self,e):
        p=QPainter(self);r=self.rect().adjusted(1,1,-2,-2)
        a=QColor(self.t['accent'] if self.t else self.ui.accent)
        p.fillRect(r,QColor('#141415'))
        if self.t:
            draw(p,r.adjusted(2,2,-2,-44),self.pic)
            p.setPen(a);p.drawText(13,r.bottom()-16,f"{self.i+1:02d}   {self.t['name'].upper()}")
            p.setPen(QColor('#cec8bc'))
            place=self.t['place'].upper()
            if p.fontMetrics().horizontalAdvance(place+self.t['name'])<r.width()-110:
                p.drawText(r.adjusted(0,r.height()-43,-13,0),Qt.AlignRight|Qt.AlignVCenter,place)
            if self.i==self.ui.data['index']:
                p.fillRect(12,12,83,26,a);p.setPen(QColor('#080808'));p.drawText(21,30,'ACTIVE')
        else:
            p.setPen(a);p.drawText(r,Qt.AlignCenter,'+  NEW THEME')
        p.setPen(QPen(a if self.i==self.ui.cursor or self.underMouse() else QColor('#393736'),3 if self.i==self.ui.cursor or self.underMouse() else 1))
        p.drawRect(r)
class Proof(QWidget):
    def paintEvent(self,e):
        p=QPainter(self);r=self.rect();u=self.window()
        a,b,f=[QColor(u.fields[k].text()) for k in ('accent','base','ink')]
        p.fillRect(r,QColor('#0d0d0d'));draw(p,r,u.pix)
        p.fillRect(0,0,r.width(),40,b);p.fillRect(14,16,23,8,a)
        p.setPen(f);p.drawText(52,26,'KAIRO   /   KŌKEI')
        p.fillRect(0,r.height()-63,r.width(),63,QColor('#a0000000'))
        p.setPen(f);p.drawText(17,r.height()-26,u.fields['place'].text().upper())
        box=QRect(r.width()-195,r.height()-49,178,34);p.fillRect(box,a)
        p.setPen(b);p.drawText(box,Qt.AlignCenter,u.fields['name'].text().upper())

class Studio(QStackedWidget):
    def __init__(self):
        super().__init__();self.setWindowTitle('Kōkei • Contact Sheet')
        self.data=load();self.cursor=self.data['index'];self.accent=frames(self.data)[self.cursor]['accent']
        self.setStyleSheet('''
        QWidget {background:#0b0b0c;color:#fff8eb;font-size:16px;}
        QPushButton,QLineEdit {padding:9px 13px;border:1px solid #494541;background:#151516;}
        QPushButton:hover,QPushButton:focus,QLineEdit:focus {border:1px solid %s;}
        QPushButton:disabled {color:#756f66;}
        QLabel#title {font-size:23px;letter-spacing:2px;}
        QLabel#small {color:#b0aba0;font-size:14px;}
        '''%self.accent)
        self.sheet=QWidget();self.addWidget(self.sheet)
        l=QVBoxLayout(self.sheet);l.setContentsMargins(38,30,38,26);l.setSpacing(20)
        self.title=QLabel('KŌKEI   /   CONTACT SHEET');self.title.setObjectName('title')
        self.roll=QLabel()
        l.addLayout(row(self.title,None,button('<',lambda:self.move(-1)),self.roll,button('>',lambda:self.move(1)),button('+  NEW THEME',self.edit)))
        self.grid=QGridLayout();self.grid.setSpacing(18)
        for i in range(3):self.grid.setColumnStretch(i,1)
        for i in range(2):self.grid.setRowStretch(i,1)
        l.addLayout(self.grid,1)
        self.hint=QLabel('1–6  APPLY    ARROWS  BROWSE    RIGHT CLICK  EDIT    ESC  CLOSE');self.hint.setObjectName('small')
        self.modify=button('CUSTOMISE',lambda:self.edit(self.cursor))
        self.remove=button('REMOVE',self.delete)
        l.addLayout(row(self.hint,None,self.modify,self.remove,button('CLOSE',self.close)))
        self.editor=QWidget();self.addWidget(self.editor)
        v=QVBoxLayout(self.editor);v.setContentsMargins(48,42,48,42);v.setSpacing(20)
        title=QLabel('KŌKEI   /   FILM STUDIO');title.setObjectName('title')
        v.addLayout(row(title,None,button('BACK',self.back)))
        area=QHBoxLayout();area.setSpacing(35)
        self.proof=Proof();area.addWidget(self.proof,1);form=QVBoxLayout()
        form.addStretch();form.addWidget(button('CHOOSE PHOTO',self.browse))
        self.fields={}
        for k in ('name','place','accent','base','ink'):
            f=QLineEdit();f.setMaxLength(dict(name=16,place=22).get(k,7));f.setFixedWidth(242)
            f.textChanged.connect(self.proof.update);self.fields[k]=f
            label=QLabel(k.upper()) if k in ('name','place') else button(k.upper(),lambda key=k:self.color(key))
            form.addLayout(row(label,None,f))
        form.addWidget(button('AUTO COLOURS',self.auto));form.addStretch()
        area.addLayout(form);v.addLayout(area,1)
        self.error=QLabel();self.error.setTextFormat(Qt.PlainText);self.error.setWordWrap(True)
        self.saveBtn=button('SAVE + APPLY',self.save)
        v.addLayout(row(self.error,None,self.saveBtn))
        self.shortcuts=[]
        for key,fn in [('Esc',self.back),('Left',lambda:self.step(-1)),('Right',lambda:self.step(1)),('Up',lambda:self.step(-3)),('Down',lambda:self.step(3)),('Return',self.accept),('Enter',self.accept),('N',self.edit),('E',lambda:self.edit(self.cursor)),('PgDown',lambda:self.move(1)),('PgUp',lambda:self.move(-1))]+[(str(i+1),lambda n=i:self.numeric(n)) for i in range(6)]:
            sc=QShortcut(QKeySequence(key),self);sc.activated.connect(fn);self.shortcuts.append(sc)
        self.redraw()
    def back(self):
        if not self.currentIndex():return self.close()
        self.setCurrentIndex(0)
        for sc in self.shortcuts:sc.setEnabled(True)
        self.redraw()
    def move(self,n):
        count=(len(frames(self.data))+5)//6
        self.cursor=((self.cursor//6+n)%count)*6;self.redraw()
    def step(self,n):
        i=(self.cursor+n)%len(frames(self.data))
        if i//6!=self.cursor//6:self.cursor=i;self.redraw()
        else:self.focusTile(i)
    def numeric(self,n):
        i=self.cursor//6*6+n
        if i<len(frames(self.data)):self.apply(i)
    def accept(self):
        if self.cursor<len(frames(self.data)):self.apply(self.cursor)
        else:self.edit()
    def focusTile(self,i):
        self.cursor=i
        for tile in self.tiles:tile.update()
        self.remove.setEnabled(6<=i<len(frames(self.data)))
        self.modify.setEnabled(i<len(frames(self.data)))
        self.modify.setText('EDIT' if i>=6 else 'CUSTOMISE')
    def redraw(self):
        while self.grid.count():self.grid.takeAt(0).widget().deleteLater()
        self.tiles=[];allframes=frames(self.data);page=self.cursor//6
        self.roll.setText(f'  ROLL {page+1:02d}  /  {(len(allframes)+5)//6:02d}  ')
        for i,t in enumerate((allframes+[None])[page*6:page*6+6]):
            tile=Tile(i+page*6,t,self);self.grid.addWidget(tile,i//3,i%3);self.tiles.append(tile)
        self.focusTile(self.cursor)
    def apply(self,i):
        with change() as d:
            if d['custom']!=self.data['custom']:return self.close()
            d['index']=i
        self.close()
    def edit(self,i=None):
        self.editing=i if i is not None and i>=6 else None
        t=frames(self.data)[i if i is not None else self.data['index']]
        self.file=Path(pathof(t));self.pix=photo(self.file,1500)
        for k,f in self.fields.items():f.setText(t[k])
        if self.editing is None:self.fields['name'].setText('');self.fields['name'].setPlaceholderText('Theme name')
        self.error.setText('Personal copy   /   Original photo stays untouched')
        self.setCurrentIndex(1);self.fields['name'].setFocus()
        for sc in self.shortcuts[1:]:sc.setEnabled(False)
        if i is None:self.browse()
    def browse(self):
        file,_=QFileDialog.getOpenFileName(self,'Choose photograph',str(Path.home()/'Pictures'),'Photographs (*.jpg *.jpeg *.png *.JPG *.JPEG *.PNG)')
        if not file:return
        p=photo(file,1500)
        if p.isNull():return self.error.setText('Could not read that image.')
        self.pix=p;self.file=Path(file)
        if self.editing is None:self.fields['place'].setText('Personal')
        self.auto()
    def color(self,k):
        c=QColorDialog.getColor(QColor(self.fields[k].text()),self,'Choose '+k)
        if c.isValid():self.fields[k].setText(c.name())
    def auto(self):
        from collections import Counter
        img=self.pix.toImage().scaled(64,48)
        hist=Counter()
        for y in range(img.height()):
            for x in range(img.width()):
                c=img.pixelColor(x,y)
                if c.value()>55 and c.saturation()>50:hist[c.hue()//15]+=c.saturation()*c.value()
        h=hist.most_common(1)[0][0]*15+7 if hist else 0
        accent=QColor.fromHsv(h,190 if hist else 0,255)
        for k,c in [('accent',accent),('base',QColor.fromHsv(h,62 if hist else 0,20)),('ink',QColor.fromHsv(h,17 if hist else 0,255))]:
            self.fields[k].setText(c.name())
        for sat in range(190,-1,-10):
            try:valid(dict(name='X',place='X',**{k:self.fields[k].text() for k in ['accent','base','ink']}));break
            except ValueError:self.fields['accent'].setText(QColor.fromHsv(h,sat,255).name())
        self.proof.update()
    def delete(self):
        i=self.cursor
        if not 6<=i<len(frames(self.data)):return
        if QMessageBox.question(self,'Remove theme','Remove this theme from the roll? Its photo will be kept.')!=QMessageBox.Yes:return
        with change() as d:
            if d['custom']!=self.data['custom']:return self.close()
            d['custom'].pop(i-6)
            if d['index']==i:d['index']=0
            elif d['index']>i:d['index']-=1
        self.data=d;self.cursor=d['index'];self.redraw()
    def save(self):
        try:
            t=valid({k:f.text().strip() for k,f in self.fields.items()})
            if self.pix.isNull():raise ValueError('Choose a readable photo')
            with change() as d:
                if d['custom']!=self.data['custom']:raise ValueError('Roll changed. Reopen the Contact Sheet.')
                if any(a['name'].casefold()==t['name'].casefold() and i!=self.editing for i,a in enumerate(frames(d))):raise ValueError('Choose a unique theme name')
                dest=self.file
                if dest.parent not in (root/'wallpapers',photos):
                    photos.mkdir(parents=True,exist_ok=True)
                    dest=photos/(uuid.uuid4().hex+self.file.suffix.lower());shutil.copyfile(self.file,dest)
                t['image']=dest.as_uri()
                if self.editing is None:d['custom'].append(t);d['index']=len(d['custom'])+5
                else:d['custom'][self.editing-6]=t;d['index']=self.editing
            self.close()
        except (ValueError,OSError) as e:self.error.setText(str(e))

if __name__=='__main__':
    app=QApplication(sys.argv)
    store.mkdir(parents=True,exist_ok=True)
    lock=QLockFile(str(store/'studio.lock'))
    if not lock.tryLock(0):sys.exit()
    QFontDatabase.addApplicationFont(str(root/'DotMatrixMono-Regular.ttf'))
    app.setFont(QFont('DotMatrix Mono',12))
    # Niri selects the output and fullscreen state on initial configure.
    window=Studio()
    window.show()
    sys.exit(app.exec())
