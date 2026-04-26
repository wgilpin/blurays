"""HTML routes (HTMX-aware). One module for all server-rendered pages."""

from __future__ import annotations

from fastapi import APIRouter, Depends, Request
from fastapi.responses import HTMLResponse
from sqlalchemy.orm import Session

from src.catalogue import read_catalogue, read_wanted
from src.db import get_session
from src.main import templates

router = APIRouter()


@router.get("/", response_class=HTMLResponse)
def home(request: Request) -> HTMLResponse:
    return templates.TemplateResponse(request, "home.html", {})


@router.get("/shop-check", response_class=HTMLResponse)
def shop_check(request: Request) -> HTMLResponse:
    return templates.TemplateResponse(request, "shop_check.html", {})


@router.get("/catalogue", response_class=HTMLResponse)
def catalogue_page(
    request: Request,
    session: Session = Depends(get_session),
) -> HTMLResponse:
    entries = sorted(
        read_catalogue(session),
        key=lambda e: (e.canonical_title.casefold(), e.release_year),
    )
    return templates.TemplateResponse(
        request, "catalogue.html", {"entries": entries}
    )


@router.get("/catalogue/seed", response_class=HTMLResponse)
def catalogue_seed_page(request: Request) -> HTMLResponse:
    return templates.TemplateResponse(request, "catalogue_seed.html", {})


@router.get("/wanted", response_class=HTMLResponse)
def wanted_page(
    request: Request,
    session: Session = Depends(get_session),
) -> HTMLResponse:
    wanted = sorted(
        read_wanted(session),
        key=lambda w: (w.canonical_title.casefold(), w.release_year),
    )
    return templates.TemplateResponse(request, "wanted.html", {"wanted": wanted})
