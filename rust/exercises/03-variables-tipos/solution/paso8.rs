fn main() {
    let ruta: &str = "/año/señal";
    let mut linea = String::from("GET ");
    linea.push_str(ruta);
    println!("{linea}");
    println!("bytes: {}, caracteres: {}", ruta.len(), ruta.chars().count());

    let letra: char = 'ñ';
    println!("'{letra}' ocupa {} bytes en UTF-8", letra.len_utf8());
}
