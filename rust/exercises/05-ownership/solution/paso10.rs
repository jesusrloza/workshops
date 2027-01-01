fn metodo(peticion: &str) -> &str {
    let fin = peticion.find(' ').unwrap_or(peticion.len());
    &peticion[..fin]
}

fn main() {
    let peticion = String::from("GET /index.html HTTP/1.1");
    let m = metodo(&peticion);
    drop(peticion);
    println!("método: {m}");
}
