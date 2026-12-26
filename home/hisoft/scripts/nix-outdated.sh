# Running processes whose program is a build from before the last switch, e.g.
# Helium still running the version from before the last `just switch`. Restart (or log
# out, or reboot) to pick up the new one. Run with sudo to include root's and other
# users' processes (system services).
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

user=${SUDO_USER:-$USER}
home=$(getent passwd "$user" | cut -d: -f6)

# Everything the current system and this user's profiles can run.
roots=(/run/current-system)
for p in "/etc/profiles/per-user/$user" "$home/.nix-profile" "$home/.local/state/nix/profiles/home-manager"; do
  if [[ -e $p ]]; then roots+=("$p"); fi
done
nix-store -qR "${roots[@]}" | sort -u > "$tmp/current"
# /nix/store/<hash>-helium-0.22.5.1 -> helium-0.22.5.1
sed -E 's|^/nix/store/[a-z0-9]{32}-||' "$tmp/current" | sort -u > "$tmp/names"

# What earlier generations (and the booted system) had: a running program found only here
# was left behind by a switch. One found in neither came from elsewhere (a dev shell, a
# venv, nix run), and is only listed, not called outdated.
old=(/run/booted-system /nix/var/nix/profiles/system-*-link)
for p in "$home"/.local/state/nix/profiles/home-manager-*-link; do
  if [[ -e $p ]]; then old+=("$p"); fi
done
nix-store -qR "${old[@]}" 2>/dev/null | sort -u > "$tmp/old" || true

denied=0
for d in /proc/[0-9]*; do
  pid=${d#/proc/}
  # Kernel threads and zombies have no program file, so no exe link even for root: skip
  # them, or they would be counted as unreadable below. In /proc/PID/stat the fields after
  # the name's closing ")" start with the state (Z = zombie); the 7th is the flags, where
  # 0x00200000 is PF_KTHREAD.
  stat=$(cat "$d/stat" 2>/dev/null) || continue
  read -r -a st <<< "${stat##*) }"
  if [[ ${st[0]} == Z ]] || ((st[6] & 0x00200000)); then continue; fi
  if ! exe=$(readlink "$d/exe" 2>/dev/null); then
    if [[ -e $d ]]; then denied=$((denied + 1)); fi
    continue
  fi
  # For an interpreter (bash, python, ...) the script in its arguments is the program.
  cand=$exe
  arg=$(tr '\0' '\n' < "$d/cmdline" 2>/dev/null | grep -m1 -oE '^/nix/store/[a-z0-9]{32}-[^/]+' || true)
  case $exe in
    */bin/bash | */bin/sh | */bin/python3* | */bin/.python3* | */bin/perl | */bin/node)
      if [[ -n $arg ]]; then cand=$arg; fi ;;
  esac
  [[ $cand == /nix/store/* ]] || continue
  path=$(grep -oE '^/nix/store/[a-z0-9]{32}-[^/]+' <<< "${cand% (deleted)}") || continue
  if grep -qxF "$path" "$tmp/current"; then continue; fi
  name=${path#/nix/store/*-}
  pname=$(sed -E 's/-[0-9][^-]*(-[a-z]+)?$//' <<< "$name")
  ver=${name#"$pname"-}
  comm=$(cat "$d/comm" 2>/dev/null || echo '?')
  if ! grep -qxF "$path" "$tmp/old"; then
    printf 'OTHER\t%s\t%s\t%s\t\n' "$pid" "$comm" "$name"
  elif grep -qxF "$name" "$tmp/names"; then
    # Same name and version, another hash: rebuilt against updated libraries.
    printf 'REBUILT\t%s\t%s\t%s\t\n' "$pid" "$comm" "$name"
  else
    # The current system's versions of this package; prefer one with the same major
    # version (kwallet 5 and 6 are both installed).
    mapfile -t vers < <(grep -E "^${pname//./\\.}-[0-9]" "$tmp/names" | sed "s/^${pname//./\\.}-//")
    new=""
    for v in "${vers[@]}"; do
      if [[ ${v%%.*} == "${ver%%.*}" ]]; then new=$v; break; fi
    done
    if [[ -z $new ]]; then new=${vers[0]:-}; fi
    if [[ -n $new ]]; then to="-> $pname-$new"; else to="(no longer in the system)"; fi
    printf 'OUTDATED\t%s\t%s\t%s\t%s\n' "$pid" "$comm" "$name" "$to"
  fi
done > "$tmp/out"

if [[ -s $tmp/out ]]; then
  # One line per package, with its process IDs.
  awk -F'\t' '{ k = $1 "\t" $4 "\t" $5; p[k] = p[k] (p[k] ? "," : "") $2; c[k] = $3 }
    END { for (k in p) { split(k, a, "\t"); printf "%-9s %-40s %-30s [%s: %s]\n", a[1], a[2], a[3], c[k], p[k] } }' \
    "$tmp/out" | sort
  echo
  echo "OUTDATED: from before a switch, the system now has another version. REBUILT: same"
  echo "version, rebuilt against new libraries. OTHER: never part of this system (a dev shell,"
  echo "a venv, nix run): updated by updating whatever started it."
else
  echo "Every readable process runs the current system's build."
fi
if ((denied > 0)); then
  if ((EUID == 0)); then
    echo "$denied processes not readable."
  else
    echo "$denied processes not readable (root's, other users'): run with sudo to include them."
  fi
fi

booted=$(readlink -f /run/booted-system/kernel)
current=$(readlink -f /run/current-system/kernel)
if [[ $booted != "$current" ]]; then
  echo "Kernel: running ${booted#/nix/store/*-}, the current system has ${current#/nix/store/*-}. Reboot for it."
fi
