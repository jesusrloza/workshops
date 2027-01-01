#!/usr/bin/env python3
"""Prueba un taller de punta a punta: ejecuta los comandos de cada ejercicio y su check.sh.

Lee los bloques ```console de exercises/NN-*/README.md (las líneas que empiezan
por "$ ") y los ejecuta en orden, en UNA shell persistente por ejercicio (así
`cd`, variables y `export` se conservan entre pasos, como en la terminal del
alumno). Por ejercicio:

  1. check.sh --pre      ¿se puede empezar?
  2. ## Pasos            todos los comandos, en orden
  3. ## Verifica         check.sh (el veredicto del ejercicio)
  4. ## Limpieza         para dejar la máquina lista para el siguiente

Lo propio de cada taller (prompts de sesión, comandos lentos, errores esperados)
se lee de <taller>/workshop.toml: secciones [docs] prompts y [test].

Las sesiones interactivas se traducen para poder automatizarlas:
  podman run -it --name N … sh   →  podman run -dit …   y cada "/ # cmd" → podman exec N sh -c 'cmd'
  podman start -ai N / attach N  →  podman start N / (nada), y las "/ # …" igual
  podman exec -it N redis-cli    →  cada "127.0.0.1:6379> cmd" → podman exec N redis-cli cmd
  nano ARCHIVO                   →  añade una línea al archivo
  … | less                       →  … | head -n 40
  podman logs -f                 →  podman logs (sin seguir)
Antes de "Verifica" se ejecuta [test] before_verify[ejercicio] si existe (p. ej.
rellenar con la solución un archivo de respuestas que el alumno escribe a mano).
Antes del primer comando de un paso se ejecuta [test.before_step.ejercicio] "Paso N"
si existe (p. ej. importar la solución de lo que el alumno hace en un editor web).
Se omiten: sudo, watch, loginctl enable/disable-linger, sesiones interactivas
sin nombre (--rm -it) y los retos sin pasos guiados (12: solo se ejecuta su --pre).

Un comando que falla cuenta como "fallo esperado" si la salida que muestra el
README contiene un error (el taller enseña errores a propósito: puerto 80, etc.).

⚠️  Ejecuta los comandos DE VERDAD: crea y borra contenedores, volúmenes, redes,
imágenes y servicios de systemd de usuario del taller. Úsalo en una VM o en una
máquina donde eso no te importe.

Uso (desde la carpeta del taller, que trae scripts/test-workshop.py):
  python3 scripts/test-workshop.py --list                 # ejercicios disponibles
  python3 scripts/test-workshop.py --dry-run 01 07        # qué se ejecutaría
  python3 scripts/test-workshop.py --yes                  # todo el taller
  python3 scripts/test-workshop.py --yes 04 05 --keep     # sin limpieza al final
  python3 scripts/test-workshop.py --yes --report /tmp/informe.md
"""
from __future__ import annotations

import argparse
import os
import re
import select
import shlex
import shutil
import signal
import subprocess
import sys
import tempfile
import time
import tomllib
from dataclasses import dataclass, field
from pathlib import Path

ROOT = Path(os.environ.get("LAB_WORKSHOP", ".")).resolve()   # lo fija scripts/test-workshop.py del taller
EX = ROOT / "exercises"
CFG = tomllib.loads((ROOT / "workshop.toml").read_text())
TEST = CFG.get("test", {})
SECTIONS = ("Antes de empezar", "Pasos", "Verifica", "Limpieza")
ERR_IN_OUTPUT = re.compile(r"(?i)\berror\b|denied|no such|not found|cannot|can't|failed|exit code|NOAUTH|nada escucha"
                           r"|bad address" + "".join("|" + e for e in TEST.get("expected_errors", [])))
SLOW = re.compile(TEST.get("slow", r"podman .*\b(build|pull)\b"))
# Prompts: "$" (tu shell) y los de las sesiones interactivas del taller ("/ #", "pc1:~#"…)
SESSION = "|".join(CFG.get("docs", {}).get("prompts", []))
PROMPTS = rf"\$|{SESSION}" if SESSION else r"\$"

if sys.stdout.isatty():
    OK, BAD, WARN, DIM, B, R = "\033[32m", "\033[31m", "\033[33m", "\033[2m", "\033[1m", "\033[0m"
else:
    OK = BAD = WARN = DIM = B = R = ""


# ------------------------------------------------------------------ modelo ---
@dataclass
class Cmd:
    section: str          # Pasos, Verifica, Limpieza…
    where: str            # "Paso 3", "Verifica"…
    original: str         # tal cual en el README
    run: str | None       # lo que se ejecuta (None = omitido)
    note: str = ""        # por qué se reescribió u omitió
    expect_fail: bool = False
    shown: str = ""       # la salida que muestra el README
    answer: str = ""      # qué contestar si el comando pregunta ([y/N])


@dataclass
class Result:
    cmd: Cmd
    rc: int | None = None
    out: str = ""
    secs: float = 0.0

    @property
    def status(self) -> str:
        if self.cmd.run is None:
            return "omitido"
        if self.rc is None:
            return "timeout"
        if self.rc == 0:
            return "ok"
        if self.cmd.expect_fail:
            return "fallo esperado"
        return "aviso" if self.cmd.section == "Limpieza" else "FALLO"


@dataclass
class Exercise:
    slug: str
    cmds: list[Cmd] = field(default_factory=list)
    defer_cleanup_after: str | None = None   # "09" si la limpieza es "después del ejercicio 09"


# ------------------------------------------------------------------ parser ---
def parse(slug: str) -> Exercise:
    md = (EX / slug / "README.md").read_text().splitlines()
    ex = Exercise(slug)
    section = where = ""
    i = 0
    session: dict | None = None  # {"name": N, "kind": "sh"|"prog", "prog": [...], "pid1": bool}
    while i < len(md):
        ln = md[i]
        m = re.match(r"^## (.+)$", ln)
        if m:
            title = m.group(1)
            section = next((s for s in SECTIONS if title.startswith(s)), "")
            where = section
            d = re.search(r"después del ejercicio (\d+\w?)", title)
            if section == "Limpieza" and d:
                ex.defer_cleanup_after = d.group(1)
            i += 1
            continue
        m = re.match(r"^### (Paso \d+)", ln)
        if m:
            where = m.group(1)
        if ln.startswith("```console") and section:
            j = i + 1
            block = []
            while j < len(md) and not md[j].startswith("```"):
                block.append(md[j])
                j += 1
            session = parse_block(block, section, where, ex.cmds, session)
            i = j + 1
            continue
        i += 1
    # Ejercicios cuyo check.sh corrige respuestas escritas a mano: el probador las rellena con la solución
    prep = TEST.get("before_verify", {}).get(slug)
    if prep:
        k = next((n for n, c in enumerate(ex.cmds) if c.section == "Verifica"), len(ex.cmds))
        ex.cmds.insert(k, Cmd("Verifica", "Verifica", f"(prueba) {prep}", prep, "respuestas de la solución"))
    # Pasos que dependen de algo que se hace a mano (p. ej. en un editor web): antes del primer
    # comando de ese paso se ejecuta la preparación, p. ej. importar la solución
    for where, cmd in TEST.get("before_step", {}).get(slug, {}).items():
        k = next((n for n, c in enumerate(ex.cmds) if c.where == where), None)
        if k is not None:
            ex.cmds.insert(k, Cmd("Pasos", where, f"(prueba) {cmd}", cmd, "lo que se hace a mano, desde la solución"))
    if not any(c.section == "Pasos" for c in ex.cmds):   # reto sin guía (12): solo el --pre
        for c in ex.cmds:
            if c.section != "Antes de empezar":
                c.run, c.note = None, "reto sin pasos guiados"
    return ex


def parse_block(lines: list[str], section: str, where: str, out: list[Cmd], session: dict | None) -> dict | None:
    k = 0
    while k < len(lines):
        ln = lines[k]
        k += 1
        prompt = re.match(rf"^({PROMPTS}) ?(.*)$", ln)
        if not prompt:
            continue
        kind, text = prompt.group(1), prompt.group(2)
        while text.rstrip().endswith("\\") and k < len(lines):   # continuación de línea
            text = text.rstrip()[:-1] + " " + lines[k].strip()
            k += 1
        shown = []                                              # salida que muestra el README
        while k < len(lines) and not re.match(rf"^({PROMPTS})( |$)", lines[k]):
            shown.append(lines[k])
            k += 1
        shown_txt = "\n".join(shown)
        expect_fail = bool(ERR_IN_OUTPUT.search(shown_txt))
        original = f"{kind} {text}".strip()
        # "$ cmd" seguido de "$ echo $?" que muestra un código distinto de 0: el fallo es intencionado
        if text.strip() == "echo $?" and out and re.match(r"^\s*[1-9]\d*\s*$", shown_txt):
            out[-1].expect_fail = True

        if kind != "$":                                         # dentro de una sesión interactiva
            cmd = text.strip()
            if not session:
                out.append(Cmd(section, where, original, None, "sesión interactiva sin contenedor con nombre"))
            elif not cmd:
                continue
            elif cmd == "exit":
                if session.get("pid1"):
                    out.append(Cmd(section, where, original, f"podman stop -t 2 {session['name']}", "exit de la shell principal"))
                session = None
            elif session["kind"] == "sh":
                out.append(Cmd(section, where, original,
                               f"podman exec {session['name']} sh -c {shlex.quote(cmd)}", "sesión → exec", expect_fail))
            else:
                out.append(Cmd(section, where, original,
                               f"podman exec {session['name']} {' '.join(session['prog'])} {cmd}", "sesión → exec", expect_fail))
            continue

        cmd = text.strip()
        c = Cmd(section, where, original, cmd, "", expect_fail, shown_txt)
        if "[y/N]" in shown_txt:
            c.answer, c.note = "y", "responde y"
        # --- reescrituras
        m_run = re.match(r"^podman run (.*?)-(it|ti) (.*)$", cmd)
        m_start = re.match(r"^podman start -(ai|ia) (\S+)$", cmd)
        m_attach = re.match(r"^podman attach (\S+)$", cmd)
        m_exec = re.match(r"^podman exec -(it|ti) (\S+) (.+)$", cmd)
        if cmd.startswith("sudo ") or " sudo " in cmd:
            c.run, c.note = None, "usa sudo"
        elif re.match(r"^loginctl (enable|disable)-linger", cmd):
            c.run, c.note = None, "cambia la configuración de login (persistente): a mano"
        elif cmd.startswith("watch "):
            c.run, c.note = None, "watch no termina"
        elif m_run:
            name = re.search(r"--name (\S+)", cmd)
            if not name:
                c.run, c.note = None, "interactivo sin nombre"
            else:
                c.run = f"podman run {m_run.group(1)}-dit {m_run.group(3)}"
                c.note = "interactivo → -dit"
                session = {"name": name.group(1), "kind": "sh", "pid1": True}
        elif m_start:
            c.run, c.note = f"podman start {m_start.group(2)}", "start -ai → start"
            session = {"name": m_start.group(2), "kind": "sh", "pid1": True}
        elif m_attach:
            c.run, c.note = None, "attach (la sesión sigue con exec)"
            session = {"name": m_attach.group(1), "kind": "sh", "pid1": True}
        elif m_exec:
            prog = shlex.split(m_exec.group(3))
            c.run, c.note = None, "exec -it (la sesión sigue con exec)"
            session = {"name": m_exec.group(2), "kind": "sh" if prog[0] in ("sh", "bash", "ash") else "prog",
                       "prog": prog, "pid1": False}
        elif re.match(r"^nano (\S+)$", cmd):
            f = cmd.split()[1]
            c.run, c.note = f"echo 'editado por test-workshop' >> {f}", "nano → echo >>"
        else:
            if re.search(r"\|\s*less\b", cmd):
                c.run, c.note = re.sub(r"\|\s*less\b", "| head -n 40", cmd), "less → head"
            if re.search(r"\blogs\b.*\s-f\b", cmd):
                c.run, c.note = re.sub(r"\s-f\b", "", c.run), "logs -f → logs"
        out.append(c)
    return session


# --------------------------------------------------------------- ejecución ---
class Shell:
    """Una bash persistente: cada comando corre con stdin=/dev/null y salida a un archivo."""

    def __init__(self, cwd: Path):
        self.tmp = Path(tempfile.mkdtemp(prefix="lab-test-"))
        self.p = subprocess.Popen(["bash", "--noprofile", "--norc"], cwd=cwd, stdin=subprocess.PIPE,
                                  stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, bufsize=1,
                                  start_new_session=True)
        self.n = 0

    def run(self, cmd: str, timeout: int, answer: str = "") -> tuple[int | None, str]:
        self.n += 1
        out = self.tmp / f"{self.n}.out"
        mark = f"__LAB_DONE_{self.n}__"
        stdin = f"<<< {shlex.quote(answer)}" if answer else "</dev/null"
        self.p.stdin.write(f"{{ {cmd}\n}} {stdin} >{shlex.quote(str(out))} 2>&1\necho \"{mark} $?\"\n")
        self.p.stdin.flush()
        deadline = time.time() + timeout
        rc = None
        while time.time() < deadline:
            r, _, _ = select.select([self.p.stdout], [], [], 1)
            if r:
                line = self.p.stdout.readline()
                if not line:
                    break
                if line.startswith(mark):
                    rc = int(line.split()[1])
                    break
        if rc is None:   # timeout: interrumpe lo que esté corriendo y espera a la marca
            subprocess.run(["pkill", "-INT", "-P", str(self.p.pid)])
            end = time.time() + 15
            while time.time() < end:
                r, _, _ = select.select([self.p.stdout], [], [], 1)
                if r and self.p.stdout.readline().startswith(mark):
                    break
        text = out.read_text(errors="replace") if out.exists() else ""
        return rc, text

    def close(self):
        try:
            self.p.stdin.write("exit\n")
            self.p.stdin.flush()
            self.p.wait(5)
        except Exception:
            os.killpg(self.p.pid, signal.SIGKILL)
        shutil.rmtree(self.tmp, ignore_errors=True)


def run_cmds(sh: Shell, cmds: list[Cmd], timeout: int, verbose: bool) -> list[Result]:
    results = []
    for c in cmds:
        r = Result(c)
        if c.run is not None:
            t0 = time.time()
            r.rc, r.out = sh.run(c.run, timeout * 5 if SLOW.search(c.run) else timeout, c.answer)
            # Un servidor recién arrancado tarda un instante en escuchar: como haría una persona,
            # si un curl falla se repite (hasta ~15 s) antes de darlo por malo.
            tries = 0
            while r.rc and c.run.startswith("curl") and not c.expect_fail and tries < 15:
                time.sleep(1)
                tries += 1
                r.rc, r.out = sh.run(c.run, timeout)
            if tries:
                c.note = (c.note + "; " if c.note else "") + f"curl repetido ×{tries}"
            r.secs = time.time() - t0
        results.append(r)
        print_result(r, verbose)
    return results


def print_result(r: Result, verbose: bool) -> None:
    icon = {"ok": f"{OK}✔{R}", "fallo esperado": f"{OK}✔{R}", "omitido": f"{DIM}–{R}",
            "aviso": f"{WARN}!{R}", "FALLO": f"{BAD}✘{R}", "timeout": f"{BAD}⏱{R}"}[r.status]
    extra = f" {DIM}({r.status}){R}" if r.status in ("fallo esperado", "omitido", "aviso", "timeout") else ""
    note = f" {DIM}[{r.cmd.note}]{R}" if r.cmd.note else ""
    print(f"  {icon} {DIM}{r.cmd.where:>9}{R}  {r.cmd.original[:110]}{note}{extra}")
    if r.status in ("FALLO", "timeout", "aviso") or (verbose and r.out.strip()):
        for ln in r.out.strip().splitlines()[-8:]:
            print(f"      {DIM}│{R} {ln[:150]}")


# ---------------------------------------------------------------- informe ---
def report_md(all_results: dict[str, list[Result]], verdicts: dict[str, str]) -> str:
    lines = [f"# Informe de prueba del taller {CFG['name']}", "",
             f"Fecha: {time.strftime('%Y-%m-%d %H:%M')} · Podman: "
             f"{subprocess.run(['podman', '--version'], capture_output=True, text=True).stdout.strip()}", "",
             "| Ejercicio | Veredicto (check.sh) | Comandos ok | Fallos | Omitidos |", "|---|---|---|---|---|"]
    for slug, res in all_results.items():
        cnt = lambda st: sum(r.status in st for r in res)  # noqa: E731
        lines.append(f"| {slug} | {verdicts.get(slug, '—')} | {cnt(('ok', 'fallo esperado'))} | "
                     f"{cnt(('FALLO', 'timeout'))} | {cnt(('omitido',))} |")
    for slug, res in all_results.items():
        bad = [r for r in res if r.status in ("FALLO", "timeout", "aviso")]
        if bad:
            lines += ["", f"## {slug}", ""]
            for r in bad:
                lines += [f"**{r.cmd.where}** · `{r.cmd.original}` → {r.status} (código {r.rc})", "", "```text",
                          *r.out.strip().splitlines()[-15:], "```", ""]
    return "\n".join(lines) + "\n"


# ------------------------------------------------------------------- main ---
def exercises() -> list[str]:
    return sorted(d.name for d in EX.iterdir() if (d / "README.md").exists())


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    ap.add_argument("only", nargs="*", help="ejercicios a probar (01, 04-puertos-web…); por defecto, todos")
    ap.add_argument("--list", action="store_true", help="lista los ejercicios y sale")
    ap.add_argument("--dry-run", action="store_true", help="muestra qué se ejecutaría, sin ejecutar nada")
    ap.add_argument("--yes", action="store_true", help="no preguntar antes de ejecutar")
    ap.add_argument("--keep", action="store_true", help="no ejecutar las limpiezas")
    ap.add_argument("--timeout", type=int, default=120, help="segundos por comando (x5 para build/pull/up)")
    ap.add_argument("--report", type=Path, help="escribe un informe en Markdown")
    ap.add_argument("-v", "--verbose", action="store_true", help="muestra la salida de cada comando")
    a = ap.parse_args()

    names = exercises()
    if a.list:
        print("\n".join(names))
        return 0
    chosen = [n for n in names if not a.only or any(n == o or n.startswith(o + "-") or n.startswith(o) for o in a.only)]
    if not chosen:
        print(f"Ningún ejercicio coincide con {a.only}. Disponibles: {', '.join(names)}")
        return 2
    plan = {s: parse(s) for s in chosen}

    if a.dry_run:
        for slug, ex in plan.items():
            print(f"\n{B}== {slug}{R}" + (f" {DIM}(limpieza tras el {ex.defer_cleanup_after}){R}" if ex.defer_cleanup_after else ""))
            for c in ex.cmds:
                run = c.run if c.run is not None else f"{DIM}— omitido{R}"
                same = c.run == c.original.removeprefix("$ ")
                print(f"  {DIM}{c.where:>9}{R}  {c.original[:100]}" + ("" if same else f"\n  {'':>9}  ↳ {run}"))
        return 0

    if not a.yes:
        print(f"{WARN}Esto ejecuta de verdad los comandos del taller ({len(chosen)} ejercicios): crea y borra "
              f"contenedores, volúmenes, redes, imágenes y servicios del taller {CFG['name']}.{R}")
        if input("¿Seguir? [s/N] ").strip().lower() not in ("s", "si", "sí", "y", "yes"):
            return 1

    all_results: dict[str, list[Result]] = {}
    verdicts: dict[str, str] = {}
    deferred: dict[str, list[Cmd]] = {}
    for slug, ex in plan.items():
        print(f"\n{B}== {slug}{R}")
        sh = Shell(ROOT)
        try:
            steps = [c for c in ex.cmds if c.section != "Limpieza"]
            cleanup = [c for c in ex.cmds if c.section == "Limpieza"]
            res = run_cmds(sh, steps, a.timeout, a.verbose)
            if not any(c.section == "Pasos" for c in ex.cmds):
                verdicts[slug] = "sin pasos guiados"
            else:
                checks = [r for r in res if r.cmd.section == "Verifica" and "check.sh" in (r.cmd.run or "")]
                verdicts[slug] = "✅ pasa" if checks and checks[-1].rc == 0 else "❌ no pasa"
            num = slug.split("-")[0]
            res += [r for r in run_cmds(sh, deferred.pop(num, []), a.timeout, a.verbose)] if not a.keep else []
            if not a.keep:
                if ex.defer_cleanup_after:
                    deferred.setdefault(ex.defer_cleanup_after, []).extend(cleanup)
                    print(f"  {DIM}limpieza aplazada hasta después del {ex.defer_cleanup_after}{R}")
                else:
                    res += run_cmds(sh, cleanup, a.timeout, a.verbose)
            all_results[slug] = res
        finally:
            sh.close()
    if deferred and not a.keep:   # limpiezas aplazadas a ejercicios que no se probaron
        sh = Shell(ROOT)
        try:
            for cmds in deferred.values():
                run_cmds(sh, cmds, a.timeout, a.verbose)
        finally:
            sh.close()

    print(f"\n{B}Resumen{R}")
    for slug, res in all_results.items():
        fails = sum(r.status in ("FALLO", "timeout") for r in res)
        print(f"  {verdicts[slug]:<18} {slug:<24} {fails} fallo(s) inesperado(s)")
    if a.report:
        a.report.write_text(report_md(all_results, verdicts))
        print(f"\nInforme: {a.report}")
    ok = all(v != "❌ no pasa" for v in verdicts.values()) and not any(
        r.status in ("FALLO", "timeout") for res in all_results.values() for r in res)
    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main())
