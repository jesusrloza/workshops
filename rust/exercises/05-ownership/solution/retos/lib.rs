//! Soluciones de los retos del 05.

/// ⭐ La versión de HTTP: la última palabra de la petición. "GET / HTTP/1.1" → "HTTP/1.1"
pub fn version(peticion: &str) -> &str {
    peticion.rsplit(' ').next().unwrap_or("")
}

/// ⭐ La ruta sin la *query string*: "/buscar?q=rust" → "/buscar"
pub fn sin_query(ruta: &str) -> &str {
    ruta.split('?').next().unwrap_or(ruta)
}

/// ⭐⭐ Añade una "/" al final de la ruta si no la tiene; si ya la tiene, no hace nada
pub fn agrega_barra(ruta: &mut String) {
    if !ruta.ends_with('/') {
        ruta.push('/');
    }
}

/// ⭐⭐ La extensión del archivo pedido, si la hay: "/img/logo.png" → Some("png")
pub fn extension(ruta: &str) -> Option<&str> {
    let archivo = ruta.rsplit('/').next().unwrap_or(ruta);
    let (_, ext) = archivo.rsplit_once('.')?;
    Some(ext)
}

/// ⭐⭐⭐ Separa "MÉTODO RUTA VERSIÓN" en tres vistas, sin copiar. Las que falten, ""
pub fn partes(peticion: &str) -> (&str, &str, &str) {
    let mut piezas = peticion.split_whitespace();
    let metodo = piezas.next().unwrap_or("");
    let ruta = piezas.next().unwrap_or("");
    let version = piezas.next().unwrap_or("");
    (metodo, ruta, version)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn reto1_version() {
        assert_eq!(version("GET /index.html HTTP/1.1"), "HTTP/1.1");
        assert_eq!(version("GET /"), "/");
    }

    #[test]
    fn reto2_sin_query() {
        assert_eq!(sin_query("/buscar?q=rust&p=2"), "/buscar");
        assert_eq!(sin_query("/index.html"), "/index.html");
    }

    #[test]
    fn reto3_agrega_barra() {
        let mut ruta = String::from("/docs");
        agrega_barra(&mut ruta);
        assert_eq!(ruta, "/docs/");
        agrega_barra(&mut ruta);
        assert_eq!(ruta, "/docs/");
    }

    #[test]
    fn reto4_extension() {
        assert_eq!(extension("/img/logo.png"), Some("png"));
        assert_eq!(extension("/js/app.min.js"), Some("js"));
        assert_eq!(extension("/api/usuarios"), None);
        assert_eq!(extension("/v1.2/usuarios"), None);
    }

    #[test]
    fn reto5_partes() {
        let peticion = String::from("POST /api/login HTTP/2.0");
        let (metodo, ruta, version) = partes(&peticion);
        assert_eq!((metodo, ruta, version), ("POST", "/api/login", "HTTP/2.0"));
        // son vistas de `peticion`, no copias: apuntan a su memoria
        assert_eq!(metodo.as_ptr(), peticion.as_ptr());
        assert_eq!(partes("GET"), ("GET", "", ""));
    }
}
