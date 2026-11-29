"""dawn-whatsnew [--selftest]: what each Dawn update changed, with Undo."""
import subprocess
import sys
from pathlib import Path

from . import whatsnew

PKEXEC = "/run/wrappers/bin/pkexec"
UNDO_BIN = "/run/current-system/sw/bin/dawn-undo"


def main():
    selftest = "--selftest" in sys.argv[1:]
    from PySide6.QtCore import QObject, QThread, Signal, Slot
    from PySide6.QtQml import QQmlApplicationEngine
    from PySide6.QtWidgets import QApplication

    class _Undo(QThread):
        done = Signal(bool)

        def run(self):
            self.done.emit(subprocess.run([PKEXEC, UNDO_BIN]).returncode == 0)

    class Actions(QObject):
        undoFinished = Signal(bool)

        def __init__(self):
            super().__init__()
            self._t = None

        @Slot()
        def undo(self):
            self._t = _Undo()
            self._t.done.connect(self.undoFinished)
            self._t.start()

        @Slot()
        def restart(self):
            subprocess.run(["qdbus", "org.kde.Shutdown", "/Shutdown", "logoutAndReboot"])

    app = QApplication(sys.argv)
    app.setApplicationName("dawn-whatsnew")
    app.setApplicationDisplayName("What's New in Dawn")
    app.setDesktopFileName("org.dawn.whatsnew")
    engine = QQmlApplicationEngine()
    warnings = []
    engine.warnings.connect(lambda ws: warnings.extend(w.toString() for w in ws))
    actions = Actions()
    engine.rootContext().setContextProperty("notes", whatsnew.load())
    engine.rootContext().setContextProperty("actions", actions)
    engine.load(str(Path(__file__).parent / "qml" / "WhatsNew.qml"))
    if selftest:
        app.processEvents()
        for w in warnings:
            print(w, file=sys.stderr)
        return 0 if engine.rootObjects() and not warnings else 1
    if not engine.rootObjects():
        return 1
    return app.exec()


if __name__ == "__main__":
    sys.exit(main())
