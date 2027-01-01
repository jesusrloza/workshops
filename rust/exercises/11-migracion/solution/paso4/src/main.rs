use clap::Parser;
use std::error::Error;
use std::fs;

/// Resume un log de accesos: peticiones, bytes, errores y las rutas más pedidas
#[derive(Parser)]
#[command(version)]
struct Args {
    /// El archivo del log
    archivo: String,
    /// Cuántas rutas mostrar
    #[arg(long, default_value_t = 5)]
    top: usize,
}

fn main() -> Result<(), Box<dyn Error>> {
    let args = Args::parse();
    let texto = fs::read_to_string(&args.archivo).map_err(|e| format!("{}: {e}", args.archivo))?;
    print!("{}", logstats::resumir(&texto, args.top));
    Ok(())
}
