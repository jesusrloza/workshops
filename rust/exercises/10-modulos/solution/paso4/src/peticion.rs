//! Una línea del log de accesos, ya interpretada
use std::error::Error;
use std::fmt;

pub struct Peticion {
    pub ip: String,
    pub ruta: String,
    pub estado: u16,
    pub bytes: u64,
}

#[derive(Debug)]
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
