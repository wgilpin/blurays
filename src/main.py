"""FastAPI application factory."""

from pathlib import Path

from fastapi import FastAPI
from fastapi.staticfiles import StaticFiles
from fastapi.templating import Jinja2Templates

from src.logging_config import configure_logging

_BASE_DIR = Path(__file__).resolve().parent
_STATIC_DIR = _BASE_DIR / "static"
_TEMPLATES_DIR = _BASE_DIR / "templates"

templates = Jinja2Templates(directory=str(_TEMPLATES_DIR))


def create_app() -> FastAPI:
    configure_logging()
    app = FastAPI(title="Blurays Dedup", version="0.1.0")
    app.mount("/static", StaticFiles(directory=str(_STATIC_DIR)), name="static")

    from src.api import catalogue, pages, recognise, wanted

    app.include_router(pages.router)
    app.include_router(recognise.router)
    app.include_router(catalogue.router)
    app.include_router(wanted.router)

    return app


app = create_app()
