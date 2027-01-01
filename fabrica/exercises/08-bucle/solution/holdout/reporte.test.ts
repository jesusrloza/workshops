import { expect, test } from "bun:test";
import { leerMinutos, pendientes } from "./reporte";

const medida = (commit: string, a: boolean, b: boolean) => ({ commit, medido: "", resultados: [{ id: "a", nombre: "A", pasa: a }, { id: "b", nombre: "B", pasa: b }] });

test("distingue lo que se rompió de lo que nunca pasó", () => {
  const p = pendientes([medida("c1", true, false), medida("c2", false, false), medida("c3", false, false)]);
  expect(p.map((x) => [x.id, x.rompio])).toEqual([["a", "c2"], ["b", null]]);
});
test("lo que falló antes y hoy pasa no queda pendiente", () => {
  expect(pendientes([medida("c1", false, true), medida("c2", true, true)])).toEqual([]);
});
test("los minutos se suman por ticket y una línea rara es un error", () => {
  expect([...leerMinutos("8,4\n12,6\n8,1.5\n")]).toEqual([[8, 5.5], [12, 6]]);
  expect(() => leerMinutos("8,cuatro")).toThrow("no entiendo");
});
