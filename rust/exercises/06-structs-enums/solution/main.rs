#[derive(Debug)]
struct Peticion {
    ip: String,
    metodo: String,
    ruta: String,
    estado: u16,
    bytes: u64,
}

impl Peticion {
    fn desde_linea(linea: &str) -> Option<Peticion> {
        let campos: Vec<&str> = linea.split_whitespace().collect();
        if campos.len() < 10 {
            return None;
        }
        Some(Peticion {
            ip: campos[0].to_string(),
            metodo: campos[5].trim_start_matches('"').to_string(),
            ruta: campos[6].to_string(),
            estado: campos[8].parse().unwrap_or(0),
            bytes: campos[9].parse().unwrap_or(0),
        })
    }

    fn es_error(&self) -> bool {
        self.estado >= 400
    }

    fn kib(&self) -> f64 {
        self.bytes as f64 / 1024.0
    }

    fn clase(&self) -> Clase {
        match self.estado {
            100..=199 => Clase::Informativa,
            200..=299 => Clase::Exito,
            300..=399 => Clase::Redireccion,
            400..=499 => Clase::ErrorCliente,
            500..=599 => Clase::ErrorServidor,
            otro => Clase::Otra(otro),
        }
    }
}

#[derive(Debug)]
enum Clase {
    Informativa,
    Exito,
    Redireccion,
    ErrorCliente,
    ErrorServidor,
    Otra(u16),
}

impl Clase {
    fn descripcion(&self) -> String {
        match self {
            Clase::Informativa => String::from("informativa"),
            Clase::Exito => String::from("éxito"),
            Clase::Redireccion => String::from("redirección"),
            Clase::ErrorCliente => String::from("error del cliente"),
            Clase::ErrorServidor => String::from("error del servidor"),
            Clase::Otra(estado) => format!("estado raro ({estado})"),
        }
    }
}

fn muestra(p: &Peticion) {
    let clase = p.clase();
    let texto = clase.descripcion();
    println!("{} {} {} → {clase:?}: {texto}", p.ip, p.metodo, p.ruta);
    if p.es_error() {
        println!("  ¡error! ({} KiB)", p.kib());
    }
}

fn main() {
    let lineas = [
        r#"10.0.0.7 - - [15/Dec/2026:10:00:01 +0000] "GET /index.html HTTP/1.1" 200 5120 "-" "curl/8.20""#,
        r#"10.0.0.9 - - [15/Dec/2026:10:00:02 +0000] "GET /no-existe HTTP/1.1" 404 1536 "-" "curl/8.20""#,
        "esto no es una línea de log",
    ];
    for linea in lineas {
        match Peticion::desde_linea(linea) {
            Some(p) => muestra(&p),
            None => println!("inválida: {linea}"),
        }
    }
}
