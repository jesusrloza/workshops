fn main() {
    let ruta = String::from("/index.html");
    let copia = ruta.clone();
    println!("{ruta} {copia}");

    let estado: u16 = 200;
    let otro = estado;
    println!("{estado} {otro}");
}
