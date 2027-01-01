// Fecha de vencimiento de cada solicitud en días hábiles: sin sábados, domingos ni días inhábiles.
// Modo: Run Once for All Items (se ejecuta una vez y recibe todos los items).

// Una vez para todos: los días inhábiles y el plazo de cada área
const inhabiles = new Set($('Pedir días inhábiles').all().map((d) => d.json.fecha));
const plazos = {};
for (const area of $('Pedir áreas').all()) {
  plazos[area.json.clave] = area.json.plazo_dias;
}

function sumaDiasHabiles(fecha, dias) {
  const d = new Date(fecha + 'T12:00:00Z'); // mediodía UTC: el cambio de zona horaria no mueve el día
  while (dias > 0) {
    d.setUTCDate(d.getUTCDate() + 1);
    const iso = d.toISOString().slice(0, 10);
    const finDeSemana = d.getUTCDay() === 0 || d.getUTCDay() === 6;
    if (!finDeSemana && !inhabiles.has(iso)) dias--;
  }
  return d.toISOString().slice(0, 10);
}

// Un item de salida por cada item de entrada
return $input.all().map(({ json: s }) => ({
  json: {
    folio: s.folio,
    area: s.area,
    fecha: s.fecha,
    plazo_dias: plazos[s.area],
    vence: sumaDiasHabiles(s.fecha, plazos[s.area]),
  },
}));
