//! Una línea del log de accesos, ya interpretada
use std::error::Error;
use std::fmt;

pub struct Peticion {
    pub ip: String,
    pub ruta: String,
    pub estado: u16,
    pub bytes: u64,
}

#[derive(Debug, PartialEq)]
pub enum ErrorLinea {
    Corta(usize),
    Estado(String),
    Bytes(String),
}

impl fmt::Display for ErrorLinea {
    fn fmt(&self, f: &mut fmt::Formatter) -> fmt::Result {
        match self {
            ErrorLinea::Corta(n) => write!(f, "faltan campos (tiene {n} de 10)"),
            ErrorLinea::Estado(texto) => write!(f, "el estado no es un número: {texto}"),
            ErrorLinea::Bytes(texto) => write!(f, "los bytes no son un número: {texto}"),
        }
    }
}

impl Error for ErrorLinea {}

impl Peticion {
    pub fn desde_linea(linea: &str) -> Result<Peticion, ErrorLinea> {
        let campos: Vec<&str> = linea.split_whitespace().collect();
        if campos.len() < 10 {
            return Err(ErrorLinea::Corta(campos.len()));
        }
        let estado = campos[8]
            .parse::<u16>()
            .map_err(|_| ErrorLinea::Estado(campos[8].to_string()))?;
        let bytes = campos[9]
            .parse::<u64>()
            .map_err(|_| ErrorLinea::Bytes(campos[9].to_string()))?;
        Ok(Peticion {
            ip: campos[0].to_string(),
            ruta: campos[6].to_string(),
            estado,
            bytes,
        })
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    const LINEA: &str = r#"10.0.0.51 - - [15/Dec/2026:10:00:00 +0000] "GET /static/app.js HTTP/1.1" 500 39055 "-" "curl/8.20""#;

    #[test]
    fn lee_una_linea_buena() {
        let p = Peticion::desde_linea(LINEA).unwrap();
        assert_eq!(p.ip, "10.0.0.51");
        assert_eq!(p.ruta, "/static/app.js");
        assert_eq!(p.estado, 500);
        assert_eq!(p.bytes, 39055);
    }

    #[test]
    fn linea_corta() {
        let error = Peticion::desde_linea("basura").err();
        assert_eq!(error, Some(ErrorLinea::Corta(1)));
    }

    #[test]
    fn estado_que_no_es_un_numero() {
        let linea = LINEA.replace(" 500 ", " 5OO ");
        let error = Peticion::desde_linea(&linea).err();
        assert_eq!(error, Some(ErrorLinea::Estado("5OO".to_string())));
    }
}
