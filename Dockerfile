# syntax=docker/dockerfile:1
# hermes-finance as a container: the dashboard (`finance serve`) and the `finance` CLI in one image.
# See docker/README.md for first-run setup (the built-in login can only be enrolled from localhost).
#
#   docker compose build
#   docker compose build --build-arg EXTRAS="--extra mcp"      # optional extras: mcp, pdf, enablebanking, photos
FROM ghcr.io/astral-sh/uv:python3.12-bookworm-slim

ARG EXTRAS=""

ENV UV_COMPILE_BYTECODE=1 \
    UV_LINK_MODE=copy \
    UV_PYTHON_DOWNLOADS=never \
    PYTHONUNBUFFERED=1 \
    PATH="/app/.venv/bin:${PATH}" \
    HOME=/home/app \
    FINANCE_DATA_DIR=/data \
    FINANCE_SECRETS_FILE=/config/secrets.env

# Not root. /data holds finance.db, /config holds secrets.env (the app writes it 0600); both directories are 0700.
RUN useradd --uid 1000 --create-home --shell /usr/sbin/nologin app \
 && mkdir -p /app /data /config \
 && chown app:app /app /data /config \
 && chmod 700 /data /config

WORKDIR /app
COPY --chown=app:app pyproject.toml uv.lock .python-version README.md LICENSE ./
COPY --chown=app:app src ./src
COPY --chown=app:app hermes_plugin ./hermes_plugin
COPY --chown=app:app docker/healthcheck.py /usr/local/bin/hf-healthcheck

USER app
# A locked install: the versions in uv.lock, no dev tools. The project is installed editable, so /app is the checkout
# the app reads its own files from (the same layout as `git clone` + `uv sync`).
RUN uv sync --frozen --no-dev $EXTRAS

VOLUME ["/data", "/config"]
EXPOSE 8765

HEALTHCHECK --interval=60s --timeout=5s --start-period=20s --retries=3 \
    CMD ["python", "/usr/local/bin/hf-healthcheck"]

# 0.0.0.0 inside the container; the app refuses to start on a network address until the built-in login (or a trusted
# proxy) protects it, so a first start before setup exits with the reason in `docker compose logs`.
CMD ["finance", "serve", "--host", "0.0.0.0", "--port", "8765"]
