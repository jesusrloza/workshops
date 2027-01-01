#[derive(Debug)]
struct Peticion {
    ip: String,
    metodo: String,
    ruta: String,
    estado: u16,
    bytes: u64,
}

impl Peticion {
    fn nueva(ip: &str, metodo: &str, ruta: &str, estado: u16, bytes: u64) -> Self {
        Peticion {
            ip: ip.to_string(),
            metodo: metodo.to_string(),
            ruta: ruta.to_string(),
            estado,
            bytes,
        }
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
    let peticiones = [
        Peticion::nueva("10.0.0.7", "GET", "/index.html", 200, 5120),
        Peticion::nueva("10.0.0.9", "GET", "/no-existe", 404, 1536),
        Peticion::nueva("10.0.0.7", "GET", "/subida", 102, 0),
    ];
    for p in &peticiones {
        muestra(p);
    }
}
