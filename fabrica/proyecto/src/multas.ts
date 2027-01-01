/** Multas por retraso. Ruta de alto riesgo: toca dinero y bloquea socios. */

export const POR_DIA = 10;        // pesos por día de retraso
export const TOPE = 100;          // multa máxima por préstamo
export const BLOQUEO = 50;        // con esta deuda pendiente, el socio queda bloqueado

/** Días entre dos fechas ISO (AAAA-MM-DD), sin contar horas. */
export function dias(desde: string, hasta: string): number {
  return Math.round((Date.parse(hasta) - Date.parse(desde)) / 86_400_000);
}

/** La multa de un préstamo devuelto el día `devuelto` que vencía el día `vence`. */
export function multa(vence: string, devuelto: string): number {
  const retraso = dias(vence, devuelto);
  return Math.min(TOPE, retraso * POR_DIA);
}
