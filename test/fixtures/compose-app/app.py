# A hit counter: Flask in one container, Redis in another, wired by docker-compose.yml.
import os

import redis
from flask import Flask, render_template

app = Flask(__name__)
store = redis.Redis(host=os.environ.get("REDIS_HOST", "redis"), port=6379)


@app.route("/")
def home():
    return render_template("index.html", hits=store.incr("hits"))


@app.route("/about")
def about():
    return render_template("about.html")
