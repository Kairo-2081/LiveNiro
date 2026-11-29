// A guestbook stored in Postgres. LiveNiro starts the database and sets DATABASE_URL.
const express = require("express");
const { Pool } = require("pg");

const pool = new Pool({ connectionString: process.env.DATABASE_URL });
const app = express();
app.use(express.urlencoded({ extended: false }));

const page = (rows) => `<!doctype html><html><head><meta charset="utf-8"><title>Guestbook</title>
<style>body{font-family:system-ui;background:#0f172a;color:#e2e8f0;max-width:640px;margin:40px auto;padding:0 20px}
h1{color:#38bdf8}input,button{font:inherit;padding:10px;border-radius:8px;border:0}
button{background:#38bdf8;color:#0f172a;font-weight:600}li{background:#1e293b;margin:8px 0;padding:12px;border-radius:8px;list-style:none}
.db{color:#94a3b8;font-size:14px}</style></head><body>
<h1>Guestbook</h1><p class="db">Stored in PostgreSQL ${rows.version}</p>
<form method="post" action="/sign"><input id="name" name="name" placeholder="Your name" required> <button>Sign</button></form>
<ul>${rows.entries.map((e) => `<li>${e.name.replace(/</g, "&lt;")}</li>`).join("")}</ul></body></html>`;

app.get("/", async (_req, res) => {
  const v = await pool.query("SHOW server_version");
  const r = await pool.query("SELECT name FROM entries ORDER BY id DESC");
  res.send(page({ version: v.rows[0].server_version.split(" ")[0], entries: r.rows }));
});
app.post("/sign", async (req, res) => {
  await pool.query("INSERT INTO entries(name) VALUES ($1)", [req.body.name]);
  res.redirect("/");
});

pool
  .query("CREATE TABLE IF NOT EXISTS entries (id serial PRIMARY KEY, name text NOT NULL)")
  .then(() => pool.query("INSERT INTO entries(name) SELECT 'First visitor' WHERE NOT EXISTS (SELECT 1 FROM entries)"))
  .then(() => app.listen(process.env.PORT || 3000));
