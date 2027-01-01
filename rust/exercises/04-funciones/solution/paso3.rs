fn kib(bytes: u64) -> f64 {
    bytes as f64 / 1024.0;
}

fn main() {
    println!("1536 bytes = {} KiB", kib(1536));
    println!("5120 bytes = {} KiB", kib(5120));
}
