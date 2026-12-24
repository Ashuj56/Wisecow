
FROM debian:bookworm-slim

ENV DEBIAN_FRONTEND=noninteractive \
    PATH="/usr/games:${PATH}"

RUN apt-get update && \
    apt-get install -y --no-install-recommends \
        bash \
        cowsay \
        fortune-mod \
        fortunes-min \
        netcat-openbsd \
    && apt-get clean \
    && rm -rf /var/lib/apt/lists/*

WORKDIR /app

COPY --chmod=755 wisecow.sh /app/wisecow.sh

RUN sed -i 's/\r$//' /app/wisecow.sh && \
    useradd --system --no-create-home --uid 10001 wisecow && \
    chown -R wisecow:wisecow /app

USER 10001

EXPOSE 4499

CMD ["/app/wisecow.sh"]
