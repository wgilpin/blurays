"""Single root-logger configuration (Constitution VI)."""

import logging

from src.settings import get_settings

_LOG_FORMAT = "%(asctime)s %(levelname)s %(name)s %(message)s"

# Third-party libraries whose DEBUG output is noise. Pinned to INFO even when
# our own DEBUG is on. Add to this list rather than turning DEBUG off entirely.
_NOISY_LOGGERS = (
    "httpcore",
    "httpcore.http11",
    "httpcore.connection",
    "hpack",
    "h11",
    "asyncio",
    "multipart",
    "multipart.multipart",
)

_configured = False


def configure_logging() -> None:
    global _configured
    if _configured:
        return
    settings = get_settings()
    level = logging.DEBUG if settings.debug else logging.INFO
    logging.basicConfig(level=level, format=_LOG_FORMAT, force=True)
    logging.getLogger("uvicorn.access").setLevel(level)
    for name in _NOISY_LOGGERS:
        logging.getLogger(name).setLevel(logging.INFO)
    _configured = True
