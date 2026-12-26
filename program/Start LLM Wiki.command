#!/bin/bash
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"

if [ ! -f "$SCRIPT_DIR/app/LLMWiki.ps1" ]; then
  echo ""
  echo "  LLM Wiki needs to be unzipped first."
  echo "  1. Close this window."
  echo "  2. Double-click the zip file to extract it."
  echo "  3. Open the new folder and double-click \"Start LLM Wiki.command\"."
  echo ""
  read -n 1 -s -r -p "Press any key to close..."
  exit 1
fi

/opt/homebrew/bin/pwsh -NoProfile -File "$SCRIPT_DIR/app/LLMWiki.ps1"
EXIT_CODE=$?
if [ $EXIT_CODE -ne 0 ]; then
  echo ""
  read -n 1 -s -r -p "Exited with code $EXIT_CODE. Press any key to close..."
fi
