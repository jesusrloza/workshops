import { expect, test } from "bun:test";
import { MAX_JUGADORES, crearPartida, semilla, unir } from "../src/motor";

// Contrato: como mucho una luciérnaga por color.
test("caben MAX_JUGADORES (8) y la siguiente no entra", () => {
  const p = crearPartida(semilla(1));
  expect(MAX_JUGADORES).toBe(8);
  for (let i = 0; i < MAX_JUGADORES; i++) expect(unir(p, `j${i}`, `J${i}`)).not.toBeNull();
  expect(unir(p, "otra", "Otra")).toBeNull();
  expect(p.jugadores.size).toBe(MAX_JUGADORES);
  expect(p.jugadores.has("otra")).toBe(false);
});
