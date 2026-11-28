"""LiveNiro fixture: a small Flask app with three pages and a form."""
from flask import Flask, render_template, request

app = Flask(__name__)
TASKS = ["Design the login screen", "Write the README", "Record the demo"]


@app.route("/")
def home():
    return render_template("page.html", title="Dashboard", tasks=TASKS)


@app.route("/tasks", methods=["GET", "POST"])
def tasks():
    if request.method == "POST" and request.form.get("task"):
        TASKS.append(request.form["task"])
    return render_template("page.html", title="Tasks", tasks=TASKS, form=True)


@app.route("/about")
def about():
    return render_template("page.html", title="About", about=True)
