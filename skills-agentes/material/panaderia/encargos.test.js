import { test } from "node:test";
import assert from "node:assert/strict";
import { validar } from "./encargos.js";

test("un encargo completo es válido", () => {
  assert.equal(validar({ nombre: "Ana", piezas: "3" }), null);
});

test("sin nombre no hay encargo", () => {
  assert.equal(validar({ nombre: " ", piezas: "3" }), "Falta el nombre");
});

test("las piezas van de 1 a 50", () => {
  assert.equal(validar({ nombre: "Ana", piezas: "51" }), "Las piezas van de 1 a 50");
});
