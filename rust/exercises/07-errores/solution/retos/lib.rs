//! Soluciones de los retos del 07.

/// Lo que puede fallar al interpretar una línea del log
#[derive(Debug, PartialEq)]
pub enum ErrorLinea {
    /// La línea tiene menos de 10 campos (lleva cuántos tiene)
    Corta(usize),
    /// El estado no es un número entre 100 y 599 (lleva el texto)
    Estado(String),
    /// Los bytes no son un número ni `-` (lleva el texto)
    Bytes(String),
}

/// Una línea del log, ya interpretada
#[derive(Debug, PartialEq)]
pub struct Peticion {
    pub ip: String,
    pub ruta: String,
    pub estado: u16,
    pub bytes: u64,
}

/// ⭐ La ruta (el séptimo campo) de una línea, o `None` si no tiene tantos campos.
/// Usa `get` y el operador `?`, sin `if` ni `match`
pub fn ruta(linea: &str) -> Option<String> {
    let campos: Vec<&str> = linea.split_whitespace().collect();
    let ruta = campos.get(6)?;
    Some(ruta.to_string())
}

/// ⭐ El estado como número, o `ErrorLinea::Estado` con el texto si no lo es
pub fn estado(texto: &str) -> Result<u16, ErrorLinea> {
    texto
        .parse()
        .map_err(|_| ErrorLinea::Estado(texto.to_string()))
}

/// ⭐⭐ Los bytes como número; `-` (una respuesta sin cuerpo) cuenta como 0.
/// Cualquier otro texto, `ErrorLinea::Bytes`
pub fn bytes(texto: &str) -> Result<u64, ErrorLinea> {
    if texto == "-" {
        return Ok(0);
    }
    texto
        .parse()
        .map_err(|_| ErrorLinea::Bytes(texto.to_string()))
}

impl Peticion {
    /// ⭐⭐ Interpreta una línea con `estado`, `bytes` y `?`. Además, un estado fuera
    /// de 100..=599 (como 999) también es `ErrorLinea::Estado`
    pub fn desde_linea(linea: &str) -> Result<Peticion, ErrorLinea> {
        let campos: Vec<&str> = linea.split_whitespace().collect();
        if campos.len() < 10 {
            return Err(ErrorLinea::Corta(campos.len()));
        }
        let estado = estado(campos[8])?;
        if !(100..=599).contains(&estado) {
            return Err(ErrorLinea::Estado(campos[8].to_string()));
        }
        Ok(Peticion {
            ip: campos[0].to_string(),
            ruta: campos[6].to_string(),
            estado,
            bytes: bytes(campos[9])?,
        })
    }
}

/// ⭐⭐⭐ Suma los bytes de todas las líneas del texto. La primera línea inválida
/// lo detiene todo: `Err((número de línea, contando desde 1, y su error))`
pub fn bytes_totales(texto: &str) -> Result<u64, (usize, ErrorLinea)> {
    let mut total = 0;
    for (i, linea) in texto.lines().enumerate() {
        let p = Peticion::desde_linea(linea).map_err(|e| (i + 1, e))?;
        total += p.bytes;
    }
    Ok(total)
}

#[cfg(test)]
mod tests {
    use super::*;

    const LINEA: &str = r#"10.0.0.7 - - [15/Dec/2026:10:00:01 +0000] "POST /api/login HTTP/1.1" 401 87 "-" "curl/8.20""#;

    #[test]
    fn reto1_ruta() {
        assert_eq!(ruta(LINEA), Some(String::from("/api/login")));
        assert_eq!(
            ruta("10.0.0.7 - - [15/Dec/2026:10:00:01 +0000] \"GET"),
            None
        );
        assert_eq!(ruta(""), None);
    }

    #[test]
    fn reto2_estado() {
        assert_eq!(estado("404"), Ok(404));
        assert_eq!(estado("2OO"), Err(ErrorLinea::Estado(String::from("2OO"))));
        assert_eq!(estado("-1"), Err(ErrorLinea::Estado(String::from("-1"))));
    }

    #[test]
    fn reto3_bytes() {
        assert_eq!(bytes("5120"), Ok(5120));
        assert_eq!(bytes("-"), Ok(0));
        assert_eq!(bytes("8k"), Err(ErrorLinea::Bytes(String::from("8k"))));
    }

    #[test]
    fn reto4_desde_linea() {
        let p = Peticion::desde_linea(LINEA).unwrap();
        assert_eq!((p.ip.as_str(), p.ruta.as_str()), ("10.0.0.7", "/api/login"));
        assert_eq!((p.estado, p.bytes), (401, 87));
        let sin_cuerpo = LINEA.replace(" 401 87 ", " 304 - ");
        assert_eq!(Peticion::desde_linea(&sin_cuerpo).unwrap().bytes, 0);
        let mal = |de: &str, a: &str| Peticion::desde_linea(&LINEA.replace(de, a));
        assert_eq!(
            mal(" 401 ", " 4O1 "),
            Err(ErrorLinea::Estado(String::from("4O1")))
        );
        assert_eq!(
            mal(" 401 ", " 999 "),
            Err(ErrorLinea::Estado(String::from("999")))
        );
        assert_eq!(
            mal(" 87 ", " 8k "),
            Err(ErrorLinea::Bytes(String::from("8k")))
        );
        assert_eq!(
            Peticion::desde_linea("esto no es una línea"),
            Err(ErrorLinea::Corta(5))
        );
    }

    #[test]
    fn reto5_bytes_totales() {
        let buena = LINEA;
        let sin_cuerpo = LINEA.replace(" 401 87 ", " 304 - ");
        let mala = LINEA.replace(" 87 ", " 8k ");
        assert_eq!(
            bytes_totales(&format!("{buena}\n{sin_cuerpo}\n{buena}\n")),
            Ok(174)
        );
        assert_eq!(bytes_totales(""), Ok(0));
        let texto = format!("{buena}\n{mala}\nesto no\n");
        assert_eq!(
            bytes_totales(&texto),
            Err((2, ErrorLinea::Bytes(String::from("8k"))))
        );
    }
}
