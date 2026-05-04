FROM python:3.12-slim

# Create a non-root user
RUN groupadd --gid 1001 runner && \
    useradd --uid 1001 --gid 1001 --no-create-home --shell /bin/false runner

# No entrypoint — command is provided at runtime by the API
USER runner
WORKDIR /code
