# shellcheck shell=bash disable=SC2034
SYSTEM_PKGS=(
    amd-ucode
    bluez-utils
    cups-pdf
    cups-pk-helper
    dmidecode
    dosfstools
    efibootmgr
    iwd
    kexec-tools
    libcamera
    networkmanager-openvpn
    openvpn
    pam-u2f
    sof-firmware
    system-config-printer
    tailscale
    ufw
    usbutils
    yubikey-manager
)

GPU_PKGS=(
    lib32-vulkan-radeon
    libva-nvidia-driver
    mesa-utils
    nvidia-open-dkms
    nvidia-prime
    nvidia-settings
    vulkan-tools
)

# Applications and tools only I need; the dotfiles install what their configs use.
APP_PKGS=(
    arduino-cli
    atac
    audacity
    bazaar
    discord
    freecad
    jolt
    libreoffice-fresh-pl
    php
    pinta
    podman
    prusa-slicer
    speedtest-cli
    vortix
    texlive-binextra
    texlive-latexextra
    texlive-mathscience
    texlive-langpolish
    texlive-fontsextra
    texlive-bibtexextra
)

FLATPAK_PKGS=(
    net.pistegamez.PekkaKana2
)

MISC_PKGS=(
    cmatrix
    espeak-ng
    jre-openjdk
    speech-dispatcher
    tesseract-data-pol
)
