use std::collections::{HashMap, HashSet};
use std::env;
use std::error::Error;
use std::fmt;
use std::fs;
use std::hash::Hash;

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

struct Resumen {
    peticiones: usize,
    invalidas: usize,
    ips: usize,
    bytes: u64,
    errores: usize,
    n_top: usize,
    top: Vec<(String, usize)>,
}

impl fmt::Display for Resumen {
    fn fmt(&self, f: &mut fmt::Formatter) -> fmt::Result {
        let pct = if self.peticiones == 0 {
            0.0
        } else {
            self.errores as f64 * 100.0 / self.peticiones as f64
        };
        writeln!(f, "peticiones: {}", self.peticiones)?;
        writeln!(f, "inválidas:  {}", self.invalidas)?;
        writeln!(f, "ips únicas: {}", self.ips)?;
        writeln!(f, "bytes:      {}", self.bytes)?;
        writeln!(f, "errores:    {} ({pct:.1} %)", self.errores)?;
        writeln!(f, "top {} rutas:", self.n_top)?;
        for (ruta, n) in &self.top {
            writeln!(f, "  {n:>8}  {ruta}")?;
        }
        Ok(())
    }
}

fn contar<T: Eq + Hash>(elementos: impl Iterator<Item = T>) -> HashMap<T, usize> {
    let mut cuenta = HashMap::new();
    for e in elementos {
        *cuenta.entry(e).or_insert(0) += 1;
    }
    cuenta
}

fn mas_frecuentes<T: Ord>(cuenta: HashMap<T, usize>, n: usize) -> Vec<(T, usize)> {
    let mut lista: Vec<(T, usize)> = cuenta.into_iter().collect();
    lista.sort_by(|a, b| b.1.cmp(&a.1).then(a.0.cmp(&b.0)));
    lista.truncate(n);
    lista
}

fn resumir(texto: &str, n_top: usize) -> Resumen {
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
    let rutas = contar(peticiones.iter().map(|p| p.ruta.as_str()));
    let top = mas_frecuentes(rutas, n_top);
    Resumen {
        peticiones: peticiones.len(),
        invalidas,
        ips: ips.len(),
        bytes: peticiones.iter().map(|p| p.bytes).sum(),
        errores: peticiones.iter().filter(|p| p.estado >= 400).count(),
        n_top,
        top: top.into_iter().map(|(r, n)| (r.to_string(), n)).collect(),
    }
}

fn main() -> Result<(), Box<dyn Error>> {
    let archivo = env::args().nth(1).ok_or("falta el archivo del log")?;
    let texto = fs::read_to_string(&archivo).map_err(|e| format!("{archivo}: {e}"))?;
    let resumen = resumir(&texto, 3);
    print!("{resumen}");
    Ok(())
}
