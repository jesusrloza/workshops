//! Retos del 04. Cambia cada `todo!()` por tu código hasta que `cargo test` pase.
//! `&[u16]` es una lista de números **prestada**, de cualquier tamaño: el `&` se explica en el 05.
//! Por ahora, recórrela con `for &estado in estados` y tendrás cada número como un `u16`.
#![allow(unused_variables)] // los parámetros se usan cuando escribas tu solución

/// ⭐ "ERROR" si el estado es 400 o más; si no, "ok". Con un `if` que devuelve valor
pub fn etiqueta(estado: u16) -> &'static str {
    todo!()
}

/// ⭐ ¿El método solo lee? GET y HEAD sí; cualquier otro, no. Con `match`
pub fn es_lectura(metodo: &str) -> bool {
    todo!()
}

/// ⭐⭐ Cuántos estados de error (400 o más) hay en la lista
pub fn contar_errores(estados: &[u16]) -> usize {
    todo!()
}

/// ⭐⭐ Cuántas cifras tiene un número: 0 → 1, 5120 → 4 (para alinear columnas)
pub fn digitos(n: u64) -> u32 {
    todo!()
}

/// ⭐⭐⭐ Cuenta los éxitos (2xx), errores del cliente (4xx) y del servidor (5xx); el resto no cuenta
pub fn por_clase(estados: &[u16]) -> (u32, u32, u32) {
    todo!()
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn reto1_etiqueta() {
        assert_eq!(etiqueta(200), "ok");
        assert_eq!(etiqueta(399), "ok");
        assert_eq!(etiqueta(404), "ERROR");
    }

    #[test]
    fn reto2_es_lectura() {
        assert!(es_lectura("GET"));
        assert!(es_lectura("HEAD"));
        assert!(!es_lectura("POST"));
        assert!(!es_lectura("get"));
    }

    #[test]
    fn reto3_contar_errores() {
        assert_eq!(contar_errores(&[200, 404, 500, 301]), 2);
        assert_eq!(contar_errores(&[200]), 0);
        assert_eq!(contar_errores(&[]), 0);
    }

    #[test]
    fn reto4_digitos() {
        assert_eq!(digitos(0), 1);
        assert_eq!(digitos(9), 1);
        assert_eq!(digitos(10), 2);
        assert_eq!(digitos(5120), 4);
        assert_eq!(digitos(u64::MAX), 20);
    }

    #[test]
    fn reto5_por_clase() {
        assert_eq!(por_clase(&[200, 204, 404, 500, 301, 503]), (2, 1, 2));
        assert_eq!(por_clase(&[]), (0, 0, 0));
    }
}
