#!/bin/bash

: <<'END_COMMENT'
This script synchronizes solution files from a source directory to a destination directory.
It interactively copies new or updated files, allowing you to view differences and confirm overwrites.
Useful for backup scripts or other files between locations.

Usage:
  ./backup-solutions.sh [SOURCE_DIR] [DEST_DIR]
If no arguments are provided, defaults are used.
END_COMMENT

# Default values
DEFAULT_SOURCE="$HOME/.local/share/scripts"
DEFAULT_DEST="/home/local/workstation/scripts"

# Use arguments if provided, else defaults
SOURCE="${1:-$DEFAULT_SOURCE}"
DEST="${2:-$DEFAULT_DEST}"

echo "Using SOURCE: $SOURCE"
echo "Using DEST:   $DEST"

# Find files only in source (not in dest)
new_files=$(comm -23 \
  <(find "$SOURCE" -type f | sed "s|^$SOURCE/||" | sort) \
  <(find "$DEST" -type f | sed "s|^$DEST/||" | sort))

if [ -z "$new_files" ]; then
  echo "No new files to copy."
  exit 0
fi

echo "The following new files will be copied from source to destination:"
echo "$new_files"
echo
read -p "Proceed? [y/N]: " confirm

if [[ ! "$confirm" =~ ^[Yy]$ ]]; then
  echo "Aborted."
  exit 1
fi

echo "Copying new files from source to destination..."
find "$SOURCE" -type f | while read -r srcfile; do
  # Get the relative path of the file
  relpath="${srcfile#$SOURCE/}"
  destfile="$DEST/$relpath"

  if [ ! -e "$destfile" ]; then
    echo "File '$relpath' does not exist in DEST."

    # Because when using a pipeline (like `find ... | while read ...`), the
    # `while` loop runs in a **subshell** and its stdin is connected to the
    # output of the previous command (the pipe), **not** your terminal.
    #
    # The `read` command inside the loop is reading from the **pipe** (which is
    # empty after `find` is done), **not** from the keyboard.  That's why
    # there's no prompt when not using `/dev/tty`, or it doesn't wait for any
    # input.
    #
    # That's why redirecting `read` to read from `/dev/tty`, which is the terminal.

    # PROMPT LOOP WITH VIEW OPTION
    while true; do
      read -p "Copy it from SOURCE to DEST? [y/N/v]: " confirm < /dev/tty
      case "$confirm" in
        [Yy])
          mkdir -p "$(dirname "$destfile")"
          cp "$srcfile" "$destfile"
          echo "Copied: $relpath"
          break
          ;;
        [Vv])
          echo "----- $relpath -----"
          if command -v less >/dev/null 2>&1; then
            less "$srcfile"
          else
            cat "$srcfile"
          fi
          ;;
        ""|[Nn])
          echo "Skipped: $relpath"
          break
          ;;
        *)
          echo "Please enter y (yes), n (no), or v (view)."
          ;;
      esac
    done
    # END PROMPT LOOP
  else
    # File exists, compare content
    # Use diff -q for silent comparison.
    if ! diff -q "$srcfile" "$destfile" >/dev/null; then
    # # Use sha256sum for hash-based comparison.
    # srcsum=$(sha256sum "$srcfile" | awk '{print $1}')
    # destsum=$(sha256sum "$destfile" | awk '{print $1}')
    # if [ "$srcsum" != "$destsum" ]; then
      echo "File '$relpath' differs between SOURCE and DEST."
      read -p "Show diff? [y/N]: " showdiff < /dev/tty
      if [[ "$showdiff" =~ ^[Yy]$ ]]; then
        vimdiff "$srcfile" "$destfile"
        # vim -d "$srcfile" "$destfile"
      fi
      read -p "Overwrite DEST with SOURCE version? [y/N]: " overwrite < /dev/tty
      if [[ "$overwrite" =~ ^[Yy]$ ]]; then
        cp "$srcfile" "$destfile"
        echo "Overwritten: $relpath"
      else
        echo "Skipped: $relpath"
      fi
    fi
    # If files are the same, do nothing
  fi
done

echo "Done."
