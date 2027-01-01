fn main() {
    let textos = ["404", "2OO", "70000"];
    for texto in textos {
        let estado: Result<u16, _> = texto.parse();
        println!("{texto:>5} → {estado:?}");
        match estado {
            Ok(n) => println!("      es un estado: {n}"),
            Err(e) => println!("      no es un estado: {e}"),
        }
    }
}
