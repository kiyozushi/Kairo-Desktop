"""Local window for previewing the Kōkei QML desktop."""
import sys
from pathlib import Path
from PySide6.QtCore import QUrl
from PySide6.QtGui import QGuiApplication
from PySide6.QtQuick import QQuickView

def create_view():
    view = QQuickView()
    view.setTitle("Kairo Kōkei  /  Roll 01")
    view.setResizeMode(QQuickView.SizeRootObjectToView)
    view.setSource(QUrl.fromLocalFile(str(Path(__file__).resolve().with_name("Kokei.qml"))))
    if view.errors():
        raise RuntimeError(view.errors())
    return view

if __name__ == "__main__":
    app = QGuiApplication(sys.argv)
    app.lastWindowClosed.connect(app.quit)
    window = create_view()
    window.engine().quit.connect(app.quit)
    window.showFullScreen()
    sys.exit(app.exec())
