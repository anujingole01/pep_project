FROM alpine:3.19
RUN apk add --no-cache gcc musl-dev && \
    addgroup --gid 1001 runner && \
    adduser --uid 1001 --ingroup runner --disabled-password --no-create-home --shell /bin/false runner
WORKDIR /code
