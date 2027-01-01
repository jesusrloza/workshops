// Lógica pura del juego: sin red ni reloj. El servidor la llama 20 veces por segundo.
export const ANCHO = 800;
export const ALTO = 500;
export const RADIO = 12; // radio de una luciérnaga, en píxeles
export const VELOCIDAD = 160; // píxeles por segundo
export const LUCES = 8; // luces que hay siempre en el prado
export const MAX_JUGADORES = 8; // una luciérnaga por color
export const CADA_DORADA = 5; // una de cada cinco luces es dorada
export const VALOR_DORADA = 3;
const COLORES = ["#facc15", "#4ade80", "#38bdf8", "#f472b6", "#fb923c", "#a78bfa", "#2dd4bf", "#f87171"];

export type Dir = { x: number; y: number };
export type Jugador = { id: string; nombre: string; x: number; y: number; dir: Dir; puntos: number; color: string };
export type Luz = { id: number; x: number; y: number; valor: number };
export type Partida = { jugadores: Map<string, Jugador>; luces: Luz[]; siguienteLuz: number; azar: () => number };

/** Generador de números con semilla: la misma semilla da la misma partida (para las pruebas). */
export function semilla(n: number): () => number {
  let s = n >>> 0;
  return () => ((s = (s * 1664525 + 1013904223) >>> 0) / 2 ** 32);
}

function dentro(v: number, max: number): number {
  return Math.min(Math.max(v, RADIO), max - RADIO);
}

function nuevaLuz(p: Partida): Luz {
  const id = p.siguienteLuz++;
  const valor = id % CADA_DORADA === 0 ? VALOR_DORADA : 1;
  return { id, x: dentro(p.azar() * ANCHO, ANCHO), y: dentro(p.azar() * ALTO, ALTO), valor };
}

export function crearPartida(azar: () => number = Math.random): Partida {
  const p: Partida = { jugadores: new Map(), luces: [], siguienteLuz: 1, azar };
  while (p.luces.length < LUCES) p.luces.push(nuevaLuz(p));
  return p;
}

/** El nombre, o «nombre 2», «nombre 3»… si ya lo usa alguien; siempre con 16 caracteres como mucho. */
function nombreLibre(p: Partida, base: string): string {
  const usados = new Set([...p.jugadores.values()].map((j) => j.nombre));
  if (!usados.has(base)) return base;
  for (let n = 2; ; n++) {
    const sufijo = ` ${n}`;
    const candidato = base.slice(0, 16 - sufijo.length).trimEnd() + sufijo;
    if (!usados.has(candidato)) return candidato;
  }
}

/** Une a un jugador a la partida; si ya está llena, devuelve null y no lo une. */
export function unir(p: Partida, id: string, nombre: string): Jugador | null {
  if (p.jugadores.size >= MAX_JUGADORES) return null;
  const j: Jugador = {
    id,
    nombre: nombreLibre(p, nombre.trim().slice(0, 16) || "anónima"),
    x: dentro(p.azar() * ANCHO, ANCHO),
    y: dentro(p.azar() * ALTO, ALTO),
    dir: { x: 0, y: 0 },
    puntos: 0,
    color: COLORES[p.jugadores.size % COLORES.length],
  };
  p.jugadores.set(id, j);
  return j;
}

export function salir(p: Partida, id: string): void {
  p.jugadores.delete(id);
}

/** Cambia hacia dónde va un jugador. La dirección se normaliza: en diagonal no se va más rápido. */
export function dirigir(p: Partida, id: string, dir: Dir): void {
  const j = p.jugadores.get(id);
  if (!j) return;
  const x = Math.sign(dir.x), y = Math.sign(dir.y);
  const n = Math.hypot(x, y) || 1;
  j.dir = { x: x / n, y: y / n };
}

/** Avanza la partida dt segundos: mueve, recoge luces y repone las que faltan. */
export function avanzar(p: Partida, dt: number): void {
  for (const j of p.jugadores.values()) {
    j.x = dentro(j.x + j.dir.x * VELOCIDAD * dt, ANCHO);
    j.y = dentro(j.y + j.dir.y * VELOCIDAD * dt, ALTO);
    const quedan: Luz[] = [];
    for (const l of p.luces) {
      if (Math.hypot(l.x - j.x, l.y - j.y) > RADIO * 2) quedan.push(l);
      else j.puntos += l.valor;
    }
    p.luces = quedan;
  }
  while (p.luces.length < LUCES) p.luces.push(nuevaLuz(p));
}

/** Lo que se envía a los navegadores en cada avance. */
export function foto(p: Partida) {
  return { jugadores: [...p.jugadores.values()], luces: p.luces };
}

export const META = 30; // puntos para ganar una ronda

/** Quien gana la ronda: el que más puntos tiene entre los que llegan a META (o undefined). */
export function ganador(p: Partida): Jugador | undefined {
  let mejor: Jugador | undefined;
  for (const j of p.jugadores.values()) if (j.puntos >= META && (!mejor || j.puntos > mejor.puntos)) mejor = j;
  return mejor;
}

/** Empieza otra ronda: todos a 0 puntos, en el mismo sitio. */
export function nuevaRonda(p: Partida): void {
  for (const j of p.jugadores.values()) j.puntos = 0;
}
