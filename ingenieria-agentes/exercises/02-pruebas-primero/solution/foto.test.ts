import { expect, test } from "bun:test";
import { avanzar, crearPartida, dirigir, foto, semilla, unir } from "../src/motor";

// Caracterización: congela lo que hoy envía el servidor al navegador. El cliente depende de esta forma.
test("la foto que recibe el navegador", () => {
  const p = crearPartida(semilla(42));
  unir(p, "a", "Ana");
  unir(p, "b", "Luis");
  dirigir(p, "a", { x: 1, y: 1 });
  avanzar(p, 0.5);
  expect(foto(p)).toMatchSnapshot();
});
