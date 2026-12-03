// LiveNiro fixture: C++ with raylib fetched by CMake (FetchContent).
#include "raylib.h"
#include <vector>

struct Star { float x, y, speed; };

int main() {
    InitWindow(720, 420, "LiveNiro raylib CMake Starfield");
    SetTargetFPS(60);
    std::vector<Star> stars;
    for (int i = 0; i < 160; i++) stars.push_back({(float)GetRandomValue(0, 720), (float)GetRandomValue(60, 420), (float)GetRandomValue(1, 6)});
    float ship = 360, warp = 1;
    while (!WindowShouldClose()) {
        if (IsKeyDown(KEY_LEFT)) ship -= 6;
        if (IsKeyDown(KEY_RIGHT)) ship += 6;
        warp = IsKeyDown(KEY_SPACE) ? 4 : 1;
        for (auto &s : stars) { s.y += s.speed * warp; if (s.y > 420) s.y = 60; }
        BeginDrawing();
        ClearBackground({6, 8, 20, 255});
        for (auto &s : stars) DrawRectangle((int)s.x, (int)s.y, 2, (int)(2 * s.speed * warp / 3) + 1, {200, 220, 255, 255});
        DrawText("C++ + CMake + raylib", 20, 16, 28, {240, 244, 255, 255});
        DrawText(TextFormat("warp %.0fx", warp), 610, 22, 20, {148, 163, 184, 255});
        DrawTriangle({ship, 330}, {ship - 22, 380}, {ship + 22, 380}, {52, 211, 153, 255});
        EndDrawing();
    }
    CloseWindow();
}
