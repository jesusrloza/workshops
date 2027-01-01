use std::collections::{HashMap, HashSet};
use std::env;
use std::error::Error;
use std::fmt;
use std::fs;

struct Peticion {
    ip: String,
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
            ruta: campos[6].to_string(),
            estado,
            bytes,
        })
    }
}

fn main() -> Result<(), Box<dyn Error>> {
    let archivo = env::args().nth(1).ok_or("falta el archivo del log")?;
    let texto = fs::read_to_string(&archivo).map_err(|e| format!("{archivo}: {e}"))?;
    Peticion::desde_linea("basura")?;
    let mut peticiones: Vec<Peticion> = Vec::new();
    let mut invalidas = 0;
    for (i, linea) in texto.lines().enumerate() {
        match Peticion::desde_linea(linea) {
            Ok(p) => peticiones.push(p),
            Err(e) => {
                eprintln!("línea {}: {e}", i + 1);
                invalidas += 1;
            }
        }
    }

    let ips: HashSet<&str> = peticiones.iter().map(|p| p.ip.as_str()).collect();
    let bytes: u64 = peticiones.iter().map(|p| p.bytes).sum();
    let errores = peticiones.iter().filter(|p| p.estado >= 400).count();
    let pct = errores as f64 * 100.0 / peticiones.len() as f64;
    let mut rutas: HashMap<&str, usize> = HashMap::new();
    for p in &peticiones {
        *rutas.entry(p.ruta.as_str()).or_insert(0) += 1;
    }
    let mut top: Vec<(&str, usize)> = rutas.into_iter().collect();
    top.sort_by(|a, b| b.1.cmp(&a.1).then(a.0.cmp(b.0)));

    println!("peticiones: {}", peticiones.len());
    println!("inválidas:  {invalidas}");
    println!("ips únicas: {}", ips.len());
    println!("bytes:      {bytes}");
    println!("errores:    {errores} ({pct:.1} %)");
    println!("top 3 rutas:");
    for (ruta, n) in top.iter().take(3) {
        println!("  {n:>8}  {ruta}");
    }
    Ok(())
}
