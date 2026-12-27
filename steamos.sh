#!/usr/bin/env bash
unraid_games=/mnt/unraid/games

# Check if $unraid_games mountpoint is working
if [ ! -d "$unraid_games" ] || [ ! -d "$unraid_games/romimport" ] || [ ! -d "$unraid_games/roms" ] || [ ! -d "$unraid_games/saves" ]; then
  echo "Error: unraid-games mountpoint is not available."
  echo "Please check your mounts and try again."
  exit 1
fi

# Everything lives in the Steam version of RetroArch's install folder
retroarch=./steamapps/common/RetroArch

# Check if we are really on a SteamOS style SD card with RetroArch installed to it
if [ ! -d "$retroarch" ]; then
  echo "Error: This script must be run from the root of a SteamOS style SD card."
  echo "Please check that RetroArch is installed from Steam to the card and try again."
  exit 1
fi

# Use igir from PATH, or the copy install-igir.sh puts next to this script
export PATH="$PATH:$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

saves() {
  echo ""
  echo "--> Backing up saves"
  # Each card gets its own backup folder, or --delete would let one device wipe another's saves.
  # Steam gives every library a unique contentid, and a label that is easier to recognise.
  local id label backup dir
  id=$(grep '"contentid"' ./libraryfolder.vdf 2>/dev/null | cut -d'"' -f4)
  label=$(grep '"label"' ./libraryfolder.vdf 2>/dev/null | cut -d'"' -f4 | tr '/ ' '__')
  if [ -z "$id" ]; then
    echo "Error: no Steam library id in libraryfolder.vdf, skipping saves."
    return 1
  fi
  backup="$unraid_games/saves/steamos/${label:-card}-$id"
  for dir in saves states; do
    # On a fresh install there is nothing yet, and --delete would wipe the existing backup.
    # Steam Cloud puts a steam_autocloud.vdf marker in these folders, which is not a save.
    if [ -z "$(find "$retroarch/$dir" -type f ! -name steam_autocloud.vdf -print -quit 2>/dev/null)" ]; then
      echo "No $dir on this card, skipping."
      continue
    fi
    mkdir -p "$backup/$dir"
    rsync -rLi --times --update --delete --exclude steam_autocloud.vdf "$retroarch/$dir/" "$backup/$dir/"
  done
}

bios() {
  echo ""
  echo "--> Copying bios files to RetroArch's system folder"
  # No --delete, since Steam and some cores put their own files here
  rsync -rLi --times --update "$unraid_games/bios/" "$retroarch/system/"
}

roms() {
  echo ""
  echo "--> Copying roms to RetroArch's roms folder"
  if ! command -v igir >/dev/null; then
    echo "Error: igir not found. Run install-igir.sh first."
    exit 1
  fi
  # {retrodeck} gives ES-DE folder names, in case ES-DE gets used later.
  # The Jaguar (ROM) set is the same games as Jaguar (J64), so skip it.
  # clean deletes unknown files, but only inside the system folders igir writes roms to.
  igir copy extract clean \
    --dat $unraid_games/romimport/dats/No-Intro*.zip \
    --dat "$unraid_games/romimport/dats/Redump/Sony - PlayStation - *.zip" \
    --dat-name-regex-exclude "/encrypted|source code|headerless|ByteSwapped|8-bit Family|MSX|Jaguar \(ROM\)/i" \
    --input $unraid_games/roms/No-Intro/ \
    --input "$unraid_games/roms/Redump/Sony - PlayStation/" \
    --input-checksum-max CRC32 \
    --output "$retroarch/roms/{retrodeck}" \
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
  echo "Sync ROMs, bios files and saves between my SteamOS style SD cards and my unraid shares."
  echo "Everything goes in the install folder of the Steam version of RetroArch on the card."
  echo "Using no flags will first sync saves, then bios, then roms."
  echo
  echo "Syntax: steamos.sh [--roms | --bios | --saves | --help]"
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
