//! Retos del 06. Cambia cada `todo!()` por tu código hasta que `cargo test` pase.
//! Los tipos ya están definidos: escribe solo el cuerpo de los métodos.
//! `pub` hace visible un tipo, un campo o un método fuera de este archivo (los tests lo necesitan;
//! los módulos se ven en el 10).
#![allow(unused_variables)] // los parámetros se usan cuando escribas tu solución

/// El método de una petición. `PartialEq` permite compararlos con `==` (y con `assert_eq!`)
#[derive(Debug, PartialEq)]
pub enum Metodo {
    Get,
    Post,
    Head,
    Otro(String),
}

/// La clase de un estado HTTP
#[derive(Debug, PartialEq)]
pub enum Clase {
    Informativa,
    Exito,
    Redireccion,
    ErrorCliente,
    ErrorServidor,
    Otra(u16),
}

/// Una línea del log, ya interpretada
#[derive(Debug, PartialEq)]
pub struct Peticion {
    pub ip: String,
    pub metodo: Metodo,
    pub ruta: String,
    pub estado: u16,
    pub bytes: u64,
}

impl Metodo {
    /// ⭐ "GET" → Metodo::Get, "POST" → Metodo::Post, "HEAD" → Metodo::Head; cualquier otro, Metodo::Otro
    pub fn desde(texto: &str) -> Metodo {
        todo!()
    }
}

impl Clase {
    /// ⭐ La clase de un estado: 1xx informativa, 2xx éxito… y cualquier otro, Otra(estado)
    pub fn desde(estado: u16) -> Clase {
        todo!()
    }

    /// ⭐⭐ ¿Es un error? Solo ErrorCliente y ErrorServidor
    pub fn es_error(&self) -> bool {
        todo!()
    }
}

impl Peticion {
    /// ⭐⭐ ¿Solo lee? Si el método es Get o Head
    pub fn es_lectura(&self) -> bool {
        todo!()
    }

    /// ⭐⭐⭐ Interpreta una línea del log. `None` si le faltan campos o si el estado no es un número.
    /// Los bytes pueden ser "-" (respuesta sin cuerpo): cuentan como 0; cualquier otro texto, `None`
    pub fn desde_linea(linea: &str) -> Option<Peticion> {
        todo!()
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    const LINEA: &str = r#"10.0.0.7 - - [15/Dec/2026:10:00:01 +0000] "POST /api/login HTTP/1.1" 401 87 "-" "curl/8.20""#;

    #[test]
    fn reto1_metodo() {
        assert_eq!(Metodo::desde("GET"), Metodo::Get);
        assert_eq!(Metodo::desde("POST"), Metodo::Post);
        assert_eq!(Metodo::desde("HEAD"), Metodo::Head);
        assert_eq!(Metodo::desde("PATCH"), Metodo::Otro(String::from("PATCH")));
    }

    #[test]
    fn reto2_clase() {
        assert_eq!(Clase::desde(101), Clase::Informativa);
        assert_eq!(Clase::desde(204), Clase::Exito);
        assert_eq!(Clase::desde(304), Clase::Redireccion);
        assert_eq!(Clase::desde(404), Clase::ErrorCliente);
        assert_eq!(Clase::desde(503), Clase::ErrorServidor);
        assert_eq!(Clase::desde(999), Clase::Otra(999));
    }

    #[test]
    fn reto3_es_error() {
        assert!(Clase::ErrorCliente.es_error());
        assert!(Clase::ErrorServidor.es_error());
        assert!(!Clase::Exito.es_error());
        assert!(!Clase::Otra(999).es_error());
    }

    #[test]
    fn reto4_es_lectura() {
        let mut p = Peticion {
            ip: String::from("10.0.0.7"),
            metodo: Metodo::Head,
            ruta: String::from("/"),
            estado: 200,
            bytes: 0,
        };
        assert!(p.es_lectura());
        p.metodo = Metodo::Otro(String::from("DELETE"));
        assert!(!p.es_lectura());
    }

    #[test]
    fn reto5_desde_linea() {
        let p = Peticion::desde_linea(LINEA).unwrap();
        assert_eq!(p.ip, "10.0.0.7");
        assert_eq!(p.metodo, Metodo::Post);
        assert_eq!(p.ruta, "/api/login");
        assert_eq!((p.estado, p.bytes), (401, 87));

        let sin_cuerpo = LINEA.replace(" 401 87 ", " 304 - ");
        assert_eq!(Peticion::desde_linea(&sin_cuerpo).unwrap().bytes, 0);

        assert_eq!(Peticion::desde_linea(&LINEA.replace("401", "abc")), None);
        assert_eq!(Peticion::desde_linea(&LINEA.replace(" 87 ", " 8k ")), None);
        assert_eq!(Peticion::desde_linea("esto no es una línea de log"), None);
    }
}
