#!/usr/bin/env bash
unraid_games=/mnt/unraid/games

# Check if $unraid_games mountpoint is working
if [ ! -d "$unraid_games" ] || [ ! -d "$unraid_games/romimport" ] || [ ! -d "$unraid_games/roms" ] || [ ! -d "$unraid_games/saves" ]; then
  echo "Error: unraid-games mountpoint is not available."
  echo "Please check your mounts and try again."
  exit 1
fi

# Check if we are really on the Pocket SD card
if [ ! -d "./Assets" ] || [ ! -d "./Cores" ] || [ ! -d "./Memories" ] || [ ! -d "./Saves" ]; then
  echo "Error: This script must be run from the root of the Pocket SD card."
  echo "Please mount the Pocket SD card and try again."
  exit 1
fi

# Use igir from PATH, or the copy install-igir.sh puts next to this script
export PATH="$PATH:$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

saves() {
  echo ""
  echo "--> Backing up saves"
  local dir
  for dir in Memories Saves; do
    # On a fresh card there is nothing yet, and --delete would wipe the existing backup
    if [ -z "$(find "./$dir" -type f -print -quit 2>/dev/null)" ]; then
      echo "No $dir on this card yet, skipping."
      continue
    fi
    # FAT only stores times to 2 seconds, hence --modify-window
    rsync -rLi --times --modify-window=2 --update --delete "./$dir/" "$unraid_games/saves/pocket/$dir/"
  done
}

roms() {
  echo ""
  echo "--> Copying roms to Pocket"
  if ! command -v igir >/dev/null; then
    echo "Error: igir not found. Run install-igir.sh first."
    exit 1
  fi
  # Roms go in letter folders, so files directly in common are bios files etc. that clean must keep.
  igir copy extract clean \
    --dat $unraid_games/romimport/dats/No-Intro*.zip \
    --dat-name-regex-exclude "/encrypted|source code|headerless|ByteSwapped|8-bit Family|MSX/i" \
    --input $unraid_games/roms/No-Intro/ \
    --input-checksum-max CRC32 \
    --output "./Assets/{pocket}/common/" \
    --dir-letter \
    --dir-letter-limit 1000 \
    --clean-exclude "./Assets/*/common/*.*" \
    --dat-threads 1 \
    --no-bios \
    --overwrite-invalid \
    --only-retail \
    --single \
    --prefer-language EN \
    --prefer-region USA,WORLD,EUR,JPN \
    --prefer-retail \
    --prefer-parent
}

usage() {
  # Display Help
  echo "Sync ROMs and saves from my Analogue Pocket with my unraid shares."
  echo "Using no flags will first sync saves, then roms."
  echo
  echo "Syntax: pocketSync.sh [--roms | --saves | --help]"
  echo
}

### Main ###
if [ "$1" = "" ]; then
  saves
  roms
else
  while [ "$1" != "" ]; do
    case $1 in
      -r | --roms ) roms ;;
      -s | --saves) saves ;;
      -h | --help ) usage
                    exit
                    ;;
      * )           usage
                    exit 1
    esac
    shift
  done
fi
