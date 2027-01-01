use std::env;
use std::error::Error;
use std::fs;

fn main() -> Result<(), Box<dyn Error>> {
    let archivo = env::args().nth(1).ok_or("falta el archivo del log")?;
    let texto = fs::read_to_string(&archivo).map_err(|e| format!("{archivo}: {e}"))?;
    print!("{}", logstats::resumir(&texto, 3));
    Ok(())
}
