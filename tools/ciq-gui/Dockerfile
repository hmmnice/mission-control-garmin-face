# Runtime for Garmin's GUI tools (SDK Manager, simulator), which need webkit2gtk-4.0 —
# not shipped by Ubuntu 26.04. The compiler (monkeyc) runs fine on the host.
FROM ubuntu:22.04
ENV DEBIAN_FRONTEND=noninteractive
RUN apt-get update && apt-get install -y --no-install-recommends \
        libwebkit2gtk-4.0-37 libsoup2.4-1 libjavascriptcoregtk-4.0-18 libgtk-3-0 \
        libusb-1.0-0 libsm6 libxtst6 libsecret-1-0 libgl1 libegl1 libpng16-16 libjpeg8 \
        libcanberra-gtk3-module dbus-x11 ca-certificates fonts-dejavu-core xauth libcurl4 \
        openjdk-17-jre-headless \
    && rm -rf /var/lib/apt/lists/*
