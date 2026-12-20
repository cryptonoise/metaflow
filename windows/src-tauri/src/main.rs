// MetaFlow для Windows: бэкенд. Файлы, запуск ExifTool, чтение CSV.
#![cfg_attr(not(debug_assertions), windows_subsystem = "windows")]

mod embed;

use serde::Serialize;
use std::fs;
use std::path::{Path, PathBuf};
use std::process::{Command, Stdio};
use std::time::{SystemTime, UNIX_EPOCH};

const EXTENSIONS: [&str; 4] = ["jpg", "jpeg", "mov", "mp4"];

#[derive(Serialize)]
struct MediaFile {
    path: String,
    name: String,
    mtime: u64,
}

#[derive(Serialize)]
struct Listing {
    files: Vec<MediaFile>,
    dirs: Vec<String>,
}

#[derive(Serialize)]
struct PathInfo {
    path: String,
    is_dir: bool,
}

#[derive(Serialize)]
struct RunResult {
    stdout: String,
    stderr: String,
}

fn is_media(p: &Path) -> bool {
    p.extension()
        .and_then(|e| e.to_str())
        .map(|e| EXTENSIONS.contains(&e.to_lowercase().as_str()))
        .unwrap_or(false)
}

fn mtime_ms(p: &Path) -> u64 {
    fs::metadata(p)
        .and_then(|m| m.modified())
        .ok()
        .and_then(|t| t.duration_since(UNIX_EPOCH).ok())
        .map(|d| d.as_millis() as u64)
        .unwrap_or(0)
}

/// Файлы и подпапки одной папки (без рекурсии).
#[tauri::command]
async fn list_dir(path: String) -> Listing {
    tauri::async_runtime::spawn_blocking(move || {
        let mut files = Vec::new();
        let mut dirs = Vec::new();
        if let Ok(rd) = fs::read_dir(&path) {
            for entry in rd.flatten() {
                let p = entry.path();
                let name = entry.file_name().to_string_lossy().to_string();
                if name.starts_with('.') {
                    continue;
                }
                if p.is_dir() {
                    dirs.push(p.to_string_lossy().to_string());
                } else if is_media(&p) {
                    files.push(MediaFile {
                        path: p.to_string_lossy().to_string(),
                        name,
                        mtime: mtime_ms(&p),
                    });
                }
            }
        }
        Listing { files, dirs }
    })
    .await
    .unwrap_or(Listing { files: vec![], dirs: vec![] })
}

/// Папка это или файл (для перетащенных в окно путей).
#[tauri::command]
fn path_info(paths: Vec<String>) -> Vec<PathInfo> {
    paths
        .into_iter()
        .map(|p| {
            let is_dir = Path::new(&p).is_dir();
            PathInfo { path: p, is_dir }
        })
        .collect()
}

fn exiftool_path() -> Option<PathBuf> {
    if let Ok(v) = std::env::var("METAFLOW_EXIFTOOL") {
        let p = PathBuf::from(v);
        if p.exists() {
            return Some(p);
        }
    }
    // основной путь: ExifTool вшит в exe и распаковывается в %LOCALAPPDATA%\\MetaFlow
    if let Some(p) = embed::embedded_exiftool() {
        return Some(p);
    }
    // запасные пути: рядом с программой и из папки проекта (tauri dev)
    let mut candidates: Vec<PathBuf> = Vec::new();
    if let Ok(exe) = std::env::current_exe() {
        if let Some(dir) = exe.parent() {
            candidates.push(dir.join("exiftool").join("exiftool.exe"));
            candidates.push(dir.join("exiftool.exe"));
        }
    }
    // запуск из папки проекта (tauri dev)
    candidates.push(PathBuf::from("exiftool/exiftool.exe"));
    candidates.push(PathBuf::from("../exiftool/exiftool.exe"));
    candidates.into_iter().find(|p| p.exists())
}

/// Запускает ExifTool с файлом аргументов (по строке на аргумент), как и в версии для macOS.
#[tauri::command]
async fn run_exiftool(lines: Vec<String>) -> Result<RunResult, String> {
    tauri::async_runtime::spawn_blocking(move || {
        let exe = exiftool_path().ok_or_else(|| "missing".to_string())?;
        let stamp = SystemTime::now()
            .duration_since(UNIX_EPOCH)
            .map(|d| d.as_nanos())
            .unwrap_or(0);
        let mut argfile = std::env::temp_dir();
        argfile.push(format!("metaflow-{}-{}.args", std::process::id(), stamp));
        fs::write(&argfile, lines.join("\n") + "\n").map_err(|e| e.to_string())?;

        let mut cmd = Command::new(&exe);
        cmd.arg("-charset")
            .arg("exiftool=utf8")
            .arg("-@")
            .arg(&argfile)
            .stdin(Stdio::null())
            .stdout(Stdio::piped())
            .stderr(Stdio::piped());
        if let Some(dir) = exe.parent() {
            cmd.current_dir(dir);
        }
        #[cfg(windows)]
        {
            use std::os::windows::process::CommandExt;
            cmd.creation_flags(0x0800_0000); // CREATE_NO_WINDOW
        }
        let out = cmd.output();
        let _ = fs::remove_file(&argfile);
        let out = out.map_err(|e| e.to_string())?;
        Ok(RunResult {
            stdout: String::from_utf8_lossy(&out.stdout).to_string(),
            stderr: String::from_utf8_lossy(&out.stderr).to_string(),
        })
    })
    .await
    .map_err(|e| e.to_string())?
}

/// Читает текстовый файл: UTF-8 (с BOM или без), иначе Windows-1251.
#[tauri::command]
fn read_text_auto(path: String) -> Result<String, String> {
    let bytes = fs::read(&path).map_err(|e| e.to_string())?;
    let text = match String::from_utf8(bytes.clone()) {
        Ok(s) => s,
        Err(_) => encoding_rs::WINDOWS_1251.decode(&bytes).0.to_string(),
    };
    Ok(text.trim_start_matches('\u{feff}').to_string())
}

/// Пишет текст в UTF-8 без BOM.
#[tauri::command]
fn write_text(path: String, content: String) -> Result<(), String> {
    fs::write(&path, content).map_err(|e| e.to_string())
}

/// Показывает файл или папку в Проводнике.
#[tauri::command]
fn reveal(path: String) {
    let p = Path::new(&path);
    let mut cmd = Command::new("explorer");
    if p.is_dir() {
        cmd.arg(&path);
    } else {
        cmd.arg(format!("/select,{}", path));
    }
    let _ = cmd.spawn();
}

fn main() {
    tauri::Builder::default()
        .plugin(tauri_plugin_dialog::init())
        .invoke_handler(tauri::generate_handler![
            list_dir,
            path_info,
            run_exiftool,
            read_text_auto,
            write_text,
            reveal
        ])
        .run(tauri::generate_context!())
        .expect("не удалось запустить MetaFlow");
}
