// Límite de mensajes por conexión (cubeta de fichas). Puro: el reloj lo pasa quien llama, en ms.
export type Cubeta = { porSegundo: number; fichas: number; ultima: number };

export function crearCubeta(porSegundo: number, ahora: number): Cubeta {
  return { porSegundo, fichas: porSegundo, ultima: ahora };
}

export function permitir(c: Cubeta, ahora: number): boolean {
  c.fichas = Math.min(c.porSegundo, c.fichas + ((ahora - c.ultima) / 1000) * c.porSegundo);
  c.ultima = ahora;
  if (c.fichas < 1) return false; // el rechazado no gasta ficha
  c.fichas -= 1;
  return true;
}
