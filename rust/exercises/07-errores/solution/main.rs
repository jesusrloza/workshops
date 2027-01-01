use std::env;
use std::error::Error;
use std::fs;

#[derive(Debug)]
struct Peticion {
    ip: String,
    metodo: String,
    ruta: String,
    estado: u16,
    bytes: u64,
}

#[derive(Debug)]
enum ErrorLinea {
    Corta(usize),
    Estado(String),
    Bytes(String),
}

impl ErrorLinea {
    fn descripcion(&self) -> String {
        match self {
            ErrorLinea::Corta(n) => format!("faltan campos (tiene {n} de 10)"),
            ErrorLinea::Estado(texto) => format!("el estado no es un número: {texto}"),
            ErrorLinea::Bytes(texto) => format!("los bytes no son un número: {texto}"),
        }
    }
}

impl Peticion {
    fn desde_linea(linea: &str) -> Result<Peticion, ErrorLinea> {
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
            metodo: campos[5].trim_start_matches('"').to_string(),
            ruta: campos[6].to_string(),
            estado,
            bytes,
        })
    }
}

fn main() -> Result<(), Box<dyn Error>> {
    let ruta = env::args().nth(1).ok_or("falta el archivo del log")?;
    let texto = fs::read_to_string(&ruta).map_err(|e| format!("{ruta}: {e}"))?;
    let mut validas = 0;
    let mut bytes = 0;
    for (i, linea) in texto.lines().enumerate() {
        match Peticion::desde_linea(linea) {
            Ok(p) => {
                println!("{} {} {} → {}", p.ip, p.metodo, p.ruta, p.estado);
                validas += 1;
                bytes += p.bytes;
            }
            Err(e) => eprintln!("línea {}: {}", i + 1, e.descripcion()),
        }
    }
    println!("válidas: {validas}, bytes: {bytes}");
    Ok(())
}
