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
}

fn main() {
    let p = Peticion::nueva("10.0.0.9", "GET", "/no-existe", 404, 1536);
    println!("{} {} {} → {}", p.ip, p.metodo, p.ruta, p.estado);
    println!("¿error? {}, {} KiB", p.es_error(), p.kib());
    println!("{p:?}");
}
