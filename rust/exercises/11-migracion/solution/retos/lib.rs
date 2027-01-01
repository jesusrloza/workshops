//! Soluciones de los retos del 11.

/// ⭐ `sum(xs) / len(xs) if xs else 0.0`
pub fn promedio(xs: &[u64]) -> f64 {
    if xs.is_empty() {
        0.0
    } else {
        xs.iter().sum::<u64>() as f64 / xs.len() as f64
    }
}

/// ⭐⭐ `a // b` de Python: redondea hacia abajo, no hacia el cero
pub fn div_python(a: i64, b: i64) -> i64 {
    let q = a / b;
    if a % b != 0 && (a < 0) != (b < 0) {
        q - 1
    } else {
        q
    }
}

/// ⭐⭐ `a % b` de Python: el resto lleva el signo de `b`
pub fn mod_python(a: i64, b: i64) -> i64 {
    a - b * div_python(a, b)
}

/// ⭐⭐ `s[:n]` de Python: los `n` primeros **caracteres** (o todo, si hay menos)
pub fn cortar(s: &str, n: usize) -> &str {
    match s.char_indices().nth(n) {
        Some((i, _)) => &s[..i],
        None => s,
    }
}

/// ⭐⭐⭐ `int(s)` de Python, solo con cifras ASCII: espacios alrededor, un signo
/// opcional y guiones bajos sueltos **entre** cifras. `None` si Python daría
/// `ValueError` o si el número no cabe en un `i64`
pub fn int_python(s: &str) -> Option<i64> {
    let s = s.trim();
    let cuerpo = s.strip_prefix(['+', '-']).unwrap_or(s);
    // "" da un solo grupo vacío, así que también se rechaza
    let cifras_ok = |grupo: &str| !grupo.is_empty() && grupo.chars().all(|c| c.is_ascii_digit());
    if !cuerpo.split('_').all(cifras_ok) {
        return None;
    }
    s.replace('_', "").parse().ok()
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn reto1_promedio() {
        assert_eq!(promedio(&[1, 2]), 1.5);
        assert_eq!(promedio(&[150, 60000, 0]), 20050.0);
        assert_eq!(promedio(&[]), 0.0);
    }

    #[test]
    fn reto2_div_python() {
        assert_eq!(div_python(7, 2), 3);
        assert_eq!(div_python(-7, 2), -4);
        assert_eq!(div_python(7, -2), -4);
        assert_eq!(div_python(-7, -2), 3);
        assert_eq!(div_python(6, -3), -2);
    }

    #[test]
    fn reto3_mod_python() {
        assert_eq!(mod_python(7, 2), 1);
        assert_eq!(mod_python(-7, 2), 1);
        assert_eq!(mod_python(7, -2), -1);
        assert_eq!(mod_python(-7, -2), -1);
        assert_eq!(mod_python(6, -3), 0);
    }

    #[test]
    fn reto4_cortar() {
        assert_eq!(cortar("/año/señal", 3), "/añ");
        assert_eq!(cortar("/año/señal", 0), "");
        assert_eq!(cortar("abc", 10), "abc");
    }

    #[test]
    fn reto5_int_python() {
        assert_eq!(int_python(" 3 "), Some(3));
        assert_eq!(int_python("\t42\n"), Some(42));
        assert_eq!(int_python("+3"), Some(3));
        assert_eq!(int_python("-1_0"), Some(-10));
        assert_eq!(int_python("007"), Some(7));
        assert_eq!(int_python("1_000"), Some(1000));
        for malo in ["", " ", "+", "1__0", "_1", "1_", "+_1", "0x1f", "1 000"] {
            assert_eq!(int_python(malo), None, "{malo:?}");
        }
        assert_eq!(int_python("9223372036854775807"), Some(i64::MAX));
        assert_eq!(int_python("9223372036854775808"), None);
    }
}
