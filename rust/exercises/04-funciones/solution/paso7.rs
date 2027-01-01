fn es_error(estado: u16) -> bool {
    estado >= 400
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
    }
    println!("peticiones: {}", peticiones.len());
    println!("bytes:      {total}");
    println!("errores:    {errores}");
}
