FROM node:20-alpine

# Create a non-root user
RUN addgroup --gid 1001 runner && \
    adduser --uid 1001 --ingroup runner --disabled-password --no-create-home --shell /bin/false runner

# No entrypoint — command is provided at runtime by the API
USER runner
WORKDIR /code
