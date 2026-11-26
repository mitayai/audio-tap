#!/usr/bin/env bash
# Checks an installed audio-tap package: files, required commands and Tab completion.
# It does not test audio, so it needs no sound server or hardware.
#
# SPDX-License-Identifier: GPL-3.0-only
set -euo pipefail

fail() { echo "FAIL: $*" >&2; exit 1; }
completion=/usr/share/bash-completion/completions/audio-tap

(. /etc/os-release && echo "system: $PRETTY_NAME")
echo "bash: $BASH_VERSION"
[ -x /usr/bin/audio-tap ] || fail "audio-tap is not installed in /usr/bin"
# resolved, because some systems list /usr/sbin first and make it a link to /usr/bin
found=$(command -v audio-tap) || fail "audio-tap is not on the PATH"
[ "$(readlink -f "$found")" = /usr/bin/audio-tap ] || fail "another audio-tap comes first on the PATH: $found"

for c in pactl paplay parecord pw-link jq ffmpeg column awk timeout date grep; do
    command -v "$c" >/dev/null || fail "required command is missing: $c"
done

version=$(pactl --version | sed -n 1p)
echo "$version"
major=${version#pactl }
major=${major%%.*}
[ "$major" -ge 16 ] || fail "pactl 16 or later is required"

bash -n /usr/bin/audio-tap
audio-tap | grep '^usage: audio-tap' >/dev/null || fail "no usage text"
[ -f "$completion" ] || fail "completion file is missing"
audio-tap completion bash | diff - "$completion" || fail "completion file does not match the script"
bash -c "source $completion && complete -p audio-tap" >/dev/null || fail "completion does not load"
echo "PASS"
