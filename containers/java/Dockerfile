FROM eclipse-temurin:21-alpine
RUN addgroup --gid 1001 runner && \
    adduser --uid 1001 --ingroup runner --disabled-password --no-create-home --shell /bin/false runner
WORKDIR /code
