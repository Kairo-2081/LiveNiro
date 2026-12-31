# One live session: clones a repo, builds it with LiveNiro, and streams the running app with noVNC.
# Started by launcher.py, one container per visitor. Build from the repo root:
#   docker build -f live/Dockerfile -t liveniro-live .
FROM ubuntu:24.04

ENV DEBIAN_FRONTEND=noninteractive LANG=C.UTF-8 LC_ALL=C.UTF-8
RUN apt-get update -qq \
 && apt-get install -y -qq --no-install-recommends \
      ca-certificates curl git gnupg sudo iproute2 procps \
      xvfb x11-utils xdotool x11vnc novnc websockify xterm fonts-jetbrains-mono pulseaudio pulseaudio-utils socat \
      tigervnc-standalone-server tigervnc-tools x11-xserver-utils \
      fonts-dejavu-core fonts-liberation2 fonts-noto-color-emoji \
      ffmpeg python3 python3-venv python3-pip python3-yaml python3-tk build-essential \
 && curl -fsSL https://deb.nodesource.com/setup_22.x | bash - \
 && curl -fsSL -o /tmp/chrome.deb https://dl.google.com/linux/direct/google-chrome-stable_current_amd64.deb \
 && apt-get install -y -qq --no-install-recommends nodejs /tmp/chrome.deb \
 && rm -rf /tmp/chrome.deb /var/lib/apt/lists/*

COPY src /opt/liveniro/src
COPY live/session.sh live/settings.py /opt/liveniro/live/
RUN chmod +x /opt/liveniro/live/session.sh

EXPOSE 6080
ENTRYPOINT ["/opt/liveniro/live/session.sh"]
