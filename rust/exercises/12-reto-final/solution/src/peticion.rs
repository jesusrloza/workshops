//! Una línea del log de accesos, ya interpretada
use regex::Regex;
use std::error::Error;
use std::fmt;
use std::sync::LazyLock;

/// La misma expresión regular que `referencia/logstats.py`
static LINEA: LazyLock<Regex> = LazyLock::new(|| {
    Regex::new(r#"^(\S+) \S+ \S+ \[[^\]]+\] "(\S+) (\S+) [^"]*" (\d{3}) (\d+)"#).unwrap()
});

pub struct Peticion {
    pub ip: String,
    pub ruta: String,
    pub estado: u16,
    pub bytes: u64,
}

#[derive(Debug, PartialEq)]
pub enum ErrorLinea {
    Formato,
    Estado(String),
    Bytes(String),
}

impl fmt::Display for ErrorLinea {
    fn fmt(&self, f: &mut fmt::Formatter) -> fmt::Result {
        match self {
            ErrorLinea::Formato => write!(f, "no tiene el formato de un log de accesos"),
            ErrorLinea::Estado(texto) => write!(f, "el estado no es un número: {texto}"),
            ErrorLinea::Bytes(texto) => write!(f, "los bytes no son un número: {texto}"),
        }
    }
}

impl Error for ErrorLinea {}

impl Peticion {
    pub fn desde_linea(linea: &str) -> Result<Peticion, ErrorLinea> {
        let c = LINEA.captures(linea).ok_or(ErrorLinea::Formato)?;
        let estado = c[4]
            .parse::<u16>()
            .map_err(|_| ErrorLinea::Estado(c[4].to_string()))?;
        let bytes = c[5]
            .parse::<u64>()
            .map_err(|_| ErrorLinea::Bytes(c[5].to_string()))?;
        Ok(Peticion {
            ip: c[1].to_string(),
            ruta: c[3].to_string(),
            estado,
            bytes,
        })
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    const BUENA: &str = r#"10.0.0.51 - - [15/Dec/2026:10:00:00 +0000] "GET /static/app.js HTTP/1.1" 500 39055 "-" "curl/8.20""#;

    #[test]
    fn lee_una_linea_buena() {
        let p = Peticion::desde_linea(BUENA).unwrap();
        assert_eq!(p.ip, "10.0.0.51");
        assert_eq!(p.ruta, "/static/app.js");
        assert_eq!(p.estado, 500);
        assert_eq!(p.bytes, 39055);
    }

    #[test]
    fn linea_sin_formato() {
        let error = Peticion::desde_linea("basura").err();
        assert_eq!(error, Some(ErrorLinea::Formato));
    }

    #[test]
    fn bytes_que_no_caben_en_u64() {
        let linea = BUENA.replace(" 39055 ", " 99999999999999999999 ");
        let error = Peticion::desde_linea(&linea).err();
        let esperado = ErrorLinea::Bytes("99999999999999999999".to_string());
        assert_eq!(error, Some(esperado));
    }
}
