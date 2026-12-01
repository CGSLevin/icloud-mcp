# Base image pinned by digest: a rebuild uses exactly this image, never whatever 3.12-slim points at that day.
# Update both the tag and the digest together (docker buildx imagetools inspect python:<tag>).
FROM python:3.12.16-slim-trixie@sha256:5b5fe805d367f8f5a359ded6ab2652b7f9a206453ee6ee789c0045ba6ec15016
ENV PYTHONUNBUFFERED=1 PIP_NO_CACHE_DIR=1 PIP_DISABLE_PIP_VERSION_CHECK=1
WORKDIR /app
# Every dependency at an exact version with its hashes (requirements-docker.txt); nothing else is fetched.
COPY requirements-docker.txt ./
RUN pip install --no-deps --require-hashes -r requirements-docker.txt
COPY pyproject.toml README.md ./
COPY src ./src
# The package itself, built offline with the pinned setuptools; pip check fails the build if the lock misses a dependency.
RUN pip install --no-deps --no-build-isolation --no-index . && pip check
RUN useradd --system --uid 10001 app && mkdir /data && chown app /data
USER app
# The Mac-helper bridge stays on loopback inside the container (the default): this image publishes no bridge port.
ENV DATA_DIR=/data MCP_HOST=0.0.0.0 MCP_PORT=8000
# Hosted defaults: read-only, nothing sent, settings only from the environment, sign-in only from Claude.
# Each is an ordinary setting: a value in .env (env_file) wins over these. See docs/HOSTING.md before changing them.
ENV READ_ONLY=true \
    ALLOW_SEND=false \
    SEND_REQUIRES_APPROVAL=true \
    ALLOW_CALENDAR_INVITES=false \
    DASHBOARD_SETTINGS=off \
    OWNER_PASSWORD_LOGIN=false \
    OAUTH_ALLOWED_REDIRECT_HOSTS=claude.ai,claude.com
VOLUME /data
EXPOSE 8000
HEALTHCHECK --interval=30s --timeout=5s CMD python -c "import urllib.request; urllib.request.urlopen('http://localhost:8000/healthz')" || exit 1
CMD ["python", "-m", "icloud_mcp"]
