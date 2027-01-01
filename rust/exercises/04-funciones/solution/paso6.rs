fn clase(estado: u16) -> &'static str {
    match estado {
        100..=199 => "informativa",
        200..=299 => "éxito",
        300..=399 => "redirección",
        400..=499 => "error del cliente",
        500..=599 => "error del servidor",
        _ => "desconocida",
    }
}

fn main() {
    println!("200 → {}", clase(200));
    println!("404 → {}", clase(404));
    println!("999 → {}", clase(999));
}
