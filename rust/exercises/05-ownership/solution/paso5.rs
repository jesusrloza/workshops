fn registra(ruta: &str) {
    println!("petición a {ruta}");
}

fn main() {
    let ruta = String::from("/index.html");
    registra(&ruta);
    registra(&ruta);
    registra("/favicon.ico");
    println!("{ruta} sigue siendo de main");
}
