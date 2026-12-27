#!/usr/bin/env bash
unraid_games=/mnt/unraid/games

# Check if $unraid_games mountpoint is working
if [ ! -d "$unraid_games" ] || [ ! -d "$unraid_games/romimport" ] || [ ! -d "$unraid_games/roms" ] || [ ! -d "$unraid_games/saves" ]; then
  echo "Error: unraid-games mountpoint is not available."
  echo "Please check your mounts and try again."
  exit 1
fi

# Check if we are really on the ArmadaOS SD card (a Steam library plus roms and bios)
if [ ! -d "./steamapps" ] || [ ! -d "./roms" ] || [ ! -d "./bios" ]; then
  echo "Error: This script must be run from the root of the ArmadaOS SD card."
  echo "Please mount the ArmadaOS SD card and try again."
  exit 1
fi

# Use igir from PATH, or the copy install-igir.sh puts next to this script
export PATH="$PATH:$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

saves() {
  echo ""
  echo "--> Backing up saves"
  # Steam RetroArch keeps saves in its install folder, and Steam Cloud only syncs them from there.
  # They are only on this card if RetroArch is installed to the card's Steam library.
  local retroarch=./steamapps/common/RetroArch
  local dir
  for dir in saves states; do
    # On a fresh install there is nothing yet, and --delete would wipe the existing backup
    if [ -z "$(find "$retroarch/$dir" -type f -print -quit 2>/dev/null)" ]; then
      echo "No $dir on this card, skipping."
      continue
    fi
    mkdir -p "$unraid_games/saves/armada_retroarch/$dir"
    rsync -rLi --times --update --delete "$retroarch/$dir/" "$unraid_games/saves/armada_retroarch/$dir/"
  done
}

bios() {
  echo ""
  echo "--> Copying bios files to SD card"
  # No --delete, since some cores write their own files here
  rsync -rLi --times --update "$unraid_games/bios/" ./bios/
}

roms() {
  echo ""
  echo "--> Copying roms to SD card"
  if ! command -v igir >/dev/null; then
    echo "Error: igir not found. Run install-igir.sh first."
    exit 1
  fi
  # {retrodeck} gives ES-DE folder names, in case ES-DE gets used on ArmadaOS later.
  # The Jaguar (ROM) set is the same games as Jaguar (J64), so skip it.
  # No-Intro and Redump have to be one igir run, or clean would delete the other's roms.
  igir copy extract clean \
    --dat $unraid_games/romimport/dats/No-Intro*.zip \
    --dat "$unraid_games/romimport/dats/Redump/Sony - PlayStation - *.zip" \
    --dat-name-regex-exclude "/encrypted|source code|headerless|ByteSwapped|8-bit Family|MSX|Jaguar \(ROM\)/i" \
    --input $unraid_games/roms/No-Intro/ \
    --input "$unraid_games/roms/Redump/Sony - PlayStation/" \
    --input-checksum-max CRC32 \
    --output "./roms/{retrodeck}" \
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
  echo "Sync ROMs, bios files and saves between my ArmadaOS SD card and my unraid shares."
  echo "Using no flags will first sync saves, then bios, then roms."
  echo
  echo "Syntax: armadaSync.sh [--roms | --bios | --saves | --help]"
  echo
}

### Main ###
if [ "$1" = "" ]; then
  saves
  bios
  roms
else
  while [ "$1" != "" ]; do
    case $1 in
      -r | --roms ) roms ;;
      -b | --bios ) bios ;;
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
