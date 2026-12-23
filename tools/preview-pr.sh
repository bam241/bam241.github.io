#!/usr/bin/env bash
#
# Preview a pull request locally.
#
# Checks the PR out into its own folder (.pr-preview/pr-<N>, a git worktree),
# so your current checkout and uncommitted work are never touched. It then
# installs everything the site needs (Ruby version, Bundler, gems, npm
# packages) and runs `make serve` on it.
#
# Usage:
#   tools/preview-pr.sh <PR number | branch name> [options]
#   make preview PR=<N>
#
# Options:
#   -p, --port <PORT>   Serve on another port (default 4000)
#   -b, --build         Rebuild the JS bundles (npm + rake) before serving
#   -n, --no-serve      Install dependencies only, do not start the server
#   -c, --clean         Remove all preview folders and exit
#   -h, --help          Show this help

set -euo pipefail

# ---------- helpers ---------------------------------------------------------

bold() { printf '\033[1m%s\033[0m\n' "$*"; }
info() { printf '\033[34m==>\033[0m %s\n' "$*"; }
warn() { printf '\033[33m!!\033[0m %s\n' "$*" >&2; }
die()  { printf '\033[31mxx\033[0m %s\n' "$*" >&2; exit 1; }

usage() { sed -n '3,19p' "$0" | sed 's/^# \{0,1\}//'; }

need() {
  command -v "$1" >/dev/null 2>&1 || die "$1 is not installed. $2"
}

# ---------- arguments -------------------------------------------------------

TARGET=""
PORT=4000
BUILD=false
SERVE=true
CLEAN=false

while (($#)); do
  case "$1" in
    -p|--port)     PORT="${2:?--port needs a value}"; shift 2 ;;
    -b|--build)    BUILD=true; shift ;;
    -n|--no-serve) SERVE=false; shift ;;
    -c|--clean)    CLEAN=true; shift ;;
    -h|--help)     usage; exit 0 ;;
    -*)            usage; die "Unknown option: $1" ;;
    *)             [[ -z "$TARGET" ]] || die "Only one PR or branch at a time."
                   TARGET="$1"; shift ;;
  esac
done

need git "Install Xcode command line tools: xcode-select --install"

REPO_ROOT="$(git -C "$(dirname "$0")" rev-parse --show-toplevel)"
# When run from inside a preview worktree, use the main checkout as the root.
REPO_ROOT="$(dirname "$(git -C "$REPO_ROOT" rev-parse --path-format=absolute --git-common-dir)")"
PREVIEW_DIR="$REPO_ROOT/.pr-preview"
cd "$REPO_ROOT"

if $CLEAN; then
  info "Removing preview folders"
  for wt in "$PREVIEW_DIR"/*; do
    [[ -d "$wt" ]] && git worktree remove --force "$wt"
  done
  git worktree prune
  rm -rf "$PREVIEW_DIR"
  info "Done"
  exit 0
fi

[[ -n "$TARGET" ]] || { usage; die "Give a PR number or a branch name."; }

# ---------- fetch the PR into its own worktree ------------------------------

if [[ "$TARGET" =~ ^[0-9]+$ ]]; then
  REF="pull/$TARGET/head"
  NAME="pr-$TARGET"
else
  REF="$TARGET"
  NAME="branch-${TARGET//\//-}"
fi
WT="$PREVIEW_DIR/$NAME"

info "Fetching $REF from origin"
git fetch --quiet origin "$REF" || die "Could not fetch '$REF'. Does it exist on GitHub?"
SHA="$(git rev-parse FETCH_HEAD)"

mkdir -p "$PREVIEW_DIR"
if [[ -d "$WT" ]]; then
  info "Updating $NAME to ${SHA:0:8}"
  git -C "$WT" reset --quiet --hard "$SHA"
  git -C "$WT" clean --quiet -fd -e node_modules -e .jekyll-cache
else
  info "Creating preview folder for $NAME at ${SHA:0:8}"
  git worktree add --quiet --detach "$WT" "$SHA"
fi
cd "$WT"
bold "$(git log -1 --format='%h %s')"

# ---------- Ruby ------------------------------------------------------------

RUBY_WANTED="$(tr -d '[:space:]' < .ruby-version 2>/dev/null || true)"

if command -v rbenv >/dev/null 2>&1; then
  RBENV_ROOT_DIR="$(rbenv root)"
  export PATH="$RBENV_ROOT_DIR/shims:$PATH"
  if [[ -n "$RUBY_WANTED" ]]; then
    info "Making sure Ruby $RUBY_WANTED is installed (rbenv)"
    rbenv install --skip-existing "$RUBY_WANTED"
    export RBENV_VERSION="$RUBY_WANTED"
  fi
else
  warn "rbenv not found; using the Ruby on your PATH."
  warn "Recommended: brew install rbenv ruby-build"
fi

need ruby "Install it with: brew install rbenv ruby-build && rbenv install $RUBY_WANTED"
RUBY_HAVE="$(ruby -e 'print RUBY_VERSION')"
GEMFILE_RUBY="$(sed -n "s/^ruby ['\"]\([^'\"]*\)['\"].*/\1/p" Gemfile)"
if [[ -n "$GEMFILE_RUBY" && "$RUBY_HAVE" != "$GEMFILE_RUBY" ]]; then
  die "Gemfile needs Ruby $GEMFILE_RUBY but you have $RUBY_HAVE. Install rbenv (brew install rbenv ruby-build) and re-run."
fi
info "Ruby $RUBY_HAVE"

# ---------- gems ------------------------------------------------------------

if ! gem list -i bundler >/dev/null 2>&1; then
  info "Installing Bundler"
  gem install --no-document bundler
fi

# Gems are shared by all previews and the main checkout (vendor/bundle).
export BUNDLE_PATH="$REPO_ROOT/vendor/bundle"
export BUNDLE_GEMFILE="$WT/Gemfile"
if bundle check >/dev/null 2>&1; then
  info "Gems already installed"
else
  info "Installing gems into vendor/bundle"
  bundle install --jobs 4
fi

# ---------- npm packages ----------------------------------------------------

if [[ -f package.json ]]; then
  if command -v npm >/dev/null 2>&1; then
    LOCK_HASH="$(git hash-object package-lock.json 2>/dev/null || echo none)"
    STAMP="node_modules/.preview-lock-hash"
    if [[ -f "$STAMP" && "$(cat "$STAMP")" == "$LOCK_HASH" ]]; then
      info "npm packages already installed"
    else
      info "Installing npm packages"
      if [[ -f package-lock.json ]]; then npm ci --no-audit --no-fund; else npm install --no-audit --no-fund; fi
      echo "$LOCK_HASH" > "$STAMP"
    fi
  elif $BUILD; then
    die "npm is needed for --build. Install it with: brew install node"
  else
    warn "npm not found: skipping npm packages (only needed to rebuild JS)."
  fi
fi

# ---------- optional JS rebuild ---------------------------------------------

if $BUILD; then
  info "Rebuilding JS bundles"
  npm run build
  bundle exec rake js:build
fi

# ---------- serve -----------------------------------------------------------

if ! $SERVE; then
  info "Dependencies ready in $WT"
  exit 0
fi

if command -v lsof >/dev/null 2>&1 && lsof -iTCP:"$PORT" -sTCP:LISTEN >/dev/null 2>&1; then
  die "Port $PORT is busy (another make serve?). Use --port 4001."
fi

LR_PORT=$((35729 + PORT - 4000))
echo
bold "Previewing $NAME at http://127.0.0.1:$PORT  (Ctrl-C to stop)"
echo
exec make serve \
  LOCAL_URL="http://127.0.0.1:$PORT" \
  JEKYLL="bundle exec jekyll" \
  JEKYLL_FLAGS="--livereload --livereload-port $LR_PORT --port $PORT --drafts --trace"
