# LiveNiro fixture: raylib from Python (the `raylib` package, imported as pyray).
import math
from pyray import *

init_window(720, 420, "LiveNiro raylib Python Orbit")
set_target_fps(60)
angle, speed, x = 0.0, 2.0, 360.0
while not window_should_close():
    if is_key_down(KeyboardKey.KEY_LEFT):
        x -= 5
    if is_key_down(KeyboardKey.KEY_RIGHT):
        x += 5
    if is_key_down(KeyboardKey.KEY_SPACE):
        speed = min(speed + 0.1, 8)
    angle += speed
    x = max(80, min(640, x))
    begin_drawing()
    clear_background(Color(12, 18, 34, 255))
    draw_text("pyray + LiveNiro", 20, 16, 28, Color(240, 246, 255, 255))
    draw_text(f"speed {speed:.1f}", 590, 22, 20, Color(150, 170, 210, 255))
    draw_circle(int(x), 240, 26, Color(56, 189, 248, 255))
    for i in range(6):
        a = math.radians(angle + i * 60)
        draw_circle(int(x + math.cos(a) * 90), int(240 + math.sin(a) * 90), 10, Color(250, 204, 21, 255))
    draw_rectangle(0, 396, 720, 24, Color(30, 41, 59, 255))
    end_drawing()
close_window()
