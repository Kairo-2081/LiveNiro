// LiveNiro test fixture: the smallest Tauri 2 app, a window showing ../src/index.html.
#![cfg_attr(not(debug_assertions), windows_subsystem = "windows")]

fn main() {
    tauri::Builder::default()
        .run(tauri::generate_context!())
        .expect("error while running the Tauri app");
}
