//! Soluciones de los retos del 08.
use std::collections::{HashMap, HashSet};

/// Una línea del log, ya interpretada
#[derive(Debug)]
pub struct Peticion {
    pub ip: String,
    pub ruta: String,
    pub estado: u16,
    pub bytes: u64,
}

/// ⭐ Los bytes de todas las peticiones. `&[Peticion]` es un préstamo de un `Vec`
/// (o de un array) entero, como `&str` lo es de un `String`
pub fn total_bytes(peticiones: &[Peticion]) -> u64 {
    peticiones.iter().map(|p| p.bytes).sum()
}

/// ⭐ Las rutas de las peticiones con error (estado 400 o más), en el orden del log
pub fn rutas_con_error(peticiones: &[Peticion]) -> Vec<&str> {
    peticiones
        .iter()
        .filter(|p| p.estado >= 400)
        .map(|p| p.ruta.as_str())
        .collect()
}

/// ⭐⭐ Los estados distintos que aparecen, de menor a mayor
pub fn estados_distintos(peticiones: &[Peticion]) -> Vec<u16> {
    let unicos: HashSet<u16> = peticiones.iter().map(|p| p.estado).collect();
    let mut estados: Vec<u16> = unicos.into_iter().collect();
    estados.sort();
    estados
}

/// ⭐⭐ Cuántos bytes ha descargado cada IP
pub fn bytes_por_ip(peticiones: &[Peticion]) -> HashMap<&str, u64> {
    let mut por_ip = HashMap::new();
    for p in peticiones {
        *por_ip.entry(p.ip.as_str()).or_insert(0) += p.bytes;
    }
    por_ip
}

/// ⭐⭐⭐ Las `n` IP con más peticiones y cuántas hizo cada una: primero la que más;
/// si empatan, en orden alfabético
pub fn top_ips(peticiones: &[Peticion], n: usize) -> Vec<(&str, usize)> {
    let mut cuenta: HashMap<&str, usize> = HashMap::new();
    for p in peticiones {
        *cuenta.entry(p.ip.as_str()).or_insert(0) += 1;
    }
    let mut top: Vec<(&str, usize)> = cuenta.into_iter().collect();
    top.sort_by(|a, b| b.1.cmp(&a.1).then(a.0.cmp(b.0)));
    top.truncate(n);
    top
}

#[cfg(test)]
mod tests {
    use super::*;

    fn p(ip: &str, ruta: &str, estado: u16, bytes: u64) -> Peticion {
        Peticion {
            ip: ip.to_string(),
            ruta: ruta.to_string(),
            estado,
            bytes,
        }
    }

    fn log() -> Vec<Peticion> {
        vec![
            p("10.0.0.7", "/", 200, 5120),
            p("10.0.0.9", "/no-existe", 404, 1536),
            p("10.0.0.7", "/login", 500, 87),
            p("10.0.0.2", "/", 304, 0),
            p("10.0.0.9", "/no-existe", 404, 1536),
            p("10.0.0.2", "/", 200, 900),
        ]
    }

    #[test]
    fn reto1_total_bytes() {
        assert_eq!(total_bytes(&log()), 9179);
        assert_eq!(total_bytes(&[]), 0);
    }

    #[test]
    fn reto2_rutas_con_error() {
        let log = log();
        assert_eq!(
            rutas_con_error(&log),
            ["/no-existe", "/login", "/no-existe"]
        );
        assert!(rutas_con_error(&log[..1]).is_empty());
    }

    #[test]
    fn reto3_estados_distintos() {
        assert_eq!(estados_distintos(&log()), [200, 304, 404, 500]);
    }

    #[test]
    fn reto4_bytes_por_ip() {
        let log = log();
        let por_ip = bytes_por_ip(&log);
        assert_eq!(por_ip.len(), 3);
        assert_eq!(por_ip["10.0.0.7"], 5207);
        assert_eq!(por_ip["10.0.0.9"], 3072);
        assert_eq!(por_ip.get("10.0.0.2"), Some(&900));
        assert_eq!(por_ip.get("10.0.0.1"), None);
    }

    #[test]
    fn reto5_top_ips() {
        let log = log();
        assert_eq!(top_ips(&log, 2), [("10.0.0.2", 2), ("10.0.0.7", 2)]);
        assert_eq!(top_ips(&log, 10).len(), 3);
        assert!(top_ips(&log, 0).is_empty());
    }
}
