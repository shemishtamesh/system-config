set -euo pipefail

pane="$1"
directory=/tmp/pasted-images
capture=(wl-paste --no-newline --type image/png)
if [ "$(uname -s)" = Darwin ]; then
  directory=/private/tmp/pasted-images
  capture=(pngpaste -)
fi
image=
buffer=

cleanup() {
  if [ -n "$buffer" ]; then
    tmux delete-buffer -b "$buffer" 2>/dev/null || true
  fi
  if [ -n "$image" ]; then
    rm -f -- "$image"
  fi
}
trap cleanup EXIT

fail() {
  tmux display-message -t "$pane" "Image paste failed: $1"
  exit 1
}

umask 077
mkdir -p -- "$directory" || fail 'cannot create image directory'
if [ -L "$directory" ] || [ ! -O "$directory" ] || [ ! -d "$directory" ]; then
  fail 'image directory must be an owned directory, not a symlink'
fi
chmod 700 -- "$directory"
image=$(mktemp "$directory/image-XXXXXXXXXX.png")
if ! timeout 10s "${capture[@]}" > "$image"; then
  fail 'clipboard image is unavailable, or clipboard read failed'
fi
[ -s "$image" ] || fail 'clipboard image is empty'

buffer="pasted-image-$(basename "$image")"
printf '%s ' "$image" | tmux load-buffer -b "$buffer" -
tmux paste-buffer -d -p -b "$buffer" -t "$pane"
buffer=
image=
