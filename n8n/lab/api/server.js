// API simulada de la Dirección de Trámites de Villa Ejemplo (datos sintéticos).
// Solo módulos de Node, para correr con el node que trae la imagen de n8n.
// Los datos viven en memoria: al reiniciar el contenedor se vuelve a datos.json.
const http = require('node:http');
const datos = require('./datos.json');
const CLAVE = process.env.API_KEY || 'villa-2026';
const PUERTO = 8080;
const ESTADOS = ['recibida', 'turnada', 'atendida'];
const LIMITE = 3;   // PATCH por segundo
let recientes = [];
const porClave = new Map();   // Idempotency-Key → solicitud creada (09)

const responde = (res, codigo, cuerpo) => {
  res.writeHead(codigo, { 'Content-Type': 'application/json; charset=utf-8' });
  res.end(JSON.stringify(cuerpo, null, 2) + '\n');
};

const leeCuerpo = (req) => new Promise((ok, mal) => {
  let t = '';
  req.on('data', (c) => { t += c; if (t.length > 1e5) req.destroy(); });
  req.on('end', () => { try { ok(t ? JSON.parse(t) : {}); } catch { mal(new Error('JSON no válido')); } });
});

const siguienteFolio = () => {
  const n = Math.max(...datos.solicitudes.map((s) => s.id)) + 1;
  return { id: n, folio: `OP-2026-${String(n).padStart(4, '0')}` };
};

process.on('SIGTERM', () => process.exit(0)); // node como PID 1 no para solo

http.createServer(async (req, res) => {
  const url = new URL(req.url, 'http://api');
  const ruta = url.pathname.replace(/\/+$/, '');
  console.log(new Date().toISOString(), req.method, req.url);

  if (ruta === '/salud') return responde(res, 200, { estado: 'ok' });
  if (!ruta.startsWith('/api/')) return responde(res, 404, { error: 'No existe' });
  if (req.headers['x-api-key'] !== CLAVE) return responde(res, 401, { error: 'Falta la cabecera X-API-Key o no es válida' });

  if (req.method === 'GET' && ruta === '/api/areas') return responde(res, 200, datos.areas);
  if (req.method === 'GET' && ruta === '/api/dias-inhabiles') return responde(res, 200, datos.dias_inhabiles);

  if (req.method === 'GET' && ruta === '/api/solicitudes') {
    let lista = datos.solicitudes;
    for (const campo of ['estado', 'area', 'prioridad']) {
      const v = url.searchParams.get(campo);
      if (v) lista = lista.filter((s) => s[campo] === v);
    }
    const pagina = Math.max(1, Number(url.searchParams.get('pagina')) || 1);
    const porPagina = Math.min(50, Math.max(1, Number(url.searchParams.get('por_pagina')) || 50));
    const total = lista.length;
    return responde(res, 200, {
      pagina, por_pagina: porPagina, total, paginas: Math.ceil(total / porPagina),
      datos: lista.slice((pagina - 1) * porPagina, pagina * porPagina),
    });
  }

  const m = ruta.match(/^\/api\/solicitudes\/(OP-\d{4}-\d{4})$/);
  if (req.method === 'GET' && m) {
    const s = datos.solicitudes.find((x) => x.folio === m[1]);
    return s ? responde(res, 200, s) : responde(res, 404, { error: `No existe el folio ${m[1]}` });
  }

  if (req.method === 'POST' && ruta === '/api/solicitudes') {
    let b;
    try { b = await leeCuerpo(req); } catch (e) { return responde(res, 400, { error: e.message }); }
    // Misma Idempotency-Key que una petición anterior que salió bien: la misma solicitud, sin crear otra
    const clave = req.headers['idempotency-key'];
    if (clave && porClave.has(clave)) return responde(res, 200, porClave.get(clave));
    const faltan = ['tipo', 'area', 'nombre', 'colonia'].filter((c) => !b[c] || typeof b[c] !== 'string');
    if (faltan.length) return responde(res, 422, { error: 'Faltan campos', faltan });
    if (!datos.areas.some((a) => a.clave === b.area)) return responde(res, 422, { error: `Área desconocida: ${b.area}` });
    const s = {
      ...siguienteFolio(), fecha: new Date().toISOString().slice(0, 10), tipo: b.tipo, area: b.area,
      prioridad: b.prioridad === 'alta' ? 'alta' : 'normal', estado: 'recibida',
      ciudadano: { nombre: b.nombre, colonia: b.colonia },
    };
    datos.solicitudes.push(s);
    if (clave) porClave.set(clave, s);
    return responde(res, 201, s);
  }

  // Cambiar el estado: como muchas APIs reales, acepta pocas peticiones por segundo
  if (req.method === 'PATCH' && m) {
    const ahora = Date.now();
    recientes = recientes.filter((t) => ahora - t < 1000);
    if (recientes.length >= LIMITE) {
      res.setHeader('Retry-After', '1');
      return responde(res, 429, { error: `Demasiadas peticiones: máximo ${LIMITE} por segundo` });
    }
    recientes.push(ahora);
    const s = datos.solicitudes.find((x) => x.folio === m[1]);
    if (!s) return responde(res, 404, { error: `No existe el folio ${m[1]}` });
    let b;
    try { b = await leeCuerpo(req); } catch (e) { return responde(res, 400, { error: e.message }); }
    if (!ESTADOS.includes(b.estado)) return responde(res, 422, { error: `Estado no válido. Usa: ${ESTADOS.join(', ')}` });
    s.estado = b.estado;
    return responde(res, 200, s);
  }

  return responde(res, 404, { error: 'No existe' });
}).listen(PUERTO, () => console.log(`API de Villa Ejemplo en el puerto ${PUERTO}`));
