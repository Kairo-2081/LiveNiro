// LiveNiro fixture: an Electron app with one window.
const { app, BrowserWindow } = require("electron");
app.whenReady().then(() => {
  const win = new BrowserWindow({ width: 720, height: 420, title: "LiveNiro Electron Notes", autoHideMenuBar: true });
  win.loadFile("index.html");
});
app.on("window-all-closed", () => app.quit());
