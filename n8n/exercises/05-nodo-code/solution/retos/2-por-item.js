// Run Once for Each Item: $json es el item actual y se devuelve un solo objeto
const inhabiles = new Set($('Pedir días inhábiles').all().map((d) => d.json.fecha));
const area = $('Pedir áreas').all().find((a) => a.json.clave === $json.area);
const plazo = area.json.plazo_dias;

const d = new Date($json.fecha + 'T12:00:00Z');
let dias = plazo;
while (dias > 0) {
  d.setUTCDate(d.getUTCDate() + 1);
  const iso = d.toISOString().slice(0, 10);
  if (d.getUTCDay() !== 0 && d.getUTCDay() !== 6 && !inhabiles.has(iso)) dias--;
}
const vence = d.toISOString().slice(0, 10);

return {
  json: {
    folio: $json.folio,
    area: $json.area,
    fecha: $json.fecha,
    plazo_dias: plazo,
    vence,
    dias_naturales: Math.round((new Date(vence) - new Date($json.fecha)) / 86400000),
  },
};
