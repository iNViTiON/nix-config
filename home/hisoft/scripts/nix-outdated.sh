# Running processes whose program is an older build than the current system has, e.g.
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
# /nix/store/<hash>-helium-0.22.5.1 -> helium-0.22.5.1, and without the version -> helium
sed -E 's|^/nix/store/[a-z0-9]{32}-||' "$tmp/current" | sort -u > "$tmp/names"
sed -E 's/-[0-9][^-]*(-[a-z]+)?$//' "$tmp/names" | sort -u > "$tmp/pnames"

denied=0
for d in /proc/[0-9]*; do
  pid=${d#/proc/}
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
  if grep -qxF "$name" "$tmp/names"; then
    # Same name and version, another hash: rebuilt against updated libraries.
    printf 'REBUILT\t%s\t%s\t%s\t\n' "$pid" "$comm" "$name"
  elif grep -qxF "$pname" "$tmp/pnames"; then
    # The system's versions of this package; prefer one with the same major version
    # (kwallet 5 and 6 are both installed).
    mapfile -t vers < <(grep -E "^${pname//./\\.}-[0-9]" "$tmp/names" | sed "s/^${pname//./\\.}-//")
    new=""
    for v in "${vers[@]}"; do
      if [[ ${v%%.*} == "${ver%%.*}" ]]; then new=$v; break; fi
    done
    if [[ -z $new ]]; then new=${vers[0]:-?}; fi
    newest=$(printf '%s\n%s\n' "$ver" "$new" | sort -V | tail -n 1)
    status=OUTDATED
    if [[ $newest == "$ver" ]]; then status=OTHER; fi
    printf '%s\t%s\t%s\t%s\t-> %s\n' "$status" "$pid" "$comm" "$name" "$pname-$new"
  else
    printf 'OTHER\t%s\t%s\t%s\t\n' "$pid" "$comm" "$name"
  fi
done > "$tmp/out"

if [[ -s $tmp/out ]]; then
  # One line per package, with its process IDs.
  awk -F'\t' '{ k = $1 "\t" $4 "\t" $5; p[k] = p[k] (p[k] ? "," : "") $2; c[k] = $3 }
    END { for (k in p) { split(k, a, "\t"); printf "%-9s %-40s %-30s [%s: %s]\n", a[1], a[2], a[3], c[k], p[k] } }' \
    "$tmp/out" | sort
  echo
  echo "OUTDATED: an older version than the current system has. REBUILT: same version,"
  echo "rebuilt against new libraries. OTHER: not from this system (dev shell, venv, nix run)."
else
  echo "Every readable process runs the current system's build."
fi
if ((denied > 0)); then
  echo "$denied processes not readable (root's, other users'): run with sudo to include them."
fi

booted=$(readlink -f /run/booted-system/kernel)
current=$(readlink -f /run/current-system/kernel)
if [[ $booted != "$current" ]]; then
  echo "Kernel: running ${booted#/nix/store/*-}, the current system has ${current#/nix/store/*-}. Reboot for it."
fi
