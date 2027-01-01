import { expect, test } from "bun:test";
import { crearPartida, salir, semilla, unir } from "../src/motor";

// Contrato: dos luciérnagas no se llaman igual. La repetida lleva « 2», « 3»…, y el nombre sigue sin pasar de 16 caracteres.
const nombre = (p: ReturnType<typeof crearPartida>, id: string, n: string) => unir(p, id, n)!.nombre;

test("un nombre repetido lleva un número", () => {
  const p = crearPartida(semilla(5));
  expect(nombre(p, "a", "Ana")).toBe("Ana");
  expect(nombre(p, "b", "Ana")).toBe("Ana 2");
  expect(nombre(p, "c", " Ana ")).toBe("Ana 3");
});

test("cuando se va alguien, su nombre queda libre", () => {
  const p = crearPartida(semilla(6));
  nombre(p, "a", "Ana");
  nombre(p, "b", "Ana");
  salir(p, "a");
  expect(nombre(p, "c", "Ana")).toBe("Ana");
});

test("el nombre vacío también se numera", () => {
  const p = crearPartida(semilla(7));
  expect(nombre(p, "a", "")).toBe("anónima");
  expect(nombre(p, "b", "  ")).toBe("anónima 2");
});

test("con el número, el nombre sigue sin pasar de 16 caracteres", () => {
  const p = crearPartida(semilla(8));
  expect(nombre(p, "a", "Luciérnaga veloz!")).toBe("Luciérnaga veloz");
  expect(nombre(p, "b", "Luciérnaga veloz!")).toBe("Luciérnaga vel 2");
});
