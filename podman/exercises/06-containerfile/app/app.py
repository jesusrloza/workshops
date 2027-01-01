"""App de ejemplo del lab: muestra el hostname del contenedor y cuenta visitas en Redis (si hay)."""
import os
import socket

from flask import Flask, jsonify

app = Flask(__name__)
REDIS_HOST = os.environ.get("REDIS_HOST")
COLOR = os.environ.get("APP_COLOR", "#4f46e5")
_redis = None


def redis_client():
    global _redis
    if REDIS_HOST and _redis is None:
        import redis
        _redis = redis.Redis(
            host=REDIS_HOST,
            port=int(os.environ.get("REDIS_PORT", 6379)),
            password=os.environ.get("REDIS_PASSWORD"),  # opcional (reto 09.2)
            socket_timeout=2,
        )
    return _redis


@app.get("/")
def index():
    visitas = "sin Redis (define REDIS_HOST)"
    r = redis_client()
    if r is not None:
        try:
            visitas = r.incr("visitas")
        except Exception as e:  # noqa: BLE001 - queremos mostrar el error en la página
            visitas = f"error hablando con Redis en '{REDIS_HOST}': {e.__class__.__name__}"
    return f"""<!doctype html><meta charset="utf-8"><title>lab-app</title>
<body style="font-family:system-ui;background:{COLOR};color:white;display:grid;place-items:center;min-height:100vh;margin:0">
<main style="text-align:center"><h1>🦭 lab-app</h1>
<p>Contenedor: <b>{socket.gethostname()}</b></p>
<p>Visitas: <b>{visitas}</b></p></main></body>"""


@app.get("/health")
def health():
    return jsonify(status="ok", host=socket.gethostname(), redis=REDIS_HOST)
