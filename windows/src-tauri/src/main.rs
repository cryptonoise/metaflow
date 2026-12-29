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
/// ffmpeg нужен только для просмотра видео, которое встроенный плеер не воспроизводит (HEVC, ProRes и т. п.):
/// ищем рядом с программой, в %LOCALAPPDATA%\MetaFlow\ffmpeg и в PATH. Если его нет, программа работает как обычно.
fn ffmpeg_path() -> Option<PathBuf> {
    if let Ok(v) = std::env::var("METAFLOW_FFMPEG") {
        let p = PathBuf::from(v);
        if p.exists() {
            return Some(p);
        }
    }
    let mut candidates: Vec<PathBuf> = Vec::new();
    if let Ok(exe) = std::env::current_exe() {
        if let Some(dir) = exe.parent() {
            candidates.push(dir.join("ffmpeg.exe"));
            candidates.push(dir.join("ffmpeg").join("ffmpeg.exe"));
            candidates.push(dir.join("ffmpeg").join("bin").join("ffmpeg.exe"));
        }
    }
    if let Some(local) = std::env::var_os("LOCALAPPDATA") {
        candidates.push(PathBuf::from(local).join("MetaFlow").join("ffmpeg").join("ffmpeg.exe"));
    }
    if let Some(found) = candidates.into_iter().find(|p| p.exists()) {
        return Some(found);
    }
    if let Some(paths) = std::env::var_os("PATH") {
        for dir in std::env::split_paths(&paths) {
            let p = dir.join("ffmpeg.exe");
            if p.exists() {
                return Some(p);
            }
        }
    }
    None
}

/// Готовит лёгкую копию видео для просмотра (H.264 + AAC, до 1280 px по ширине) во временной папке; исходный файл не меняется.
/// Возвращает путь к копии. Ошибка «no-ffmpeg» означает, что ffmpeg не найден.
#[tauri::command]
async fn transcode_preview(path: String) -> Result<String, String> {
    tauri::async_runtime::spawn_blocking(move || -> Result<String, String> {
        let ff = ffmpeg_path().ok_or_else(|| "no-ffmpeg".to_string())?;
        let src = PathBuf::from(&path);
        let stamp = mtime_ms(&src).to_le_bytes();
        let mut h: u64 = 0xcbf29ce484222325;
        for b in path.as_bytes().iter().chain(stamp.iter()) {
            h ^= *b as u64;
            h = h.wrapping_mul(0x100000001b3);
        }
        let dir = std::env::temp_dir().join("MetaFlow-preview");
        fs::create_dir_all(&dir).map_err(|e| e.to_string())?;
        let out = dir.join(format!("{:016x}.mp4", h));
        if fs::metadata(&out).map(|m| m.len() > 1024).unwrap_or(false) {
            return Ok(out.to_string_lossy().to_string());
        }
        let tmp = dir.join(format!("{:016x}.part.mp4", h));
        let mut cmd = Command::new(&ff);
        cmd.args(["-y", "-v", "error", "-i"])
            .arg(&src)
            .args([
                "-map", "0:v:0", "-map", "0:a:0?", "-vf", "scale='min(1280,iw)':-2", "-c:v", "libx264", "-preset", "veryfast",
                "-crf", "27", "-pix_fmt", "yuv420p", "-c:a", "aac", "-b:a", "128k", "-movflags", "+faststart",
            ])
            .arg(&tmp)
            .stdin(Stdio::null())
            .stdout(Stdio::null())
            .stderr(Stdio::piped());
        #[cfg(windows)]
        {
            use std::os::windows::process::CommandExt;
            cmd.creation_flags(0x0800_0000); // CREATE_NO_WINDOW
        }
        let o = cmd.output().map_err(|e| e.to_string())?;
        if !o.status.success() {
            let _ = fs::remove_file(&tmp);
            return Err(String::from_utf8_lossy(&o.stderr).trim().to_string());
        }
        fs::rename(&tmp, &out).map_err(|e| e.to_string())?;
        Ok(out.to_string_lossy().to_string())
    })
    .await
    .map_err(|e| e.to_string())?
}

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
            transcode_preview,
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
