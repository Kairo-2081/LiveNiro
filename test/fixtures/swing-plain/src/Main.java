// LiveNiro fixture: plain Java Swing, no build tool. An equalizer; "Add bar" adds a bar.
import javax.swing.*;
import java.awt.*;

public class Main {
    public static void main(String[] args) {
        SwingUtilities.invokeLater(() -> {
            JFrame frame = new JFrame("LiveNiro Swing Equalizer");
            frame.setDefaultCloseOperation(JFrame.EXIT_ON_CLOSE);
            int[] bars = {8};
            JPanel canvas = new JPanel() {
                @Override
                protected void paintComponent(Graphics g) {
                    super.paintComponent(g);
                    Graphics2D g2 = (Graphics2D) g;
                    g2.setRenderingHint(RenderingHints.KEY_ANTIALIASING, RenderingHints.VALUE_ANTIALIAS_ON);
                    g2.setColor(new Color(7, 9, 14));
                    g2.fillRect(0, 0, getWidth(), getHeight());
                    double t = System.currentTimeMillis() / 300.0;
                    int w = (getWidth() - 40) / bars[0];
                    for (int i = 0; i < bars[0]; i++) {
                        int h = (int) (40 + 110 * (1 + Math.sin(t + i * 0.7)) );
                        // blue to pale blue across the bars
                        float k = bars[0] > 1 ? i / (float) (bars[0] - 1) : 0f;
                        g2.setColor(new Color((int) (61 + k * 130), (int) (123 + k * 95), 255));
                        g2.fillRoundRect(20 + i * w + 4, getHeight() - h - 20, w - 8, h, 12, 12);
                    }
                }
            };
            canvas.setPreferredSize(new Dimension(680, 340));
            new Timer(30, e -> canvas.repaint()).start();

            JButton add = new JButton("Add bar");
            JLabel count = new JLabel("8 bars");
            add.addActionListener(e -> {
                bars[0] = Math.min(bars[0] + 1, 24);
                count.setText(bars[0] + " bars");
            });
            add.setBackground(new Color(61, 123, 255));
            add.setForeground(Color.WHITE);
            add.setFocusPainted(false);
            add.setBorder(BorderFactory.createEmptyBorder(8, 18, 8, 18));
            count.setForeground(new Color(200, 208, 222));
            JPanel controls = new JPanel(new FlowLayout(FlowLayout.LEFT, 16, 10));
            controls.setBackground(new Color(14, 17, 24));
            controls.add(add);
            controls.add(count);

            frame.add(canvas, BorderLayout.CENTER);
            frame.add(controls, BorderLayout.SOUTH);
            frame.pack();
            frame.setLocationRelativeTo(null);
            frame.setVisible(true);
        });
    }
}
