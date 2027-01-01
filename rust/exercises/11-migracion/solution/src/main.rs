use clap::Parser;
use std::error::Error;
use std::fs::File;
use std::io::BufReader;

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
    let archivo = File::open(&args.archivo).map_err(|e| format!("{}: {e}", args.archivo))?;
    let resumen = logstats::resumir(BufReader::new(archivo), args.top)?;
    print!("{resumen}");
    Ok(())
}
