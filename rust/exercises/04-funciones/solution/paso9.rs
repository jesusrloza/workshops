fn es_error(estado: u16) -> bool {
    estado >= 400
}

fn main() {
    let estados: [u16; 5] = [200, 301, 200, 404, 500];
    let mut i = 0;
    let primero = loop {
        if i == estados.len() {
            break None;
        }
        if es_error(estados[i]) {
            break Some(i);
        }
        i += 1;
    };
    println!("primer error: {primero:?}");
}
