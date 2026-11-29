"""dawn-welcome [--autostart | --selftest]"""
import argparse
import sys
from pathlib import Path


def main():
    p = argparse.ArgumentParser(prog="dawn-welcome")
    p.add_argument("--autostart", action="store_true", help="do nothing if setup was already finished")
    p.add_argument("--selftest", action="store_true", help="load the UI and exit 0 if it loads cleanly")
    args = p.parse_args()

    from .backend import is_done
    if args.autostart and is_done():
        return 0

    from PySide6.QtQml import QQmlApplicationEngine
    from PySide6.QtWidgets import QApplication
    from .backend import Backend

    app = QApplication(sys.argv)
    app.setApplicationName("dawn-welcome")
    app.setApplicationDisplayName("Welcome to Dawn")
    app.setDesktopFileName("org.dawn.welcome")

    engine = QQmlApplicationEngine()
    warnings = []
    engine.warnings.connect(lambda ws: warnings.extend(w.toString() for w in ws))
    backend = Backend()
    engine.rootContext().setContextProperty("backend", backend)
    engine.load(str(Path(__file__).parent / "qml" / "Main.qml"))

    if args.selftest:
        app.processEvents()
        for w in warnings:
            print(w, file=sys.stderr)
        return 0 if engine.rootObjects() and not warnings else 1
    if not engine.rootObjects():
        return 1
    return app.exec()


if __name__ == "__main__":
    sys.exit(main())
