import { expect, test } from "bun:test";
import { type Estado, type Tarea, elegir, errores } from "./cola";

const t = (ticket: number, archivos: string[], espera: number[] = []): Tarea =>
  ({ ticket, titulo: "", rama: `cola-${ticket}-x`, archivos, criterios: ["algo"], espera });
const ver = (tareas: Tarea[], estados: [number, Estado][] = []) => {
  const { entran, esperan } = elegir(tareas, new Map(estados));
  return { entran: entran.map((x) => x.ticket), esperan: Object.fromEntries(esperan.map((e) => [e.ticket, e.motivo])) };
};

test("dos tareas con un archivo en común no entran juntas, y la de detrás puede adelantar", () => {
  expect(ver([t(1, ["a"]), t(2, ["a", "b"]), t(3, ["c"])])).toEqual({ entran: [1, 3], esperan: { 2: "a lo tiene #1" } });
});

test("lo que espera tu firma o está detenido sigue ocupando sus archivos; lo hecho, no", () => {
  const dos = [t(1, ["a"]), t(2, ["a"])];
  expect(ver(dos, [[1, "firma"]]).entran).toEqual([]);
  expect(ver(dos, [[1, "detenida"]]).entran).toEqual([]);
  expect(ver(dos, [[1, "hecha"]]).entran).toEqual([2]);
});

test("el cupo es 3 y cuenta lo que espera tu firma", () => {
  const cuatro = [t(1, ["a"]), t(2, ["b"]), t(3, ["c"]), t(4, ["d"])];
  expect(ver(cuatro).entran).toEqual([1, 2, 3]);
  expect(ver(cuatro, [[1, "firma"], [2, "firma"], [3, "firma"]])).toEqual({ entran: [], esperan: { 4: "el cupo de 3 está lleno" } });
});

test("lo que mueve dinero va solo: ni entra con otras ni deja entrar", () => {
  const m = t(1, ["src/multas.ts"]), o = t(2, ["b"]);
  expect(ver([m, o]).entran).toEqual([1]);
  expect(ver([o, m]).entran).toEqual([2]);
});

test("una tarea espera a la otra hasta que está hecha, no solo en verde", () => {
  const dos = [t(1, ["a"]), t(2, ["b"], [1])];
  expect(ver(dos, [[1, "firma"]]).esperan).toEqual({ 2: "va después de #1" });
  expect(ver(dos, [[1, "hecha"]]).entran).toEqual([2]);
});

test("rechaza una cola que se atascaría", () => {
  expect(errores([t(1, ["a"], [2]), t(2, ["b"], [1])])).toEqual(["se esperan en círculo: #1, #2"]);
  expect(errores([t(1, ["a"], [9])])).toEqual(["#1: espera a #9, que no está en la cola"]);
  expect(errores([t(1, ["a"]), t(2, ["b"], [1])])).toEqual([]);
});
