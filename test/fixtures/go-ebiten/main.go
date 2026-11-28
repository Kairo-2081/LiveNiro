// LiveNiro fixture: Go + Ebitengine. Bars dance; arrow keys move the cursor block.
package main

import (
	"image/color"
	"math"

	"github.com/hajimehoshi/ebiten/v2"
	"github.com/hajimehoshi/ebiten/v2/ebitenutil"
	"github.com/hajimehoshi/ebiten/v2/vector"
)

type game struct {
	t float64
	x float32
}

func (g *game) Update() error {
	g.t += 1.0 / 60
	if ebiten.IsKeyPressed(ebiten.KeyArrowLeft) {
		g.x -= 5
	}
	if ebiten.IsKeyPressed(ebiten.KeyArrowRight) {
		g.x += 5
	}
	return nil
}

func (g *game) Draw(screen *ebiten.Image) {
	screen.Fill(color.RGBA{20, 14, 40, 255})
	for i := 0; i < 12; i++ {
		h := float32(60 + 120*(1+math.Sin(g.t*2+float64(i)*0.6)))
		c := color.RGBA{uint8(139 + i*8), uint8(92 - i*4), uint8(246 - i*6), 255}
		vector.DrawFilledRect(screen, float32(40+i*55), 380-h, 44, h, c, true)
	}
	vector.DrawFilledRect(screen, 330+g.x, 392, 60, 14, color.White, true)
	ebitenutil.DebugPrint(screen, "Go + Ebitengine")
}

func (g *game) Layout(int, int) (int, int) { return 720, 420 }

func main() {
	ebiten.SetWindowSize(720, 420)
	ebiten.SetWindowTitle("LiveNiro Go Ebiten")
	if err := ebiten.RunGame(&game{}); err != nil {
		panic(err)
	}
}
