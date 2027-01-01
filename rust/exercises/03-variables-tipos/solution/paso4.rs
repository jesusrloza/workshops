fn main() {
    let bytes = "5120"; // texto, como llega en una línea del log
    let bytes: u64 = bytes.parse().unwrap(); // mismo nombre, otro tipo
    let kib = bytes / 1024;
    println!("{bytes} bytes = {kib} KiB");
}
