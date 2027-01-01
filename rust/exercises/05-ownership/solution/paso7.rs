fn main() {
    let mut rutas = vec![String::from("/index.html")];
    let primera = &rutas[0];
    rutas.push(String::from("/about"));
    println!("primera: {primera}");
}
