fn main() {
    let total_bytes: u64 = 15_361;
    let peticiones: u32 = 4;
    let entero = total_bytes / u64::from(peticiones);
    let promedio = total_bytes as f64 / peticiones as f64;
    println!("Promedio: {entero} bytes (entero), {promedio:.2} (f64)");
    println!("7 / 2 = {}, 7.0 / 2.0 = {}", 7 / 2, 7.0 / 2.0);
}
