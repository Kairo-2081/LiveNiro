// LiveNiro fixture: raylib from Rust (raylib-rs).
use raylib::prelude::*;

fn main() {
    let (mut rl, thread) = raylib::init().size(720, 420).title("LiveNiro raylib Rust Paddle").build();
    rl.set_target_fps(60);
    let (mut paddle, mut ball, mut vel, mut hits) = (310.0f32, Vector2::new(360.0, 120.0), Vector2::new(4.0, 4.5), 0);
    while !rl.window_should_close() {
        if rl.is_key_down(KeyboardKey::KEY_LEFT) { paddle -= 7.0; }
        if rl.is_key_down(KeyboardKey::KEY_RIGHT) { paddle += 7.0; }
        paddle = paddle.clamp(0.0, 620.0);
        ball += vel;
        if ball.x < 12.0 || ball.x > 708.0 { vel.x = -vel.x; }
        if ball.y < 70.0 { vel.y = -vel.y; }
        if ball.y > 368.0 && ball.x > paddle && ball.x < paddle + 100.0 { vel.y = -vel.y.abs(); hits += 1; }
        if ball.y > 430.0 { ball = Vector2::new(360.0, 120.0); }
        let mut d = rl.begin_drawing(&thread);
        d.clear_background(Color::new(20, 14, 30, 255));
        d.draw_text("raylib-rs + LiveNiro", 20, 16, 28, Color::new(250, 245, 255, 255));
        d.draw_text(&format!("hits: {hits}"), 610, 22, 20, Color::new(200, 180, 230, 255));
        d.draw_circle_v(ball, 12.0, Color::new(244, 114, 182, 255));
        d.draw_rectangle(paddle as i32, 380, 100, 14, Color::new(129, 140, 248, 255));
    }
}
