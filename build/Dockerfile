FROM alpine:3.23

COPY packages-build.txt /tmp/packages-build.txt

RUN apk add --no-cache $(grep -Ev '^[[:space:]]*(#|$)' /tmp/packages-build.txt)

WORKDIR /workspace
