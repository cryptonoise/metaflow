//! ExifTool вшит в exe (внутри лежит zip), при первом запуске он распаковывается в
//! %LOCALAPPDATA%\MetaFlow\exiftool-<отпечаток>. Рядом с программой никаких папок не нужно.
use std::fs;
use std::io::Cursor;
use std::path::{Path, PathBuf};
use std::sync::OnceLock;

/// Архив собирает GitHub Action (exiftool.exe + exiftool_files); при локальной сборке без него лежит пустышка
static ZIP: &[u8] = include_bytes!("../exiftool.zip");

/// Быстрый отпечаток содержимого (FNV-1a): при обновлении ExifTool папка получает новое имя
fn fingerprint(data: &[u8]) -> String {
    let mut h: u64 = 0xcbf29ce484222325;
    for b in data {
        h ^= *b as u64;
        h = h.wrapping_mul(0x100000001b3);
    }
    format!("{:016x}", h)
}

fn base_dir() -> PathBuf {
    let root = std::env::var_os("LOCALAPPDATA")
        .map(PathBuf::from)
        .unwrap_or_else(std::env::temp_dir);
    root.join("MetaFlow")
}

/// Путь к распакованному exiftool.exe (распаковка выполняется один раз за запуск)
pub fn embedded_exiftool() -> Option<PathBuf> {
    static CELL: OnceLock<Option<PathBuf>> = OnceLock::new();
    CELL.get_or_init(|| extract(ZIP, &base_dir()).ok()).clone()
}

fn extract(zip_bytes: &[u8], base: &Path) -> Result<PathBuf, String> {
    if zip_bytes.len() < 1024 {
        return Err("ExifTool не вшит в эту сборку".into());
    }
    let name = format!("exiftool-{}", fingerprint(zip_bytes));
    let dir = base.join(&name);
    let exe = dir.join("exiftool.exe");
    if dir.join(".ok").exists() && exe.exists() {
        return Ok(exe);
    }
    fs::create_dir_all(base).map_err(|e| e.to_string())?;
    let tmp = base.join(format!("{}-tmp-{}", name, std::process::id()));
    let _ = fs::remove_dir_all(&tmp);
    fs::create_dir_all(&tmp).map_err(|e| e.to_string())?;
    let result = (|| -> Result<(), String> {
        let mut archive = zip::ZipArchive::new(Cursor::new(zip_bytes)).map_err(|e| e.to_string())?;
        archive.extract(&tmp).map_err(|e| e.to_string())?;
        if !tmp.join("exiftool.exe").exists() {
            return Err("в архиве нет exiftool.exe".into());
        }
        fs::write(tmp.join(".ok"), b"1").map_err(|e| e.to_string())
    })();
    if let Err(e) = result {
        let _ = fs::remove_dir_all(&tmp);
        return Err(e);
    }
    let _ = fs::remove_dir_all(&dir);
    if fs::rename(&tmp, &dir).is_err() {
        // параллельный запуск успел раньше — используем его результат
        let _ = fs::remove_dir_all(&tmp);
        if !(dir.join(".ok").exists() && exe.exists()) {
            return Err("не удалось распаковать ExifTool".into());
        }
    }
    // старые версии ExifTool убираем
    if let Ok(rd) = fs::read_dir(base) {
        for e in rd.flatten() {
            let n = e.file_name().to_string_lossy().to_string();
            if n.starts_with("exiftool-") && n != name {
                let _ = fs::remove_dir_all(e.path());
            }
        }
    }
    Ok(exe)
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::io::Write;

    fn sample_zip(with_exe: bool) -> Vec<u8> {
        let mut buf = Cursor::new(Vec::new());
        {
            let mut z = zip::ZipWriter::new(&mut buf);
            let opt = zip::write::SimpleFileOptions::default().compression_method(zip::CompressionMethod::Deflated);
            if with_exe {
                z.start_file("exiftool.exe", opt).unwrap();
                z.write_all(&vec![7u8; 5000]).unwrap();
            }
            z.start_file("exiftool_files/lib/a.txt", opt).unwrap();
            z.write_all(&vec![1u8; 3000]).unwrap();
            z.finish().unwrap();
        }
        buf.into_inner()
    }

    #[test]
    fn extracts_once_and_reuses() {
        let base = std::env::temp_dir().join(format!("mf-test-{}", std::process::id()));
        let _ = fs::remove_dir_all(&base);
        let z = sample_zip(true);
        let exe = extract(&z, &base).unwrap();
        assert!(exe.exists());
        assert!(exe.parent().unwrap().join("exiftool_files/lib/a.txt").exists());
        let again = extract(&z, &base).unwrap();
        assert_eq!(exe, again);
        // новая версия архива заменяет старую папку
        let mut z2 = sample_zip(true);
        z2.extend_from_slice(&[0u8; 0]);
        let mut z3 = Cursor::new(Vec::new());
        {
            let mut w = zip::ZipWriter::new(&mut z3);
            let opt = zip::write::SimpleFileOptions::default();
            w.start_file("exiftool.exe", opt).unwrap();
            w.write_all(&vec![9u8; 4000]).unwrap();
            w.finish().unwrap();
        }
        let exe3 = extract(&z3.into_inner(), &base).unwrap();
        assert_ne!(exe, exe3);
        assert!(!exe.exists(), "старая версия должна удалиться");
        let _ = fs::remove_dir_all(&base);
    }

    #[test]
    fn rejects_empty_and_broken() {
        let base = std::env::temp_dir().join(format!("mf-test2-{}", std::process::id()));
        assert!(extract(&[0u8; 22], &base).is_err());
        assert!(extract(&sample_zip(false), &base).is_err());
        let _ = fs::remove_dir_all(&base);
    }
}
