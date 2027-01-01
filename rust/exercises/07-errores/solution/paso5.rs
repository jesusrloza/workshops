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

impl Peticion {
    fn desde_linea(linea: &str) -> Result<Peticion, ErrorLinea> {
        let campos: Vec<&str> = linea.split_whitespace().collect();
        if campos.len() < 10 {
            return Err(ErrorLinea::Corta(campos.len()));
        }
        let estado = campos[8].parse::<u16>()?;
        let bytes = campos[9].parse::<u64>()?;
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
    let texto = fs::read_to_string(&ruta)?;
    let mut bytes = 0;
    for (i, linea) in texto.lines().enumerate() {
        match Peticion::desde_linea(linea) {
            Ok(p) => {
                println!("{} {} {} → {}", p.ip, p.metodo, p.ruta, p.estado);
                bytes += p.bytes;
            }
            Err(e) => println!("línea {}: {e:?}", i + 1),
        }
    }
    println!("bytes: {bytes}");
    Ok(())
}
