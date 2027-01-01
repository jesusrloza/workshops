fn es_error(estado: u16) -> bool {
    estado >= 400
}

fn clase(estado: u16) -> &'static str {
    match estado {
        100..=199 => "informativa",
        200..=299 => "éxito",
        300..=399 => "redirección",
        400..=499 => "error del cliente",
        500..=599 => "error del servidor",
        _ => "desconocida",
    }
}

fn legible(bytes: u64) -> String {
    let unidades = ["B", "KiB", "MiB", "GiB"];
    let mut valor = bytes as f64;
    let mut i = 0;
    while valor >= 1024.0 && i < unidades.len() - 1 {
        valor /= 1024.0;
        i += 1;
    }
    format!("{valor:.1} {}", unidades[i])
}

fn main() {
    let peticiones: [(u16, u64); 5] = [(200, 5120), (301, 128), (200, 2048), (404, 512), (500, 0)];
    let mut total = 0;
    let mut errores = 0;
    for (estado, bytes) in peticiones {
        total += bytes;
        if es_error(estado) {
            errores += 1;
        }
        println!("{estado}  {:<20} {:>9}", clase(estado), legible(bytes));
    }
    println!("peticiones: {}", peticiones.len());
    println!("bytes:      {}", legible(total));
    println!("errores:    {errores}");
}
