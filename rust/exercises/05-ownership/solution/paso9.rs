fn metodo(peticion: &str) -> &str {
    let fin = peticion.find(' ').unwrap_or(peticion.len());
    &peticion[..fin]
}

fn main() {
    let peticion = String::from("GET /index.html HTTP/1.1");
    let m = metodo(&peticion);
    let mismo = m.as_ptr() == peticion.as_ptr();
    println!("método: {m} ({} de {} bytes)", m.len(), peticion.len());
    println!("¿apuntan al mismo sitio? {mismo}");
    println!("ruta: {}", &peticion[4..15]);
}
