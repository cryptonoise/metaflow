fn main() {
    // Архив ExifTool (exiftool.exe + exiftool_files) кладёт GitHub Action перед сборкой и вшивает его в exe.
    // Без него (локальная сборка) создаётся пустой архив: программа тогда ищет ExifTool рядом с собой.
    let zip = std::path::Path::new("exiftool.zip");
    if !zip.exists() {
        let empty_zip: [u8; 22] = [0x50, 0x4B, 0x05, 0x06, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0];
        let _ = std::fs::write(zip, empty_zip);
    }
    println!("cargo:rerun-if-changed=exiftool.zip");
    tauri_build::build()
}
