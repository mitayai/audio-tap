#!/usr/bin/env bash
# Builds release packages into dist/: source tarball, .deb, .rpm (when rpmbuild is installed),
# an Arch PKGBUILD, and SHA256SUMS. The same sources and tools give byte-identical output.
#
# SPDX-License-Identifier: GPL-3.0-only
set -euo pipefail
cd "$(dirname "$0")/.."

NAME=audio-tap
VERSION=$(cat VERSION)
RELEASE=1
DESC="Samplable virtual audio output and virtual microphone for PipeWire"
URL=https://github.com/mitayai/audio-tap
MAINTAINER="mitayai <mitayai@users.noreply.github.com>"
# fixed timestamp for reproducible output: the last commit, unless the caller sets one
export SOURCE_DATE_EPOCH=${SOURCE_DATE_EPOCH:-$(git log -1 --format=%ct)}
export LC_ALL=C
umask 022

[[ $VERSION =~ ^[0-9]+(\.[0-9]+){2}$ ]] || { echo "VERSION must look like 1.2.3" >&2; exit 1; }
sources=(audio-tap LICENSE README.md VERSION)
git diff --quiet HEAD -- "${sources[@]}" 2>/dev/null &&
    git ls-files --error-unmatch "${sources[@]}" >/dev/null 2>&1 ||
    echo "warning: building from files that are not committed" >&2

rm -rf dist build
mkdir -p dist build
work=$PWD/build

# --- source tarball; every package below is built from its contents
mkdir "$work/$NAME-$VERSION"
install -m 755 audio-tap "$work/$NAME-$VERSION/"
install -m 644 LICENSE README.md VERSION "$work/$NAME-$VERSION/"
tar --sort=name --mtime="@$SOURCE_DATE_EPOCH" --owner=0 --group=0 --numeric-owner --format=gnu \
    -C "$work" -cf - "$NAME-$VERSION" | gzip -9n > "dist/$NAME-$VERSION.tar.gz"
src=$work/$NAME-$VERSION
bash -n "$src/audio-tap"

# --- Debian and Ubuntu
root=$work/deb
install -D -m 755 "$src/audio-tap" "$root/usr/bin/$NAME"
mkdir -p "$root/usr/share/bash-completion/completions" "$root/usr/share/doc/$NAME" "$root/DEBIAN"
"$src/audio-tap" completion bash > "$root/usr/share/bash-completion/completions/$NAME"
install -m 644 "$src/README.md" "$root/usr/share/doc/$NAME/"
cat > "$root/usr/share/doc/$NAME/copyright" <<COPY
Format: https://www.debian.org/doc/packaging-manuals/copyright-format/1.0/
Upstream-Name: $NAME
Source: $URL

Files: *
Copyright: 2026 mitayai
License: GPL-3.0-only
 On Debian systems the full license text is in /usr/share/common-licenses/GPL-3.
COPY
cat > "$root/DEBIAN/control" <<CONTROL
Package: $NAME
Version: $VERSION-$RELEASE
Architecture: all
Maintainer: $MAINTAINER
Section: sound
Priority: optional
Homepage: $URL
Installed-Size: $(du -k -s --apparent-size "$root/usr" | cut -f1)
Depends: bash (>= 4.0), pipewire-pulse, pipewire-bin, pulseaudio-utils (>= 16), jq, ffmpeg, bsdextrautils, gawk | mawk
Recommends: wireplumber, bash-completion
Description: $DESC
 Creates a virtual output whose audio passes through to the speakers, and a
 virtual microphone that mixes the real microphone with played audio. Both
 can be sampled to WAV files on request.
CONTROL
(cd "$root" && find usr -type f -print0 | sort -z | xargs -0 md5sum > DEBIAN/md5sums)
find "$root" -exec touch -h -d "@$SOURCE_DATE_EPOCH" {} +
dpkg-deb --root-owner-group -Zxz --build "$root" "dist/${NAME}_$VERSION-${RELEASE}_all.deb" >/dev/null

# --- Fedora, openSUSE and relatives
cat > "$work/$NAME.spec" <<SPEC
Name:       $NAME
Version:    $VERSION
Release:    $RELEASE
Summary:    $DESC
License:    GPL-3.0-only
URL:        $URL
Source0:    %{name}-%{version}.tar.gz
BuildArch:  noarch
# file paths rather than package names, which differ between distributions
Requires:   bash >= 4.0
Requires:   /usr/bin/pactl
Requires:   /usr/bin/paplay
Requires:   /usr/bin/parecord
Requires:   /usr/bin/pw-link
Requires:   /usr/bin/jq
Requires:   /usr/bin/ffmpeg
Requires:   /usr/bin/column
Requires:   /usr/bin/awk
Recommends: wireplumber
Recommends: bash-completion

%description
Creates a virtual output whose audio passes through to the speakers, and a
virtual microphone that mixes the real microphone with played audio.

%prep
%setup -q

%build

%install
install -D -m 755 audio-tap %{buildroot}%{_bindir}/audio-tap
mkdir -p %{buildroot}%{_datadir}/bash-completion/completions
./audio-tap completion bash > %{buildroot}%{_datadir}/bash-completion/completions/audio-tap

%files
%license LICENSE
%doc README.md
%{_bindir}/audio-tap
%{_datadir}/bash-completion/completions/audio-tap
SPEC
cp "$work/$NAME.spec" dist/
if command -v rpmbuild >/dev/null; then
    # --nodeps: build requirements are checked against the rpm database, which is empty off RPM systems
    rpmbuild --quiet --nodeps -bb "$work/$NAME.spec" --define "_topdir $work/rpm" \
        --define "_sourcedir $PWD/dist" --define "_rpmdir $PWD/dist" \
        --define "_rpmfilename %%{NAME}-%%{VERSION}-%%{RELEASE}.%%{ARCH}.rpm" \
        --define "_buildhost reproducible" --define "use_source_date_epoch_as_buildtime 1" \
        --define "clamp_mtime_to_source_date_epoch 1" \
        --define "build_mtime_policy clamp_to_source_date_epoch"
else
    echo "skipped .rpm: rpmbuild is not installed" >&2
fi

# --- Arch Linux: a build recipe that downloads the released tarball and checks its checksum
sum=$(sha256sum "dist/$NAME-$VERSION.tar.gz" | cut -d' ' -f1)
cat > dist/PKGBUILD <<PKG
# Maintainer: $MAINTAINER
pkgname=$NAME
pkgver=$VERSION
pkgrel=$RELEASE
pkgdesc="$DESC"
arch=('any')
url="$URL"
license=('GPL-3.0-only')
depends=('bash' 'pipewire' 'pipewire-pulse' 'libpulse' 'jq' 'ffmpeg' 'util-linux' 'gawk')
optdepends=('wireplumber: session manager' 'bash-completion: load Tab completion automatically')
source=("\$url/releases/download/v\$pkgver/\$pkgname-\$pkgver.tar.gz")
sha256sums=('$sum')

package() {
    cd "\$pkgname-\$pkgver"
    install -Dm755 audio-tap "\$pkgdir/usr/bin/audio-tap"
    install -dm755 "\$pkgdir/usr/share/bash-completion/completions"
    ./audio-tap completion bash > "\$pkgdir/usr/share/bash-completion/completions/audio-tap"
    install -Dm644 README.md "\$pkgdir/usr/share/doc/\$pkgname/README.md"
}
PKG

(cd dist && find . -maxdepth 1 -type f ! -name SHA256SUMS -printf '%P\0' | sort -z | xargs -0 sha256sum > SHA256SUMS)
rm -rf "$work"
echo "built in dist/:"
ls -l dist
