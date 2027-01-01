#[derive(Debug)]
struct Peticion {
    ip: String,
    metodo: String,
    ruta: String,
    estado: u16,
    bytes: u64,
}

fn main() {
    let p = Peticion {
        ip: String::from("10.0.0.7"),
        metodo: String::from("GET"),
        ruta: String::from("/index.html"),
        estado: 200,
        bytes: 5120,
    };
    println!("{} pidió {}", p.ip, p.ruta);
    println!("{} → {} ({} bytes)", p.metodo, p.estado, p.bytes);
    println!("{p:?}");
    println!("{p:#?}");
}
