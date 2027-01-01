//! Resumen de un log de accesos: la versión en Rust de `referencia/logstats.py`
mod peticion;

use peticion::Peticion;
use std::collections::{BTreeMap, HashMap};
use std::fmt;
use std::hash::Hash;
use std::io::{self, BufRead};

pub struct Resumen {
    peticiones: usize,
    invalidas: usize,
    ips: HashMap<String, usize>,
    bytes: u64,
    errores: usize,
    n_top: usize,
    top: Vec<(String, usize)>,
    clases: BTreeMap<u16, usize>,
}

impl Resumen {
    /// Cuántas peticiones hay de cada clase de estado (2xx, 3xx…), de menor a mayor
    pub fn por_clase(&self) -> String {
        let mut texto = String::from("por clase:\n");
        for (clase, n) in &self.clases {
            let pct = *n as f64 * 100.0 / self.peticiones as f64;
            texto += &format!("  {clase}xx  {n:>8}  ({pct:.1} %)\n");
        }
        texto
    }

    /// Las `n` IP con más peticiones, con el mismo formato que el top de rutas
    pub fn top_ips(&self, n: usize) -> String {
        let cuenta: HashMap<&str, usize> =
            self.ips.iter().map(|(ip, n)| (ip.as_str(), *n)).collect();
        let mut texto = format!("top {n} ips:\n");
        for (ip, veces) in mas_frecuentes(cuenta, n) {
            texto += &format!("  {veces:>8}  {ip}\n");
        }
        texto
    }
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
        writeln!(f, "ips únicas: {}", self.ips.len())?;
        writeln!(f, "bytes:      {}", self.bytes)?;
        writeln!(f, "errores:    {} ({pct:.1} %)", self.errores)?;
        writeln!(f, "top {} rutas:", self.n_top)?;
        for (ruta, n) in &self.top {
            writeln!(f, "  {n:>8}  {ruta}")?;
        }
        Ok(())
    }
}

/// Cuenta cuántas veces aparece cada elemento.
///
/// ```
/// let cuenta = logstats::contar(["/", "/login", "/"].into_iter());
/// assert_eq!(cuenta["/"], 2);
/// assert_eq!(cuenta["/login"], 1);
/// ```
pub fn contar<T: Eq + Hash>(elementos: impl Iterator<Item = T>) -> HashMap<T, usize> {
    let mut cuenta = HashMap::new();
    for e in elementos {
        *cuenta.entry(e).or_insert(0) += 1;
    }
    cuenta
}

/// Los `n` más frecuentes, del que más al que menos; si empatan, en orden.
///
/// ```
/// use std::collections::HashMap;
///
/// let cuenta = HashMap::from([("/login", 2), ("/", 2), ("/api", 5)]);
/// let top = logstats::mas_frecuentes(cuenta, 2);
/// assert_eq!(top, [("/api", 5), ("/", 2)]);
/// ```
pub fn mas_frecuentes<T: Ord>(cuenta: HashMap<T, usize>, n: usize) -> Vec<(T, usize)> {
    let mut lista: Vec<(T, usize)> = cuenta.into_iter().collect();
    lista.sort_by(|a, b| b.1.cmp(&a.1).then(a.0.cmp(&b.0)));
    lista.truncate(n);
    lista
}

pub fn resumir(mut lector: impl BufRead, n_top: usize) -> io::Result<Resumen> {
    let mut peticiones = 0;
    let mut invalidas = 0;
    let mut bytes = 0;
    let mut errores = 0;
    let mut ips: HashMap<String, usize> = HashMap::new();
    let mut rutas: HashMap<String, usize> = HashMap::new();
    let mut clases: BTreeMap<u16, usize> = BTreeMap::new();
    let mut linea = String::new();
    let mut numero = 0;
    while lector.read_line(&mut linea)? > 0 {
        numero += 1;
        match Peticion::desde_linea(&linea) {
            Ok(p) => {
                peticiones += 1;
                bytes += p.bytes;
                if p.estado >= 400 {
                    errores += 1;
                }
                *ips.entry(p.ip).or_insert(0) += 1;
                *rutas.entry(p.ruta).or_insert(0) += 1;
                *clases.entry(p.estado / 100).or_insert(0) += 1;
            }
            Err(e) => {
                eprintln!("línea {numero}: {e}");
                invalidas += 1;
            }
        }
        linea.clear();
    }
    Ok(Resumen {
        peticiones,
        invalidas,
        ips,
        bytes,
        errores,
        n_top,
        top: mas_frecuentes(rutas, n_top),
        clases,
    })
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn log_vacio() {
        let resumen = resumir("".as_bytes(), 3).unwrap();
        assert_eq!(resumen.peticiones, 0);
        assert!(resumen.to_string().contains("errores:    0 (0.0 %)"));
    }

    #[test]
    fn por_clase() {
        let linea = |estado| format!("10.0.0.7 - - [x] \"GET / HTTP/1.1\" {estado} 512\n");
        let texto: String = [200, 404, 200, 503].map(linea).concat();
        let resumen = resumir(texto.as_bytes(), 3).unwrap();
        let esperado = "por clase:\n  2xx         2  (50.0 %)\n  4xx         1  (25.0 %)\n  5xx         1  (25.0 %)\n";
        assert_eq!(resumen.por_clase(), esperado);
    }

    #[test]
    fn cuenta_las_invalidas() {
        let texto = "basura\notra línea mala\n";
        assert_eq!(resumir(texto.as_bytes(), 3).unwrap().invalidas, 2);
    }
}
