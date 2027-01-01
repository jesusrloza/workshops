use std::env;
use std::error::Error;
use std::fs;

fn main() -> Result<(), Box<dyn Error>> {
    let ruta = env::args().nth(1).ok_or("falta el archivo del log")?;
    let texto = fs::read_to_string(&ruta)?;
    let lineas = texto.lines().count();
    println!("{ruta}: {lineas} líneas");
    Ok(())
}
