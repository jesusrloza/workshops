//! Soluciones de los retos del 09.
use std::collections::HashSet;
use std::error::Error;
use std::fmt;
use std::hash::Hash;

/// El método de una petición (del 06)
#[derive(Debug, PartialEq)]
pub enum Metodo {
    Get,
    Post,
    Head,
    Otro(String),
}

/// La clase de un estado HTTP (del 06)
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
    pub ruta: String,
    pub bytes: u64,
}

/// ⭐ Metodo::Get se muestra como "GET", Post como "POST", Head como "HEAD"
/// y Otro con su texto tal cual
impl fmt::Display for Metodo {
    fn fmt(&self, f: &mut fmt::Formatter) -> fmt::Result {
        match self {
            Metodo::Get => write!(f, "GET"),
            Metodo::Post => write!(f, "POST"),
            Metodo::Head => write!(f, "HEAD"),
            Metodo::Otro(texto) => write!(f, "{texto}"),
        }
    }
}

/// ⭐ Lo mismo que `Clase::desde` del 06, pero con el trait estándar:
/// así funcionan `Clase::from(404)` y `let c: Clase = 404.into()`
impl From<u16> for Clase {
    fn from(estado: u16) -> Clase {
        match estado {
            100..=199 => Clase::Informativa,
            200..=299 => Clase::Exito,
            300..=399 => Clase::Redireccion,
            400..=499 => Clase::ErrorCliente,
            500..=599 => Clase::ErrorServidor,
            otro => Clase::Otra(otro),
        }
    }
}

/// ⭐⭐ Los bytes de una línea del log (el campo 10). Si falta, el error dice
/// "faltan campos"; si no es un número, vale el error de `parse`
pub fn bytes_de(linea: &str) -> Result<u64, Box<dyn Error>> {
    let campo = linea.split_whitespace().nth(9).ok_or("faltan campos")?;
    Ok(campo.parse::<u64>()?)
}

/// ⭐⭐ El primer elemento que ya había aparecido antes, de cualquier tipo
/// que se pueda guardar en un `HashSet`
pub fn primero_repetido<T: Eq + Hash>(elementos: &[T]) -> Option<&T> {
    let mut vistos = HashSet::new();
    elementos.iter().find(|e| !vistos.insert(*e))
}

/// Algo que pesa unos bytes
pub trait Pesa {
    fn bytes(&self) -> u64;

    /// ⭐⭐⭐ Lo que pesa en KiB, sin decimales. Es un método con cuerpo por defecto:
    /// quien implementa `Pesa` lo recibe gratis
    fn kib(&self) -> u64 {
        self.bytes() / 1024
    }
}

/// ⭐⭐⭐ Una petición pesa sus bytes
impl Pesa for Peticion {
    fn bytes(&self) -> u64 {
        self.bytes
    }
}

/// ⭐⭐⭐ Una lista de peticiones pesa la suma de todas
impl Pesa for Vec<Peticion> {
    fn bytes(&self) -> u64 {
        self.iter().map(|p| p.bytes).sum()
    }
}

/// ⭐⭐⭐ El que más pesa de una lista de cualquier cosa que implemente `Pesa`
pub fn el_mas_pesado<T: Pesa>(cosas: &[T]) -> Option<&T> {
    cosas.iter().max_by_key(|c| c.bytes())
}

#[cfg(test)]
mod tests {
    use super::*;

    fn p(ruta: &str, bytes: u64) -> Peticion {
        Peticion {
            ruta: ruta.to_string(),
            bytes,
        }
    }

    #[test]
    fn reto1_display_metodo() {
        assert_eq!(Metodo::Get.to_string(), "GET");
        assert_eq!(Metodo::Post.to_string(), "POST");
        assert_eq!(format!("{}", Metodo::Head), "HEAD");
        assert_eq!(
            format!("[{}]", Metodo::Otro("PATCH".to_string())),
            "[PATCH]"
        );
    }

    #[test]
    fn reto2_from_clase() {
        assert_eq!(Clase::from(204), Clase::Exito);
        assert_eq!(Clase::from(101), Clase::Informativa);
        assert_eq!(Clase::from(301), Clase::Redireccion);
        let c: Clase = 404.into();
        assert_eq!(c, Clase::ErrorCliente);
        assert_eq!(Clase::from(503), Clase::ErrorServidor);
        assert_eq!(Clase::from(799), Clase::Otra(799));
    }

    #[test]
    fn reto3_bytes_de() {
        let buena = r#"10.0.0.7 - - [15/Dec/2026:10:00:00 +0000] "GET / HTTP/1.1" 200 5120 "-" "curl/8.20""#;
        assert_eq!(bytes_de(buena).unwrap(), 5120);
        let corta = bytes_de("10.0.0.7 - -").unwrap_err();
        assert_eq!(corta.to_string(), "faltan campos");
        let mala = r#"10.0.0.7 - - [15/Dec/2026:10:00:00 +0000] "GET / HTTP/1.1" 200 5k"#;
        assert_eq!(
            bytes_de(mala).unwrap_err().to_string(),
            "invalid digit found in string"
        );
    }

    #[test]
    fn reto4_primero_repetido() {
        assert_eq!(primero_repetido(&[3, 1, 4, 1, 5, 3]), Some(&1));
        assert_eq!(primero_repetido(&["/", "/login", "/"]), Some(&"/"));
        assert_eq!(primero_repetido(&[200, 404, 500]), None);
        assert_eq!(primero_repetido::<u16>(&[]), None);
    }

    #[test]
    fn reto5_pesa() {
        let log = vec![p("/", 5120), p("/foto.jpg", 204800), p("/login", 87)];
        assert_eq!(log[1].kib(), 200);
        assert_eq!(log.bytes(), 210007);
        assert_eq!(log.kib(), 205);
        assert_eq!(el_mas_pesado(&log), Some(&log[1]));
        let dias = vec![log, vec![p("/", 900)]];
        assert_eq!(el_mas_pesado(&dias).map(|d| d.len()), Some(3));
        assert_eq!(el_mas_pesado::<Peticion>(&[]), None);
    }
}
