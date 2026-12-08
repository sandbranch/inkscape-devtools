#!/bin/sh
# Builds release files of the sandbranch Inkscape extensions, checks them
# in a throwaway home, and (separately) makes DRAFT GitHub releases. The
# same rules as gimp-devtools/release.sh, for extensions in Python:
#
#   release.sh build [repo...]   pack and check; files in dist/<repo>/
#   release.sh draft repo...     tag and make a DRAFT release of dist/<repo>/
#   release.sh list              the repositories, their folders and version
#
# build, for each repository:
# 1. exports the committed HEAD (git archive: nothing uncommitted gets in);
# 2. packs <repo>-<version>.zip: one folder for Inkscape's user extensions
#    folder, with the files of the extension, INSTALL.txt and COPYING;
#    inkscape-gimp-link also gets <repo>-<version>-gimp.zip, its GIMP 3
#    plug-in folder;
# 3. checks the zip: unpacks it, exactly where a user would, into a
#    throwaway home and has the native Inkscape there run every
#    extension of the .inx files by its id on a small drawing; the GIMP
#    half is checked in a throwaway GIMP profile (gimp-console, with
#    gimp-devtools/gimp-run.sh) for its procedures in the PDB;
# 4. writes SHA256SUMS and RELEASE-NOTES.md.
#
# draft: an annotated tag v<version> on HEAD (which must be the commit
# that was built, and pushed), pushed, and a DRAFT release with the files
# and the notes. It never publishes, and stops if the release exists.
#
# The version is 0.1.0 unless the repository says otherwise (VERSION file).
#
# Copyright 2026 David
# SPDX-License-Identifier: GPL-3.0-or-later
set -u
here=$(cd "$(dirname "$0")" && pwd)
top=$(dirname "$here")
dist=$here/dist
gimp_devtools=${GIMP_PLUGIN_DEVTOOLS:-$top/gimp-devtools}
REPOS="inkscape-halftone inkscape-scalebar inkscape-gimp-link"
INK_REL=.config/inkscape/extensions
GIMP_REL=.config/GIMP/3.2/plug-ins

log () { echo "$*" >&2; }

# folder <repo>: the folder name in the extensions folder (as dev/install.sh)
folder () {
    case $1 in
        inkscape-halftone) echo halftone ;;
        inkscape-scalebar) echo scalebar ;;
        inkscape-gimp-link) echo edit-in-gimp ;;
    esac
}

# files <repo>: the extension's files in the repository (as dev/install.sh)
files () {
    case $1 in
        inkscape-halftone) echo halftone.inx halftone.py dither.py ;;
        inkscape-scalebar) echo scalebar.inx scalebar.py calibration.py panels.inx panels.py ;;
        inkscape-gimp-link) echo inkscape/edit_in_gimp.inx inkscape/edit_in_gimp.py ;;
    esac
}

# what <repo>: one line for the notes
what () {
    case $1 in
        inkscape-halftone) echo "Halftone and dither pictures in Inkscape: Extensions > Images > Halftone..." ;;
        inkscape-scalebar) echo "Calibrated scale bars and figure panels for microscope images: Extensions > Images > Scale Bar... and Figure Panels..." ;;
        inkscape-gimp-link) echo "Edit an image of a drawing in GIMP 3 and send it back, with its layers kept: Extensions > Images > Edit in GIMP, and in GIMP File > Inkscape Link > Send to Inkscape" ;;
    esac
}

# needs <repo>: what Inkscape needs besides itself
needs () {
    case $1 in
        inkscape-halftone|inkscape-scalebar) echo "Inkscape 1.4 and Python with numpy and Pillow (the Inkscape Flatpak has them)." ;;
        inkscape-gimp-link) echo "Inkscape 1.2 or later, and GIMP 3 with its Python support (the gimp package of Debian and Ubuntu has it)." ;;
    esac
}

version () {
    if [ -f "$1/VERSION" ]; then tr -d ' \n' < "$1/VERSION"; else echo 0.1.0; fi
}

install_text () {
    repo=$1 ver=$2 commit=$3 dir=$4
    cat <<EOF
$repo $ver

$(what "$repo")
Source: https://github.com/sandbranch/$repo
Packed from commit $commit (tag v$ver).

$(needs "$repo")

Install
-------

Unzip it into Inkscape's user extensions folder and restart Inkscape:

    mkdir -p ~/$INK_REL
    unzip $repo-$ver.zip -d ~/$INK_REL

so that you have ~/$INK_REL/$dir/. With the Inkscape Flatpak the folder is
~/.var/app/org.inkscape.Inkscape/config/inkscape/extensions. Edit >
Preferences > System > User extensions in Inkscape shows the folder it
reads (on Windows and macOS too; not tried there).

Uninstall by removing the folder $dir.

Licence: see COPYING next to this file.
EOF
}

gimp_install_text () {
    repo=$1 ver=$2 commit=$3
    cat <<EOF
$repo $ver: the GIMP half

The GIMP 3 plug-in of Inkscape GIMP Link (File > Inkscape Link > Send to
Inkscape). Source: https://github.com/sandbranch/$repo
Packed from commit $commit (tag v$ver).

A GIMP 3 plug-in in Python; nothing to build. GIMP needs its Python
support (the gimp package of Debian and Ubuntu has it).

Install
-------

Unpack the zip into GIMP's plug-in folder and restart GIMP:

    mkdir -p ~/$GIMP_REL
    unzip $repo-$ver-gimp.zip -d ~/$GIMP_REL

so that you have ~/$GIMP_REL/inkscape-link/inkscape-link.py (the zip
keeps it executable). Edit > Preferences > Folders > Plug-ins in GIMP
shows the folders it reads.

Uninstall by removing the folder inkscape-link.

Licence: see COPYING next to this file.
EOF
}

# check_one <repo> <ver> <work>: unpack where a user would, ask the apps
check_one () {
    repo=$1 ver=$2 work=$3
    vh=$work/check-home
    rm -rf "$vh"; mkdir -p "$vh/$INK_REL"
    (cd "$vh/$INK_REL" && unzip -q "$dist/$repo/$repo-$ver.zip") || return 1
    ok=0
    # run each extension by its id on a small drawing: Inkscape says
    # "could not find action" when the extension did not load (on the
    # command line --action-list shows no extensions at all)
    printf '<svg xmlns="http://www.w3.org/2000/svg" width="20" height="20"><rect width="10" height="10" fill="#888"/></svg>\n' > "$work/tiny.svg"
    for inx in "$vh/$INK_REL/$(folder "$repo")"/*.inx; do
        id=$(sed -n 's#.*<id>\(.*\)</id>.*#\1#p' "$inx" | head -1)
        HOME=$vh XDG_CONFIG_HOME=$vh/.config XDG_DATA_HOME=$vh/.local/share \
          XDG_CACHE_HOME=$vh/.cache timeout 120 inkscape "$work/tiny.svg" \
          --actions="$id;export-filename:$work/out.svg;export-do" > "$work/inkscape.log" 2>&1
        if grep -q "could not find action" "$work/inkscape.log"; then
            log "FAIL $repo: Inkscape did not load $id (log: $work/inkscape.log)"; ok=1
        elif grep -q "Traceback" "$work/inkscape.log"; then
            log "FAIL $repo: $id failed (log: $work/inkscape.log)"; ok=1
        else
            log "PASS $repo: Inkscape loads and runs $id"
        fi
    done
    if [ "$repo" = inkscape-gimp-link ]; then
        gh_=$work/gimp-home
        mkdir -p "$gh_/$GIMP_REL"
        (cd "$gh_/$GIMP_REL" && unzip -q "$dist/$repo/$repo-$ver-gimp.zip") || return 1
        if timeout 300 "$gimp_devtools/gimp-run.sh" --home="$gh_" -- \
             gimp-console-3.2 --no-interface --no-data --no-fonts \
             --batch-interpreter python-fu-eval \
             -b "from gi.repository import Gimp; print('PDB:', Gimp.get_pdb().procedure_exists('plug-in-inkscape-link-send'))" \
             --quit > "$work/gimp.log" 2>&1 && grep -q "PDB: True" "$work/gimp.log"; then
            log "PASS $repo: GIMP registers plug-in-inkscape-link-send"
        else
            log "FAIL $repo: GIMP did not register plug-in-inkscape-link-send (log: $work/gimp.log)"; ok=1
        fi
    fi
    return $ok
}

build_one () {
    repo=$1
    [ -d "$top/$repo/.git" ] || { log "$repo: no repository at $top/$repo"; return 1; }
    work=$(mktemp -d "${TMPDIR:-/tmp}/ink-release-$repo.XXXXXX") || return 1
    src=$work/src; mkdir -p "$src"
    commit=$(git -C "$top/$repo" rev-parse HEAD)
    git -C "$top/$repo" archive HEAD | tar -x -C "$src" || return 1
    ver=$(version "$src")
    [ -n "$(git -C "$top/$repo" status --porcelain --untracked-files=no)" ] &&
        log "$repo: note: uncommitted changes are not in the package (packed from HEAD)"
    out=$dist/$repo; rm -rf "$out"; mkdir -p "$out"
    dir=$(folder "$repo")
    pack=$work/pack/$dir; mkdir -p "$pack"
    for f in $(files "$repo"); do cp "$src/$f" "$pack/" || return 1; done
    cp "$src/COPYING" "$pack/"
    install_text "$repo" "$ver" "$commit" "$dir" > "$pack/INSTALL.txt"
    # a fixed time for every file, so the same commit gives the same zip
    find "$work/pack" -exec touch -d "@$(git -C "$top/$repo" log -1 --format=%ct)" {} +
    (cd "$work/pack" && zip -qrX "$out/$repo-$ver.zip" "$dir") || return 1
    if [ "$repo" = inkscape-gimp-link ]; then
        gp=$work/gpack/inkscape-link; mkdir -p "$gp"
        cp "$src/gimp/inkscape-link/"*.py "$gp/" && chmod 755 "$gp/inkscape-link.py"
        cp "$src/COPYING" "$gp/"
        gimp_install_text "$repo" "$ver" "$commit" > "$gp/INSTALL.txt"
        find "$work/gpack" -exec touch -d "@$(git -C "$top/$repo" log -1 --format=%ct)" {} +
        (cd "$work/gpack" && zip -qrX "$out/$repo-$ver-gimp.zip" inkscape-link) || return 1
    fi
    check_one "$repo" "$ver" "$work" || { log "$repo: check failed, work folder kept: $work"; return 1; }
    (cd "$out" && sha256sum ./*.zip | sed 's# \./# #' > SHA256SUMS)
    notes "$repo" "$ver" "$commit" > "$out/RELEASE-NOTES.md"
    echo "$commit" > "$out/COMMIT"
    rm -rf "$work"
    log "built $repo $ver: $(cd "$out" && ls ./*.zip | tr '\n' ' ')"
}

notes () {
    repo=$1 ver=$2 commit=$3
    dir=$(folder "$repo")
    printf '%s\n\n## Install\n\n' "$(what "$repo")"
    printf 'Download `%s-%s.zip`, unzip it into Inkscape'"'"'s user extensions folder and restart Inkscape:\n\n' "$repo" "$ver"
    printf '    mkdir -p ~/%s\n    unzip %s-%s.zip -d ~/%s\n\n' "$INK_REL" "$repo" "$ver" "$INK_REL"
    printf 'so that you have `~/%s/%s/`. With the Inkscape Flatpak the folder is\n`~/.var/app/org.inkscape.Inkscape/config/inkscape/extensions`; Edit > Preferences > System > User extensions shows it.\n\n' "$INK_REL" "$dir"
    if [ "$repo" = inkscape-gimp-link ]; then
        printf 'For the GIMP half, download `%s-%s-gimp.zip` and unpack it into GIMP'"'"'s plug-in folder:\n\n' "$repo" "$ver"
        printf '    mkdir -p ~/%s\n    unzip %s-%s-gimp.zip -d ~/%s\n\n' "$GIMP_REL" "$repo" "$ver" "$GIMP_REL"
    fi
    printf '%s Checked with the native Inkscape %s on Linux.\n' "$(needs "$repo")" "$(inkscape --version 2>/dev/null | awk '{print $2; exit}')"
    printf '`INSTALL.txt` in the folder says how to uninstall. `SHA256SUMS` has the checksums. Source: commit %s, tag v%s.\n' "$(echo "$commit" | cut -c1-12)" "$ver"
}

draft_one () {
    repo=$1
    out=$dist/$repo
    [ -f "$out/COMMIT" ] || { log "$repo: not built (release.sh build $repo)"; return 1; }
    commit=$(cat "$out/COMMIT")
    [ "$(git -C "$top/$repo" rev-parse HEAD)" = "$commit" ] || { log "$repo: HEAD is not the built commit"; return 1; }
    git -C "$top/$repo" fetch -q origin
    git -C "$top/$repo" merge-base --is-ancestor "$commit" "@{u}" || { log "$repo: $commit is not pushed"; return 1; }
    ver=$(version "$top/$repo")
    tag=v$ver
    if gh release view "$tag" -R "sandbranch/$repo" >/dev/null 2>&1; then
        log "$repo: release $tag exists, nothing done"; return 1
    fi
    git -C "$top/$repo" tag -a "$tag" -m "$repo $ver" "$commit" 2>/dev/null || true
    git -C "$top/$repo" push -q origin "$tag" || return 1
    # shellcheck disable=SC2046 # the file list
    gh release create "$tag" -R "sandbranch/$repo" --draft --verify-tag \
        --title "$repo $ver" --notes-file "$out/RELEASE-NOTES.md" \
        $(ls "$out"/*.zip) "$out/SHA256SUMS" >/dev/null || return 1
    log "draft $repo $tag made (not published)"
}

cmd=${1:-}; [ $# -gt 0 ] && shift
status=0
case $cmd in
    list) for r in $REPOS; do echo "$r $(folder "$r") $(version "$top/$r")"; done ;;
    build) for r in ${*:-$REPOS}; do build_one "$r" || status=1; done ;;
    draft) [ $# -gt 0 ] || { log "draft needs repositories"; exit 2; }
           for r in "$@"; do draft_one "$r" || status=1; done ;;
    *) sed -n '2,8p' "$0" | sed 's/^# \{0,1\}//'; exit 2 ;;
esac
exit $status
