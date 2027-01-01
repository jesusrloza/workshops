fn metodo(peticion: &str) -> &str {
    let fin = peticion.find(' ').unwrap_or(peticion.len());
    &peticion[..fin]
}

fn main() {
    let peticion = String::from("GET /index.html HTTP/1.1");
    let m: String = metodo(&peticion).to_string();
    drop(peticion);
    println!("método: {m}");
}
