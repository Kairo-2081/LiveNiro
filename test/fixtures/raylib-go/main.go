// LiveNiro fixture: raylib from Go (raylib-go).
package main

import (
	"fmt"

	rl "github.com/gen2brain/raylib-go/raylib"
)

type spark struct{ x, y, vx, vy float32 }

func main() {
	rl.InitWindow(720, 420, "LiveNiro raylib Go Sparks")
	defer rl.CloseWindow()
	rl.SetTargetFPS(60)
	x := float32(360)
	var sparks []spark
	for !rl.WindowShouldClose() {
		if rl.IsKeyDown(rl.KeyLeft) {
			x -= 6
		}
		if rl.IsKeyDown(rl.KeyRight) {
			x += 6
		}
		for i := 0; i < 4; i++ {
			sparks = append(sparks, spark{x, 300, float32(rl.GetRandomValue(-30, 30)) / 10, float32(rl.GetRandomValue(-60, -20)) / 10})
		}
		alive := sparks[:0]
		for _, s := range sparks {
			s.x, s.y, s.vy = s.x+s.vx, s.y+s.vy, s.vy+0.15
			if s.y < 420 {
				alive = append(alive, s)
			}
		}
		sparks = alive
		rl.BeginDrawing()
		rl.ClearBackground(rl.NewColor(18, 12, 10, 255))
		rl.DrawText("raylib-go + LiveNiro", 20, 16, 28, rl.NewColor(255, 247, 237, 255))
		rl.DrawText(fmt.Sprintf("sparks: %d", len(sparks)), 590, 22, 20, rl.NewColor(214, 189, 160, 255))
		for _, s := range sparks {
			rl.DrawCircleV(rl.NewVector2(s.x, s.y), 3, rl.NewColor(251, 146, 60, 255))
		}
		rl.DrawRectangle(int32(x)-30, 300, 60, 18, rl.NewColor(234, 88, 12, 255))
		rl.EndDrawing()
	}
}
