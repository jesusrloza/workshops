fn legible(bytes: u64) -> String {
    let unidades = ["B", "KiB", "MiB", "GiB"];
    let mut valor = bytes as f64;
    let mut i = 0;
    while valor >= 1024.0 && i < unidades.len() - 1 {
        valor /= 1024.0;
        i += 1;
    }
    format!("{valor:.1} {}", unidades[i])
}

fn main() {
    for bytes in [512, 5120, 3_500_000, 95_000_000_000] {
        println!("{bytes:>12} → {}", legible(bytes));
    }
}
