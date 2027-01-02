#!/usr/bin/env bats
# The installer itself only runs on a fresh machine; this keeps it parseable.

load helpers

@test "scripts parse and pass shellcheck" {
    bash -n "$REPO/fresh_archlinux.sh"
    bash -n "$REPO/packages.sh"
    need shellcheck
    local shell_scripts
    mapfile -t shell_scripts < <(grep -l '^#!.*bash' "$REPO"/home/.local/bin/*)
    # Sourced files are only known at run time (packages.sh, backup.conf).
    shellcheck -e SC1090,SC1091 "$REPO/fresh_archlinux.sh" "${shell_scripts[@]}"
}

@test "python scripts compile" {
    local f
    for f in $(grep -l '^#!.*python3' "$REPO"/home/.local/bin/*); do
        python3 -c 'import ast, sys; ast.parse(open(sys.argv[1]).read(), sys.argv[1])' "$f"
    done
}

@test "package arrays have no duplicates" {
    local dups
    dups="$(bash -c 'source "$1"; printf "%s\n" "${SYSTEM_PKGS[@]}" "${GPU_PKGS[@]}" "${APP_PKGS[@]}" "${MISC_PKGS[@]}"' _ "$REPO/packages.sh" | sort | uniq -d)"
    [[ -z "$dups" ]] || fail "listed more than once:" "$dups"
}

@test "no package is listed both here and in hal or .files" {
    local dotfiles="$HOME/Projects/hal"
    [[ -d "$dotfiles" ]] || skip "hal is not checked out at ~/Projects/hal"
    local both
    both="$(comm -12 \
        <(bash -c 'source "$1"; printf "%s\n" "${SYSTEM_PKGS[@]}" "${GPU_PKGS[@]}" "${APP_PKGS[@]}" "${MISC_PKGS[@]}"' _ "$REPO/packages.sh" | sort -u) \
        <(grep -hvE '^\s*(#|$)' "$dotfiles"/{packages.txt,packages-laptop.txt} "$HOME/.files/packages-arch.txt" 2>/dev/null | sort -u))"
    [[ -z "$both" ]] || fail "also installed by the desktop or .files:" "$both"
}

@test "every unit fresh_archlinux.sh enables from home/ exists there, and the other way round" {
    local unit base
    for unit in "$REPO"/home/.config/systemd/user/*.{timer,path}; do
        [[ -f "$unit" ]] || continue
        grep -q "${unit##*/}" "$REPO/fresh_archlinux.sh" || fail "${unit##*/} is never enabled"
        base="${unit%.*}"
        [[ -f "${base}.service" ]] || fail "no service for ${unit##*/}"
        script="$(sed -n 's|^ExecStart=%h/.local/bin/||p' "${base}.service")"
        [[ -x "$REPO/home/.local/bin/$script" ]] || fail "${unit##*/} runs '$script', which is not in home/.local/bin"
    done
}

@test "this laptop's local.lua loads in hal's Hyprland config" {
    local dotfiles="$HOME/Projects/hal/home/.config/hypr"
    [[ -f "$dotfiles/hyprland.lua" ]] || skip "hal is not checked out at ~/Projects/hal"
    need Hyprland
    local home="$BATS_TEST_TMPDIR/home"
    mkdir -p "$home/.config"
    cp -r "$dotfiles" "$home/.config/hypr"
    cp "$REPO/home/.config/hypr/local.lua" "$home/.config/hypr/local.lua"
    # Hyprland 0.57.2's --verify-config segfaults on any hl.timer.
    echo 'hl.timer(function() end, { timeout = 100, type = "repeat" })' >"$BATS_TEST_TMPDIR/timer.lua"
    env XDG_RUNTIME_DIR="$BATS_TEST_TMPDIR" timeout 30 Hyprland --verify-config --config "$BATS_TEST_TMPDIR/timer.lua" >/dev/null 2>&1 ||
        skip "this Hyprland's --verify-config crashes on hl.timer"
    run env HOME="$home" XDG_RUNTIME_DIR="$BATS_TEST_TMPDIR" timeout 30 Hyprland --verify-config --config "$home/.config/hypr/hyprland.lua"
    [[ "$output" == *"config ok"* ]] || fail "$output"
}

@test "stow links home without folding ~/.config/pipewire or ~/.local/share/pkgbuilds into a repo symlink" {
    need stow
    local tmp_home="$BATS_TEST_TMPDIR/home"
    mkdir -p "$tmp_home/.local/bin" "$tmp_home/.local/share/pkgbuilds" "$tmp_home/.config/rclone" "$tmp_home/.config/systemd/user/quickshell.service.d"
    (cd "$REPO" && stow --target "$tmp_home" --restow home)
    [[ -d "$tmp_home/.config/pipewire" && ! -L "$tmp_home/.config/pipewire" ]] || fail "~/.config/pipewire was tree-folded into a symlink"
    [[ -d "$tmp_home/.local/share/pkgbuilds" && ! -L "$tmp_home/.local/share/pkgbuilds" ]] || fail "~/.local/share/pkgbuilds was tree-folded into a symlink"
}
