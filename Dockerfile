# ──────────────────────────────────────────────────────────────────────────────
# Dockerfile — Crypto Sentiment & Price Ticker
# Multi-stage, production-grade container for FastAPI + Prometheus metrics
# ──────────────────────────────────────────────────────────────────────────────

# ---------- Stage 1: Builder ----------
FROM python:3.11-slim AS builder

WORKDIR /build

# Install build dependencies for compiled Python packages
RUN apt-get update && \
    apt-get install -y --no-install-recommends gcc libffi-dev && \
    rm -rf /var/lib/apt/lists/*

COPY requirements.txt .

# Install Python dependencies into a virtual environment
RUN python -m venv /opt/venv && \
    /opt/venv/bin/pip install --no-cache-dir --upgrade pip && \
    /opt/venv/bin/pip install --no-cache-dir -r requirements.txt

# Download TextBlob NLTK corpora (needed for sentiment analysis)
RUN /opt/venv/bin/python -m textblob.download_corpora

# ---------- Stage 2: Production ----------
FROM python:3.11-slim AS production

# Labels for container metadata
LABEL maintainer="yuvraj"
LABEL description="Real-Time Crypto Sentiment & Price Ticker"
LABEL version="1.0.0"

# Copy virtual environment from builder
COPY --from=builder /opt/venv /opt/venv

# Copy NLTK data downloaded by TextBlob
COPY --from=builder /root/nltk_data /root/nltk_data

# Set venv as the active Python
ENV PATH="/opt/venv/bin:$PATH"

# App configuration defaults (can be overridden at runtime)
ENV LOG_LEVEL=INFO \
    FETCH_INTERVAL_SECONDS=30 \
    CHAOS_INTERVAL_SECONDS=45 \
    CHAOS_PROBABILITY=0.15 \
    HTTP_TIMEOUT_SECONDS=10 \
    PORT=8000

WORKDIR /app

# Copy application source
COPY app.py .

# Expose the application port
EXPOSE 8000

# Health check — uses the /healthz endpoint
HEALTHCHECK --interval=30s --timeout=5s --start-period=10s --retries=3 \
    CMD python -c "import urllib.request; urllib.request.urlopen('http://localhost:8000/healthz')" || exit 1

# Run the application
CMD ["python", "app.py"]
