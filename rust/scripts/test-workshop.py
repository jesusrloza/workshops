#!/usr/bin/env python3
"""Prueba este taller de punta a punta con el probador común (_shared/test-workshop.py).

Uso:  python3 scripts/test-workshop.py --help
"""
import os
import runpy
from pathlib import Path

root = Path(__file__).resolve().parent.parent
os.environ["LAB_WORKSHOP"] = str(root)
# El probador usa bash --norc: sin esto no vería el cargo que rustup instala en ~/.cargo/bin
os.environ["PATH"] = f"{Path.home() / '.cargo' / 'bin'}:{os.environ['PATH']}"
runpy.run_path(str(root.parent / "_shared" / "test-workshop.py"), run_name="__main__")
