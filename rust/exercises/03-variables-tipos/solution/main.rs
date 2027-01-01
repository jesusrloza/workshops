fn main() {
    let peticion: (&str, &str, u16, u64) = ("GET", "/index.html", 200, 5120);
    let (metodo, ruta, estado, bytes) = peticion;
    println!("{metodo} {ruta} → {estado} ({bytes} bytes)");
    println!("el estado también es peticion.2 = {}", peticion.2);

    let estados: [u16; 4] = [200, 404, 200, 500];
    println!("primero: {}, hay {}", estados[0], estados.len());

    let i: usize = "4".parse().unwrap();
    println!("estados.get({i}) = {:?}", estados.get(i));
    println!("estados.get(1) = {:?}", estados.get(1));
}
