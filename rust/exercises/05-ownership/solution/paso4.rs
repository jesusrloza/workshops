fn registra(ruta: String) {
    println!("petición a {ruta}");
}

fn main() {
    let ruta = String::from("/index.html");
    registra(ruta);
    registra(ruta);
}
