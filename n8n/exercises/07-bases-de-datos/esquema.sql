-- Base de la Dirección de Trámites: la tabla que llena n8n y el usuario con el que entra.
-- Uso: podman exec -i n8n-lab-db psql -U villa -d tramites < exercises/07-bases-de-datos/esquema.sql

CREATE TABLE solicitudes (
  folio        text PRIMARY KEY,               -- la clave: lo que hace posible el upsert
  fecha        date NOT NULL,
  tipo         text NOT NULL,
  area         char(3) NOT NULL,
  prioridad    text NOT NULL,
  estado       text NOT NULL,
  colonia      text,                           -- el nombre del ciudadano no se guarda aquí
  sincronizado timestamptz NOT NULL DEFAULT now()
);

-- n8n entra con su propio usuario: lee, inserta y actualiza; no borra ni cambia el esquema.
-- Contraseña de laboratorio; en un cliente, una larga y guardada solo en la credencial.
CREATE ROLE n8n_app LOGIN PASSWORD 'app-2026';
GRANT SELECT, INSERT, UPDATE ON solicitudes TO n8n_app;
