fn normaliza(ruta: &mut String) {
    if !ruta.starts_with('/') {
        ruta.insert(0, '/');
    }
}

fn main() {
    let mut ruta = String::from("index.html");
    normaliza(&mut ruta);
    println!("{ruta}");
}
