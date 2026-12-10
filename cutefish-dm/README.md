Cutefish-DM baseline — rebuilding from a fresh VM

Everything that must be in place before the cutefish-dm test will run. A fresh VM has none of it. Run these in order, from a root shell, and check each step before the next.
What the baseline is

The cutefish-dm test needs five things that the port's packages do not install:

    The cutefish-dm binary and its helper/session launcher (from the upstream source, not in the repo).

    The cutefish-greeter system user (the daemon refuses to start without it).

    The corrected PAM files (session include system-login, not the upstream Debian common-* files).

    The dinit service file (/etc/dinit.d/cutefish-dm).

    The session-script socket fix (WAYLAND_DISPLAY made session-unique).

A VM reset wipes all five. The port's packages (cutefish-core, cutefish-compositor, etc.) survive a reset only if the VM snapshot includes them; the five items above do not, because they were created by hand.
Step 0 — confirm the port's packages are present

The cutefish-dm test depends on the Cutefish desktop packages. If the VM is a fresh install, they are not there. Check:
bash

pacman -Q cutefish-core cutefish-compositor cutefish-toolkit 2>&1
ls /usr/bin/cutefish-compositor /usr/bin/cutefish-session /usr/bin/cutefish-wayland-session 2>&1

If any are missing, the repo's build-all.sh must be run first (the 23 packages). The cutefish-dm baseline assumes the desktop is installed and working.
Step 1 — the cutefish-dm binary

The upstream source is not in the repo. Clone and build it:
bash

cd ~
git clone https://github.com/cutefishos/cutefish-dm
cd cutefish-dm
cmake -S . -B build -G Ninja \
  -DCMAKE_BUILD_TYPE=Release \
  -DCMAKE_INSTALL_PREFIX=/usr \
  -DCMAKE_INSTALL_LIBDIR=lib \
  -DBUILD_TESTING=OFF
cmake --build build -j$(nproc)
sudo cmake --install build

Problem: cmake --install tries to install a systemd unit to /usr/lib/systemd/system and fails with permission denied, because the path is absolute and ignores the prefix. The install stops there. The binaries are installed before the failure:
text

/usr/bin/cutefish-dm
/usr/libexec/cutefish-dm-helper
/usr/libexec/cutefish-dm-session

Verify:
bash

ls -l /usr/bin/cutefish-dm /usr/libexec/cutefish-dm-helper /usr/libexec/cutefish-dm-session

If the install failed before the binaries, remove the systemd install lines from CMakeLists.txt first:
bash

cd ~/cutefish-dm
python3 - CMakeLists.txt <<'PY'
import re, sys
p = sys.argv[1]
s = open(p).read()
s = re.sub(r'install\(FILES data/cutefish-dm\.service[^)]*\)\n', '', s)
s = re.sub(r'foreach\(unit pipewire\..*?endforeach\(\)\n', '', s, flags=re.S)
open(p, 'w').write(s)
PY

Then re-run cmake --install build. The binaries install cleanly.
Step 2 — the greeter user

The daemon exits with critical: No login screen user cutefish-greeter if the user is missing. Create it:
bash

sudo useradd --system --user-group \
  --home-dir /var/lib/cutefish-greeter \
  --create-home \
  --shell /usr/bin/nologin \
  cutefish-greeter

Verify:
bash

id cutefish-greeter
ls -ld /var/lib/cutefish-greeter

Expected: uid=967(cutefish-greeter) (the UID may differ on a fresh VM; the name is what matters), and the home directory exists with drwx------ or drwxr-sr-x.

Note: the earlier round-1 finding said the home must be 2755 (chmod 2755). Round 2 disproved that — the user check passed with useradd's default 0700. Do not chmod unless the daemon fails with the user error despite the user existing.
Step 3 — the PAM files

The upstream package installs Debian PAM files that reference common-auth, common-account, common-session, common-password, and pam_selinux. Artix does not have those files; it uses system-auth and system-login. The corrected stack:
bash

for f in /etc/pam.d/cutefish-dm /etc/pam.d/cutefish-dm-greeter; do
sudo tee "$f" >/dev/null <<'EOF'
#%PAM-1.0
auth       include     system-auth
account    include     system-auth
password   include     system-auth
session    include     system-login
EOF
done

Verify:
bash

grep -l 'session.*include.*system-login' /etc/pam.d/cutefish-dm /etc/pam.d/cutefish-dm-greeter

Expected: both file paths printed.

Why system-login and not system-auth: on Artix, pam_elogind.so and pam_rundir.so live in system-login, as dash-prefixed lines. system-auth contains neither. The round-1 stack used system-auth, which never reached pam_elogind, which is why the greeter could not set XDG_RUNTIME_DIR. The system-login include is the fix.
Step 4 — the dinit service file

A VM reset wipes /etc/dinit.d/cutefish-dm. Recreate it:
bash

sudo tee /etc/dinit.d/cutefish-dm >/dev/null <<'EOF'
type            = process
command         = /usr/bin/cutefish-dm
restart         = false
log-type        = file
logfile         = /var/log/cutefish-dm.log
EOF

Verify:
bash

sudo dinit-check cutefish-dm

Expected: No problems found. If it reports a problem, the service file is malformed or a dependency is missing.

Do not dinitctl enable cutefish-dm yet. The service is started manually for the test. Enabling it at boot before the session path is proven leaves the VM without a working display manager if the session fails.
Step 5 — the session-script socket fix

The collision: /usr/bin/cutefish-wayland-session hardcodes WAYLAND_DISPLAY=cutefish-0. Two sessions for the same user (e.g., the SDDM-started Cutefish session on tty8 and a cutefish-dm-started session) both try to claim cutefish-0, and the second one fails with unable to lock lockfile /run/user/1000/cutefish-0.lock.

The fix makes the socket name session-unique:
bash

sudo python3 - <<'PY'
import pathlib
p = pathlib.Path('/usr/bin/cutefish-wayland-session')
s = p.read_text()
old = 'export WAYLAND_DISPLAY=cutefish-0\n'
new = 'export WAYLAND_DISPLAY="cutefish-${XDG_SESSION_ID:-0}"\n'
assert s.count(old) == 1, f"WAYLAND_DISPLAY line: {s.count(old)} matches"
p.write_text(s.replace(old, new))
print("WAYLAND_DISPLAY made session-unique")
PY
grep -n 'WAYLAND_DISPLAY' /usr/bin/cutefish-wayland-session

Expected: 14:export WAYLAND_DISPLAY="cutefish-${XDG_SESSION_ID:-0}".

Caveat: this edit is to the installed script, which is owned by the cutefish-core package. A package upgrade or reinstall overwrites it. For the test, reapply after any cutefish-core reinstall. For the long-term fix, the edit belongs in the cutefish-core PKGBUILD's prepare().
Step 6 — verify the full baseline

Run all the checks in one go:
bash

echo "=== binaries"
ls -l /usr/bin/cutefish-dm /usr/libexec/cutefish-dm-helper /usr/libexec/cutefish-dm-session 2>&1
echo "=== greeter user"
id cutefish-greeter 2>&1
echo "=== PAM files"
grep -l 'session.*include.*system-login' /etc/pam.d/cutefish-dm /etc/pam.d/cutefish-dm-greeter 2>&1
echo "=== service file"
sudo dinit-check cutefish-dm 2>&1 | tail -1
echo "=== session script"
grep -n 'WAYLAND_DISPLAY' /usr/bin/cutefish-wayland-session 2>&1

Expected:

    The three binaries are present.

    uid=967(cutefish-greeter) (or the VM's UID).

    Both PAM file paths printed.

    No problems found.

    14:export WAYLAND_DISPLAY="cutefish-${XDG_SESSION_ID:-0}".

If all five are green, the baseline is complete and the test can run.
Step 7 — the test sequence

The test is the password login at the cutefish-dm greeter, from a TTY, with SDDM stopped.

1. Switch to tty3 using the VM's send-key menu (Right-Ctrl F3 in VirtualBox, View → Send Key → Ctrl-Alt-F3 in virt-manager, Ctrl+Alt+Space then F3 in VMware). Log in as kev.

2. Stop SDDM and start cutefish-dm:
bash

sudo dinitctl stop sddm
sudo dinitctl start cutefish-dm

3. Switch to tty1 (the greeter) with the send-key menu, log in as kev with the password.

4. If the desktop appears, check the session:
bash

echo "WAYLAND_DISPLAY=$WAYLAND_DISPLAY"
echo "XDG_SESSION_ID=$XDG_SESSION_ID"
loginctl session-status "$XDG_SESSION_ID"
pgrep -af cutefish-compositor
ls -l /run/user/1000/cutefish-*

The WAYLAND_DISPLAY should be cutefish-<id>, not cutefish-0. The loginctl should show Service: cutefish-dm, Desktop: Cutefish. The pgrep should show the compositor with the new socket name.

5. The two-session test (the fix's purpose): while the cutefish-dm session is running, switch to tty3 and sudo dinitctl start sddm, then log in to Plasma on tty8. Both sessions should be alive with different WAYLAND_DISPLAY names. That is the scenario the collision was in.

6. Recovery if the screen is dead: from tty3:
bash

sudo dinitctl stop cutefish-dm
sudo dinitctl start sddm

Step 8 — if the greeter does not appear

Check the daemon log:
bash

sudo cat /var/log/cutefish-dm.log | tail -40

The failure modes and their fixes:
Log line	Cause	Fix
critical: No login screen user cutefish-greeter	The greeter user is missing	Step 2
Failed to create the Wayland socket	Socket collision	Step 5 (or stop the other session)
Nothing in the log, service STOPPED (terminated; exited - status 1)	The daemon died before logging	Check the PAM files (Step 3) and the binaries (Step 1)
PAM errors	The PAM stack is wrong	Step 3
What a VM reset wipes, and what it does not
Item	Survives a reset?	Where it lives
Port packages (toolkit, compositor, etc.)	Only if the snapshot includes them	pacman database
cutefish-dm binaries	No, if built by hand from ~/cutefish-dm	/usr/bin/cutefish-dm, /usr/libexec/
cutefish-greeter user	No	/etc/passwd, /var/lib/cutefish-greeter
PAM files	No (overwritten by package reinstall)	/etc/pam.d/
dinit service file	No	/etc/dinit.d/cutefish-dm
Session-script socket fix	No (overwritten by cutefish-core reinstall)	/usr/bin/cutefish-wayland-session line 14
WAYLAND_DISPLAY edit	Same as above	Same

The long-term fix is the PKGBUILD. A package installs the binaries, the service file, and the PAM files, and a .install script creates the greeter user. The session-script edit goes in the cutefish-core PKGBUILD's prepare(). With the package, the baseline survives a reset because it is part of the pacman state. Until then, this document is the rebuild procedure.
The PKGBUILD, for the record

The cutefish-dm PKGBUILD, based on the rounds:
bash

pkgname=cutefish-dm
_repo=cutefish-dm
pkgver=1.0.0
pkgrel=1
pkgdesc='Cutefish display manager'
arch=('x86_64')
url="https://github.com/cutefishos/$_repo"
license=('BSD-3-Clause')
depends=('cutefish-toolkit' 'glibc' 'libgcc' 'libstdc++' 'libelogind' 'icu' 'libcap' 'pam')
makedepends=('git' 'cmake' 'ninja')
install=cutefish-dm.install
source=("$_repo::git+https://github.com/cutefishos/$_repo.git#commit=HEAD"
        cutefish-dm.service)
sha256sums=('SKIP' 'SKIP')

pkgver() {
  cd "$_repo"
  printf '1.0.%s' "$(git log -1 --format=%cd --date=format:%Y%m%d)"
}

prepare() {
  python3 - "$_repo/CMakeLists.txt" <<'PYEOF'
import re, sys
p = sys.argv[1]
s = open(p).read()
s = re.sub(r'install\(FILES data/cutefish-dm\.service[^)]*\)\n', '', s)
s = re.sub(r'foreach\(unit pipewire\..*?endforeach\(\)\n', '', s, flags=re.S)
open(p, 'w').write(s)
PYEOF
}

build() {
  cmake -S "$_repo" -B build -G Ninja \
    -DCMAKE_BUILD_TYPE=Release \
    -DCMAKE_INSTALL_PREFIX=/usr \
    -DCMAKE_INSTALL_LIBDIR=lib \
    -DBUILD_TESTING=OFF
  cmake --build build
}

package() {
  DESTDIR="$pkgdir" cmake --install build
  install -Dm644 "$_repo/LICENSE" "$pkgdir/usr/share/licenses/$pkgname/LICENSE"
  install -Dm644 cutefish-dm.service "$pkgdir/etc/dinit.d/cutefish-dm"
  # PAM files: the corrected Artix stack, not the upstream Debian files
  install -Dm644 /dev/stdin "$pkgdir/etc/pam.d/cutefish-dm" <<'EOF'
#%PAM-1.0
auth       include     system-auth
account    include     system-auth
password   include     system-auth
session    include     system-login
EOF
  install -Dm644 /dev/stdin "$pkgdir/etc/pam.d/cutefish-dm-greeter" <<'EOF'
#%PAM-1.0
auth       include     system-auth
account    include     system-auth
password   include     system-auth
session    include     system-login
EOF
  if [ -d "$pkgdir/usr/lib/systemd" ]; then
    echo "ERROR: systemd units were installed:" >&2
    find "$pkgdir/usr/lib/systemd" -type f >&2
    exit 1
  fi
}

The .install file:
bash

post_install() {
  mkdir -p /var/log
  if ! getent passwd cutefish-greeter >/dev/null; then
    useradd --system --user-group \
      --home-dir /var/lib/cutefish-greeter \
      --create-home \
      --shell /usr/bin/nologin \
      cutefish-greeter
  fi
  echo "To switch from SDDM to cutefish-dm, from a TTY:"
  echo "  sudo dinitctl stop sddm"
  echo "  sudo dinitctl start cutefish-dm"
  echo "Log in at the cutefish-dm greeter. If it works:"
  echo "  sudo dinitctl disable sddm"
  echo "  sudo dinitctl enable cutefish-dm"
}

Note: the install -Dm644 /dev/stdin pattern with a heredoc is fragile in makepkg. A cleaner form is to write the PAM files as source=() entries in the PKGBUILD directory, or to use a prepare() edit on the upstream data/*.pam files. The PKGBUILD above is a sketch; the actual packaging would write the PAM files from the package directory, not from /dev/stdin.

The session-script fix belongs in the cutefish-core PKGBUILD's prepare(), not in cutefish-dm:
bash

# in cutefish-core/PKGBUILD, prepare()
# (after the existing cd "$_repo")
sed -i 's|^export WAYLAND_DISPLAY=cutefish-0$|export WAYLAND_DISPLAY="cutefish-${XDG_SESSION_ID:-0}"|' \
  session/cutefish-wayland-session
The one-paragraph summary for the next reset

After a VM reset, the port's packages may be present (if the snapshot includes them), but the cutefish-dm baseline is not: the binary, the greeter user, the PAM files, the dinit service, and the session-script socket fix all have to be recreated. The five steps above are the rebuild, and the Step 6 checks confirm it. The test is the password login at the cutefish-dm greeter from a TTY, with SDDM stopped. The socket fix makes two sessions for the same user coexist; without it, the second session fails on the cutefish-0 lock. The long-term fix is the PKGBUILD, which makes the baseline part of the pacman state and survives the reset.

---

## Verified: two sessions for the same user coexist

The `cutefish-core` `prepare()` makes `WAYLAND_DISPLAY` session-unique
(`export WAYLAND_DISPLAY="cutefish-${XDG_SESSION_ID:-0}"`). With that fix,
two Cutefish sessions for `kev` ran at the same time with separate sockets:

    /usr/bin/cutefish-compositor --socket cutefish-1 ...   (SDDM session, tty8)
    /usr/bin/cutefish-compositor --socket cutefish-7 ...   (cutefish-dm session, tty2)

    /run/user/1000/cutefish-1       /run/user/1000/cutefish-7
    /run/user/1000/cutefish-1.lock  /run/user/1000/cutefish-7.lock
    /run/user/1000/cutefish-1-shell.control  /run/user/1000/cutefish-7-shell.control

Both sessions were `active` in `loginctl`, with different session IDs (1 and 7)
and different socket names. Before the fix, both wanted `cutefish-0`, and the
second one failed with `unable to lock lockfile /run/user/1000/cutefish-0.lock`.

The `cutefish-dm` session's `loginctl session-status` shows `Service: cutefish-dm`,
`Desktop: Cutefish`, `Leader: <cutefish-dm-helper>`, `State: active`.

---

## Package updates and the cutefish-core fix

The `cutefish-core` package in this repo carries the session-unique
`WAYLAND_DISPLAY` fix in its `prepare()`:

    export WAYLAND_DISPLAY="cutefish-${XDG_SESSION_ID:-0}"

The installed script is `/usr/bin/cutefish-wayland-session`. A `cutefish-core`
rebuild or reinstall overwrites it. After a `cutefish-core` update or reinstall,
check line 14:

    grep -n 'WAYLAND_DISPLAY' /usr/bin/cutefish-wayland-session

If it shows `cutefish-0`, the fix is gone; rebuild `cutefish-core` from this
repo to restore it. The Artix repositories do not carry `cutefish-core`, so a
`pacman -Syyu` does not touch it; the fix is only lost if the package is
rebuilt from a source without the `prepare()` edit.
