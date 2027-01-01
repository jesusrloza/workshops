//! Números con buena cara para una persona

/// ⭐ El porcentaje con un decimal y el signo; con `total` cero, 0.0 %.
///
/// ```
/// use retos_10::formato::porcentaje;
///
/// assert_eq!(porcentaje(150, 1000), "15.0 %");
/// assert_eq!(porcentaje(1, 3), "33.3 %");
/// assert_eq!(porcentaje(0, 0), "0.0 %");
/// ```
pub fn porcentaje(parte: usize, total: usize) -> String {
    let pct = if total == 0 {
        0.0
    } else {
        parte as f64 * 100.0 / total as f64
    };
    format!("{pct:.1} %")
}

/// ⭐⭐ El número con comas cada tres cifras.
///
/// ```
/// use retos_10::formato::miles;
///
/// assert_eq!(miles(27832201), "27,832,201");
/// assert_eq!(miles(1000), "1,000");
/// assert_eq!(miles(999), "999");
/// assert_eq!(miles(0), "0");
/// ```
pub fn miles(n: u64) -> String {
    let cifras = n.to_string();
    let mut texto = String::new();
    for (i, c) in cifras.chars().enumerate() {
        if i > 0 && (cifras.len() - i).is_multiple_of(3) {
            texto.push(',');
        }
        texto.push(c);
    }
    texto
}

/// ⭐⭐ Los bytes en la unidad más grande que dé al menos 1 (B, KiB, MiB, GiB),
/// con un decimal salvo en bytes.
///
/// ```
/// use retos_10::formato::humano;
///
/// assert_eq!(humano(512), "512 B");
/// assert_eq!(humano(1536), "1.5 KiB");
/// assert_eq!(humano(27832201), "26.5 MiB");
/// assert_eq!(humano(1 << 30), "1.0 GiB");
/// ```
pub fn humano(bytes: u64) -> String {
    let unidades = ["KiB", "MiB", "GiB"];
    if bytes < 1024 {
        return format!("{bytes} B");
    }
    let mut valor = bytes as f64 / 1024.0;
    let mut i = 0;
    while valor >= 1024.0 && i < unidades.len() - 1 {
        valor /= 1024.0;
        i += 1;
    }
    format!("{valor:.1} {}", unidades[i])
}

/// ⭐⭐⭐ Una línea por fila: dos espacios, el número alineado a la derecha
/// con el ancho del número más largo, dos espacios y el texto.
///
/// ```
/// use retos_10::formato::tabla;
///
/// let filas = [("/index.html", 1320), ("/login", 7), ("/", 95)];
/// assert_eq!(tabla(&filas), "  1320  /index.html\n     7  /login\n    95  /\n");
/// assert_eq!(tabla(&[]), "");
/// ```
pub fn tabla(filas: &[(&str, usize)]) -> String {
    let ancho = filas
        .iter()
        .map(|(_, n)| n.to_string().len())
        .max()
        .unwrap_or(0);
    filas
        .iter()
        .map(|(texto, n)| format!("  {n:>ancho$}  {texto}\n"))
        .collect()
}
