import { expect, test } from "bun:test";
import { META, crearPartida, ganador, nuevaRonda, semilla, unir } from "../src/motor";

// Contrato: la ronda la gana quien llega a META puntos; luego todos vuelven a 0.
test("nadie gana antes de llegar a META", () => {
  const p = crearPartida(semilla(2));
  unir(p, "a", "Ana")!.puntos = META - 1;
  expect(ganador(p)).toBeUndefined();
});

test("gana quien más puntos tiene entre los que llegan a META", () => {
  const p = crearPartida(semilla(3));
  unir(p, "a", "Ana")!.puntos = META;
  unir(p, "b", "Beto")!.puntos = META + 2;
  expect(ganador(p)?.nombre).toBe("Beto");
});

test("una ronda nueva pone los puntos a 0 y no saca a nadie", () => {
  const p = crearPartida(semilla(4));
  unir(p, "a", "Ana")!.puntos = META;
  nuevaRonda(p);
  expect(p.jugadores.get("a")?.puntos).toBe(0);
  expect(ganador(p)).toBeUndefined();
});
