FROM fedora:44 AS niri-build

RUN dnf install -y git patch rust cargo

RUN dnf install -y \
    gcc libudev-devel libgbm-devel libxkbcommon-devel \
    wayland-devel libinput-devel dbus-devel systemd-devel \
    libseat-devel pipewire-devel pango-devel cairo-gobject-devel \
    clang libdisplay-info-devel

RUN git clone https://github.com/GGEZUS/niri-tablet /src/niri-tablet \
    && cd /src/niri-tablet && git checkout v26.12.25

RUN git clone https://github.com/niri-wm/niri /src/niri \
    && cd /src/niri && git checkout v26.12

RUN cd /src/niri \
    && for p in /src/niri-tablet/pkg/*.patch; do patch -Np1 < "$p"; done \
    && cargo build --release


# Allow build scripts to be referenced without being copied into the final image
FROM scratch AS ctx
COPY build_files /
COPY system_files /system

# Base Image
FROM ghcr.io/zirconium-dev/zirconium:latest

## Other possible base images include:
# FROM ghcr.io/ublue-os/bazzite:latest
# FROM ghcr.io/ublue-os/bluefin-nvidia:stable
# 
# ... and so on, here are more base images
# Universal Blue Images: https://github.com/orgs/ublue-os/packages
# Fedora base image: quay.io/fedora/fedora-bootc:41
# CentOS base images: quay.io/centos-bootc/centos-bootc:stream10

### [IM]MUTABLE /opt
## Some bootable images, like Fedora, have /opt symlinked to /var/opt, in order to
## make it mutable/writable for users. However, some packages write files to this directory,
## thus its contents might be wiped out when bootc deploys an image, making it troublesome for
## some packages. Eg, google-chrome, docker-desktop.
##
## Uncomment the following line if one desires to make /opt immutable and be able to be used
## by the package manager.

RUN rm /opt && mkdir /opt

### MODIFICATIONS
## make modifications desired in your image and install packages by modifying the build.sh script
## the following RUN directive does all the things required to run "build.sh" as recommended.

RUN --mount=type=bind,from=ctx,source=/,target=/ctx \
    --mount=type=cache,dst=/var/cache \
    --mount=type=cache,dst=/var/log \
    --mount=type=tmpfs,dst=/tmp \
    /ctx/build.sh

# Add patched niri binary, overriding the existing one in /usr/bin
COPY --from=niri-build /src/niri/target/release/niri /usr/bin/niri   

### LINTING
## Verify final image and contents are correct.
RUN bootc container lint
