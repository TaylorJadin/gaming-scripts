#!/usr/bin/env bash
unraid_games=/mnt/unraid/games

# Check if $unraid_games mountpoint is working
if [ ! -d "$unraid_games" ] || [ ! -d "$unraid_games/romimport" ] || [ ! -d "$unraid_games/roms" ] || [ ! -d "$unraid_games/saves" ]; then
  echo "Error: unraid-games mountpoint is not available."
  echo "Please check your mounts and try again."
  exit 1
fi

# Check if we are really on the Allium SD card
if [ ! -d "./.allium" ] || [ ! -d "./RetroArch" ] || [ ! -d "./Roms" ] || [ ! -d "./Saves" ]; then
  echo "Error: This script must be run from the root of the Allium SD card."
  echo "Please mount the Allium SD card and try again."
  exit 1
fi

# Use igir from PATH, or the copy install-igir.sh puts next to this script
export PATH="$PATH:$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

saves() {
  echo ""
  echo "--> Backing up saves"
  # On a fresh card there are no saves yet, and --delete would wipe the existing backup
  if [ -z "$(find ./Saves/CurrentProfile/saves ./Saves/CurrentProfile/states -type f -print -quit 2>/dev/null)" ]; then
    echo "No saves on this card yet, skipping."
    return
  fi
  # Separate from saves/miyoo_mini_plus, which holds the old pre-Allium saves
  # FAT32 only stores times to 2 seconds, hence --modify-window
  rsync -rLi --times --modify-window=2 --update --delete ./Saves/ $unraid_games/saves/miyoo_allium/
}

bios() {
  echo ""
  echo "--> Copying bios files to Miyoo Mini Plus"
  # No --delete, since some cores write their own files here
  rsync -rLi --times --modify-window=2 --update "$unraid_games/bios/" ./BIOS/
}

roms() {
  echo ""
  echo "--> Copying roms to Miyoo Mini Plus"
  if ! command -v igir >/dev/null; then
    echo "Error: igir not found. Run install-igir.sh first."
    exit 1
  fi
  # Allium uses the same rom folder names as Onion.
  # The Jaguar (ROM) set is the same games as Jaguar (J64), so skip it.
  # Imgs folders hold box art, which clean would otherwise delete.
  # PS is left out of clean too, to keep any PS1 games that were added by hand.
  igir copy extract clean \
    --dat $unraid_games/romimport/dats/No-Intro*.zip \
    --dat "$unraid_games/romimport/dats/Redump/Sony - PlayStation - *.zip" \
    --dat-name-regex-exclude "/encrypted|source code|headerless|ByteSwapped|8-bit Family|MSX|Jaguar \(ROM\)/i" \
    --input $unraid_games/roms/No-Intro/ \
    --input "$unraid_games/roms/Redump/Sony - PlayStation/" \
    --input-checksum-max CRC32 \
    --output "./Roms/{onion}" \
    --clean-exclude "./Roms/**/Imgs/**" \
    --clean-exclude "./Roms/PS/**" \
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
  echo "Sync ROMs, bios files and saves between my Miyoo Mini Plus and my unraid shares."
  echo "Using no flags will first sync saves, then bios, then roms."
  echo
  echo "Syntax: miyooSync.sh [--roms | --bios | --saves | --help]"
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
