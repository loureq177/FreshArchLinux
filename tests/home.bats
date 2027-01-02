#!/usr/bin/env bats
# rclone-sync, the personal script stowed from home/

load helpers

setup() {
    sandbox_setup
    stub qs
    stub notify-send
    # Something to back up: rclone-sync refuses to mirror an empty home.
    mkdir -p "$HOME/Documents"
}

# --- rclone-sync -------------------------------------------------------------

@test "rclone-sync: syncs the home dir to the default remote, skipping dotfiles and build dirs" {
    stub rclone
    sut "$BIN/rclone-sync"
    assert_status 0
    assert_call_like "rclone sync $HOME google-drive-backup:mlorenc-backup --exclude=.*/** --exclude=.* --exclude=node_modules/**"
    assert_call_like "--drive-use-trash=true"
    assert_call_like "--one-file-system"
    refute_call_like "--progress"
    refute_call_like "notify-send"
}

@test "rclone-sync: backup.conf overrides source and remote" {
    stub rclone
    mkdir -p "$HOME/.config/rclone"
    mkdir -p "$HOME/My Docs/letters"
    printf 'RCLONE_BACKUP_SOURCE="%s/My Docs"\nRCLONE_BACKUP_REMOTE="b2:bucket"\n' "$HOME" >"$HOME/.config/rclone/backup.conf"
    sut "$BIN/rclone-sync"
    assert_status 0
    assert_call_like "rclone sync $HOME/My Docs b2:bucket --exclude"
}

@test "rclone-sync: the example config is a valid starting point" {
    stub rclone
    mkdir -p "$HOME/.config/rclone"
    cp "$REPO/home/.config/rclone/backup.conf.example" "$HOME/.config/rclone/backup.conf"
    sut "$BIN/rclone-sync"
    assert_status 0
    assert_call_like "rclone sync "
}

@test "rclone-sync: never mirrors an empty or unmounted home over the backup" {
    stub rclone
    rmdir "$HOME/Documents"
    sut "$BIN/rclone-sync"
    assert_status 1
    assert_call_like "Backup skipped"
    refute_call_like "rclone sync"
}

@test "rclone-sync: a failed sync notifies and keeps rclone's exit code" {
    stub rclone 'exit 7'
    sut "$BIN/rclone-sync"
    assert_status 7
    assert_call_like "Rclone Sync failed"

    # Even when notify-send itself fails (no graphical session/D-Bus), preserve rclone's exit code.
    stub notify-send 'exit 1'
    sut "$BIN/rclone-sync"
    assert_status 7
}

@test "rclone-sync: does not start twice" {
    stub rclone
    exec 9>"$XDG_RUNTIME_DIR/rclone-sync.lock"
    flock -n 9
    sut "$BIN/rclone-sync"
    exec 9>&-
    assert_status 0
    assert_output_like "already running"
    refute_call_like "rclone"
}


# --- legion-backlight --------------------------------------------------------

@test "legion-backlight --once: nudges the level down and back, twice" {
    stub brightnessctl '[[ "$*" == *get* ]] && echo 100; true'
    sut "$BIN/legion-backlight" --once
    assert_status 0
    [[ "$(call_count "brightnessctl -q -c backlight set 99")" -eq 2 ]] || fail "$(calls)"
    [[ "$(call_count "brightnessctl -q -c backlight set 100")" -eq 2 ]] || fail "$(calls)"
}

@test "legion-backlight --once: nudges upwards from zero" {
    stub brightnessctl '[[ "$*" == *get* ]] && echo 0; true'
    sut "$BIN/legion-backlight" --once
    assert_status 0
    assert_call "brightnessctl -q -c backlight set 1"
    assert_call "brightnessctl -q -c backlight set 0"
}

# --- mesa-egl / dgpu-run -----------------------------------------------------

@test "mesa-egl: runs the command with its arguments and exit status" {
    sut env -u AQ_DRM_DEVICES -u __EGL_VENDOR_LIBRARY_FILENAMES "$BIN/mesa-egl" sh -c 'echo "$1|$2|${__EGL_VENDOR_LIBRARY_FILENAMES-unset}"; exit 7' _ "a b" c
    assert_status 7
    [[ "$output" == "a b|c|unset" ]] || fail "$output"
}

@test "mesa-egl: keeps an EGL vendor the user chose and ignores unknown cards" {
    sut env AQ_DRM_DEVICES=/dev/dri/card1 __EGL_VENDOR_LIBRARY_FILENAMES=/custom.json "$BIN/mesa-egl" sh -c 'echo "$__EGL_VENDOR_LIBRARY_FILENAMES"'
    assert_status 0
    [[ "$output" == /custom.json ]]

    sut env -u __EGL_VENDOR_LIBRARY_FILENAMES AQ_DRM_DEVICES=/dev/dri/no-such-card "$BIN/mesa-egl" sh -c 'echo "${__EGL_VENDOR_LIBRARY_FILENAMES-unset}"'
    assert_status 0
    [[ "$output" == unset ]] || fail "$output"
}

@test "dgpu-run: drops the iGPU Vulkan pin before handing over to prime-run" {
    stub prime-run "echo \"prime-env \${VK_DRIVER_FILES-unset} \${VK_ICD_FILENAMES-unset}\" >>'$CALLS'"
    sut env VK_DRIVER_FILES=/igpu.json VK_ICD_FILENAMES=/igpu.json "$BIN/dgpu-run" game --flag "two words"
    assert_status 0
    assert_call "prime-run game --flag two words"
    assert_call "prime-env unset unset"
}

# --- cloud-drive -------------------------------------------------------------

@test "cloud-drive: validates Google OAuth credentials, WebDAV URLs, aliases, and folder names" {
    python3 - "$BIN/cloud-drive" <<'PY'
import importlib.machinery, importlib.util, sys, tempfile
from pathlib import Path
from unittest import mock

script = Path(sys.argv[1])
loader = importlib.machinery.SourceFileLoader("cloud_drive", str(script))
spec = importlib.util.spec_from_loader("cloud_drive", loader)
cd = importlib.util.module_from_spec(spec)
loader.exec_module(cd)

assert cd.validate_google_credentials("123456-abc9xyz.apps.googleusercontent.com", "GOCSPX-secretValue123") is None
assert cd.validate_google_credentials("bad-id", "GOCSPX-123") is not None
assert cd.validate_google_credentials("123456-abc9xyz.apps.googleusercontent.com", "has space") is not None

assert cd.nextcloud_webdav_url("cloud.example.com", "alice") == "https://cloud.example.com/remote.php/dav/files/alice/"
assert cd.nextcloud_webdav_url("https://cloud.example.com/", "alice") == "https://cloud.example.com/remote.php/dav/files/alice/"
assert cd.nextcloud_webdav_url("https://dav.example.com/dav/personal", "alice") == "https://dav.example.com/dav/personal/"

cfg = {
    "gdrive": {"type": "drive"},
    "Cloud": {"type": "alias", "remote": "gdrive:Docs"},
    "own": {"type": "drive", "client_id": "1-a.apps.googleusercontent.com", "client_secret": "GOCSPX-x"},
}
assert cd.base_of("Cloud", cfg) == "gdrive"
assert cd.shared_client("Cloud", cfg) is True
assert cd.shared_client("own", cfg) is False

with tempfile.TemporaryDirectory(prefix="test-cloud-") as td:
    root = Path(td)
    cf = root / "google-client"
    assert cd.own_client(cfg, cf) == ("1-a.apps.googleusercontent.com", "GOCSPX-x")
    cd.save_client("2-b.apps.googleusercontent.com", "GOCSPX-y", cf)
    assert cd.own_client({}, cf) == ("2-b.apps.googleusercontent.com", "GOCSPX-y")
    assert (cf.stat().st_mode & 0o777) == 0o600

    (root / "Occupied").mkdir()
    (root / "Occupied/file.txt").write_text("hi", encoding="utf-8")
    (root / "Empty").mkdir()
    (root / "RegularFile").write_text("hi", encoding="utf-8")
    with mock.patch.object(cd, "systemctl", return_value=False):
        assert cd.bad_name("bad name", {}, root) is not None
        assert cd.bad_name("Occupied", {}, root) is not None
        assert cd.bad_name("RegularFile", {}, root) is not None
        assert cd.bad_name("Empty", {}, root) is None
        assert cd.bad_name("GoogleDrive", {}, root) is None
PY
}

@test "wayvnc.service enables GPU VAAPI encoding and 60 FPS cap" {
    local unit="$REPO/home/.config/systemd/user/wayvnc.service"
    grep -qF -- "--gpu" "$unit"
    grep -qF -- "--max-fps=60" "$unit"
    grep -qF -- "--exit-on-disconnect" "$unit"
}
