fn main() {
    let estado: u16 = 404;
    println!("estado = {estado}; un u8 va de {} a {}", u8::MIN, u8::MAX);

    let intentos: u8 = "255".parse().unwrap();
    println!("checked:    {:?}", intentos.checked_add(1));
    println!("saturating: {}", intentos.saturating_add(1));
    println!("wrapping:   {}", intentos.wrapping_add(1));
    println!("con +:      {}", intentos + 1);
}
