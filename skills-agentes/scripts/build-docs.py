#!/usr/bin/env python3
"""Genera docs/*.html de este taller con el generador común (_shared/build-docs.py).

Uso:  python3 scripts/build-docs.py
"""
import runpy
import sys
from pathlib import Path

root = Path(__file__).resolve().parent.parent
sys.argv = [sys.argv[0], str(root)]
runpy.run_path(str(root.parent / "_shared" / "build-docs.py"), run_name="__main__")
