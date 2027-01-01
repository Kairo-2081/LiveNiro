// LiveNiro fixture: Rust + macroquad. Comets orbit; arrow keys move the ship.
use macroquad::prelude::*;

fn conf() -> Conf {
    Conf { window_title: "LiveNiro Rust Comets".to_owned(), window_width: 720, window_height: 420, ..Default::default() }
}

#[macroquad::main(conf)]
async fn main() {
    let mut ship = vec2(360.0, 340.0);
    loop {
        let t = get_time() as f32;
        if is_key_down(KeyCode::Left) { ship.x -= 5.0; }
        if is_key_down(KeyCode::Right) { ship.x += 5.0; }
        clear_background(Color::from_rgba(7, 9, 14, 255));
        for i in 0..7 {
            let a = t * (0.8 + i as f32 * 0.15) + i as f32;
            let r = 50.0 + i as f32 * 22.0;
            let c = Color::from_hex([0x3d7bff, 0xe8ecf4, 0x6aa8ff, 0x9fd0ff, 0x2f6bff, 0xc6dbff, 0xffffff][i]);
            draw_circle(360.0 + a.cos() * r * 1.6, 180.0 + a.sin() * r * 0.7, 6.0 + i as f32, c);
        }
        draw_triangle(ship + vec2(0.0, -16.0), ship + vec2(-12.0, 12.0), ship + vec2(12.0, 12.0), WHITE);
        draw_text("Rust + macroquad", 20.0, 34.0, 32.0, Color::from_rgba(240, 243, 250, 255));
        next_frame().await
    }
}
