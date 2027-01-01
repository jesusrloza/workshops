fn main() {
    let mut rutas = vec![String::from("/index.html")];
    let primera = &rutas[0];
    println!("primera: {primera}");
    rutas.push(String::from("/about"));
    println!("ahora hay {}", rutas.len());
}
