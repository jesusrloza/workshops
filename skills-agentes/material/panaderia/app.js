import { validar } from "./encargos.js";

const form = document.querySelector("#encargo");
const aviso = document.querySelector("#aviso");

form.addEventListener("submit", (e) => {
  e.preventDefault();
  const encargo = Object.fromEntries(new FormData(form));
  const error = validar(encargo);
  aviso.textContent = error ?? `Listo, ${encargo.nombre}: ${encargo.piezas} piezas.`;
});
