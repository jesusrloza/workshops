//! Retos del 03. Cambia cada `todo!()` por tu código hasta que `cargo test` pase.
//! La sintaxis de las funciones se ve en el 04: aquí solo rellenas el cuerpo.
//! El último valor de un bloque, sin `;`, es lo que devuelve la función.
#![allow(unused_variables)] // los parámetros se usan cuando escribas tu solución

/// ⭐ Convierte bytes a KiB con decimales: 1536 → 1.5
pub fn kib(bytes: u64) -> f64 {
    todo!()
}

/// ⭐ ¿Es un estado HTTP de error? (400 o más)
pub fn es_error(estado: u16) -> bool {
    todo!()
}

/// ⭐⭐ Suma dos contadores sin desbordar: si no cabe en un u32, `None`
pub fn suma_segura(a: u32, b: u32) -> Option<u32> {
    todo!()
}

/// ⭐⭐ Cuántos caracteres (no bytes) tiene una ruta: "/año" → 4
pub fn caracteres(ruta: &str) -> usize {
    todo!()
}

/// ⭐⭐⭐ Porcentaje de errores con un decimal: (1, 3) → 33.3. Sin peticiones, 0.0
pub fn porcentaje(errores: u32, total: u32) -> f64 {
    todo!()
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn reto1_kib() {
        assert_eq!(kib(1536), 1.5);
        assert_eq!(kib(0), 0.0);
    }

    #[test]
    fn reto2_es_error() {
        assert!(es_error(404));
        assert!(es_error(500));
        assert!(!es_error(200));
        assert!(!es_error(399));
    }

    #[test]
    fn reto3_suma_segura() {
        assert_eq!(suma_segura(2, 3), Some(5));
        assert_eq!(suma_segura(u32::MAX, 1), None);
    }

    #[test]
    fn reto4_caracteres() {
        assert_eq!(caracteres("/año"), 4);
        assert_eq!(caracteres("/año/señal"), 10);
    }

    #[test]
    fn reto5_porcentaje() {
        assert_eq!(porcentaje(1, 3), 33.3);
        assert_eq!(porcentaje(2, 8), 25.0);
        assert_eq!(porcentaje(0, 0), 0.0);
    }
}
