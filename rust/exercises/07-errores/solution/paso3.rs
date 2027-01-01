fn main() {
    let estado: u16 = "404".parse().unwrap();
    println!("estado {estado}");
    let estado: u16 = "2OO".parse().expect("el estado debe ser un número");
    println!("estado {estado}");
}
