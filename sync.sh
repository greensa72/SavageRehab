#!/bin/bash

# Check that a folder path was provided
if [ -z "$1" ]; then
  echo "Usage: ./sync.sh /path/to/downloaded-folder"
  exit 1
fi

# Verify the folder exists
if [ ! -d "$1" ]; then
  echo "Error: Folder '$1' does not exist."
  exit 1
fi

# Ensure trailing slash so rsync copies the folder's contents
SOURCE_DIR="${1%/}/"

# Mirror downloaded files into the repo without touching .git or sync.sh
rsync -av --delete --exclude='.git' --exclude='.DS_Store' --exclude='sync.sh' "$SOURCE_DIR" ./

# Stage, commit (only if there are changes), and push to GitHub
git add -A
if ! git diff --cached --quiet; then
  git commit -m "Update site files ($(date '+%Y-%m-%d %H:%M'))"
  git push
  echo "✅ GitHub updated!"
else
  echo "No changes detected."
fi
