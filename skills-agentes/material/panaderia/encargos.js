// Reglas de un encargo. Devuelve el texto del error, o null si es válido.
export function validar({ nombre, piezas }) {
  if (!nombre?.trim()) return "Falta el nombre";
  const n = Number(piezas);
  if (!Number.isInteger(n) || n < 1 || n > 50) return "Las piezas van de 1 a 50";
  return null;
}
