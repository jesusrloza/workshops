//! Leer los argumentos a mano, como hace el script de Python, para ver qué te ahorra clap

#[derive(Debug, PartialEq)]
pub struct Opciones {
    pub archivo: String,
    pub top: usize,
}

impl Opciones {
    /// ⭐⭐ `ARCHIVO [--top N]`, con 5 si no hay `--top`. Errores (con este texto):
    /// sin archivo, "falta el archivo"; `--top` sin número, "falta el número de --top";
    /// `--top` con algo que no es un número, "--top no es un número: …"
    pub fn desde(args: &[&str]) -> Result<Opciones, String> {
        let archivo = args.first().ok_or("falta el archivo")?;
        let mut top = 5;
        if let Some(i) = args.iter().position(|a| *a == "--top") {
            let texto = args.get(i + 1).ok_or("falta el número de --top")?;
            top = texto
                .parse()
                .map_err(|_| format!("--top no es un número: {texto}"))?;
        }
        Ok(Opciones {
            archivo: archivo.to_string(),
            top,
        })
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn opciones(archivo: &str, top: usize) -> Result<Opciones, String> {
        Ok(Opciones {
            archivo: archivo.to_string(),
            top,
        })
    }

    #[test]
    fn reto4_sin_top() {
        assert_eq!(Opciones::desde(&["a.log"]), opciones("a.log", 5));
    }

    #[test]
    fn reto4_con_top() {
        assert_eq!(
            Opciones::desde(&["a.log", "--top", "3"]),
            opciones("a.log", 3)
        );
    }

    #[test]
    fn reto4_errores() {
        assert_eq!(Opciones::desde(&[]), Err("falta el archivo".to_string()));
        let sin_numero = Opciones::desde(&["a.log", "--top"]);
        assert_eq!(sin_numero, Err("falta el número de --top".to_string()));
        let mal = Opciones::desde(&["a.log", "--top", "tres"]);
        assert_eq!(mal, Err("--top no es un número: tres".to_string()));
    }
}
