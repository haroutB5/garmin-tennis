FROM ubuntu:22.04
ENV DEBIAN_FRONTEND=noninteractive
RUN apt-get update && apt-get install -y --no-install-recommends \
    xvfb openbox xdotool imagemagick x11-apps x11-utils scrot openjdk-17-jre-headless \
    libwebkit2gtk-4.0-37 libsoup2.4-1 libusb-1.0-0 libsecret-1-0 libgtk-3-0 \
    libjpeg-turbo8 libpng16-16 libglu1-mesa libgl1-mesa-dri libnotify4 dbus-x11 \
    gdb strace iproute2 net-tools procps fonts-dejavu-core fonts-roboto ca-certificates libxtst6 \
 && rm -rf /var/lib/apt/lists/*
