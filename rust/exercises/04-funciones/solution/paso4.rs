fn es_error(estado: u16) -> bool {
    estado >= 400
}

fn main() {
    let estado = 404;
    let etiqueta = if es_error(estado) { "ERROR" } else { "ok" };
    println!("{estado}: {etiqueta}");
}
