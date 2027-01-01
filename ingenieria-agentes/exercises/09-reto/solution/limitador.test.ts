import { expect, test } from "bun:test";
import { crearCubeta, permitir } from "../src/limitador";

// Contrato: como mucho `porSegundo` mensajes por segundo en cada conexión; lo que sobra se ignora.
// Cada conexión guarda su cubeta (en ws.data): al cerrar, desaparece con ella.
// El tiempo (`ahora`, en milisegundos) lo pasa quien llama: así se prueba sin esperar.

test("deja pasar porSegundo mensajes seguidos, y el siguiente no", () => {
  const c = crearCubeta(20, 1000);
  for (let i = 0; i < 20; i++) expect(permitir(c, 1000)).toBe(true);
  expect(permitir(c, 1000)).toBe(false);
});

test("se recupera con el tiempo: la mitad en medio segundo, nunca más de porSegundo de golpe", () => {
  const c = crearCubeta(20, 1000);
  for (let i = 0; i < 20; i++) permitir(c, 1000);
  let pasan = 0;
  for (let i = 0; i < 30; i++) if (permitir(c, 1500)) pasan++;
  expect(pasan).toBe(10);
  pasan = 0;
  for (let i = 0; i < 30; i++) if (permitir(c, 60_000)) pasan++;
  expect(pasan).toBe(20);
});

test("un ritmo sostenido de porSegundo pasa entero", () => {
  const c = crearCubeta(20, 0);
  for (let t = 0; t < 3000; t += 50) expect(permitir(c, t)).toBe(true);
});

test("los rechazados no cuentan: quien sigue insistiendo no queda bloqueado para siempre", () => {
  const c = crearCubeta(20, 0);
  for (let i = 0; i < 1000; i++) permitir(c, 0);
  expect(permitir(c, 100)).toBe(true); // en 100 ms se recuperan 2
});

test("cada conexión tiene su propia cubeta", () => {
  const a = crearCubeta(5, 0), b = crearCubeta(5, 0);
  for (let i = 0; i < 5; i++) permitir(a, 0);
  expect(permitir(a, 0)).toBe(false);
  expect(permitir(b, 0)).toBe(true);
});
