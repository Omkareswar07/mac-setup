#!/usr/bin/env bash
# ============================================================================
# Interactive Mac setup: pick what to install from a sectioned checklist.
#
#   ./setup.sh            choose, then install
#   ./setup.sh --dry-run  choose, then only print what would happen
#
# Keys:  ↑/↓ move · space toggle (on a heading: whole section)
#        k/j move item up/down (install priority)
#        a / n  tick / untick everything in the current section
#        A / N  tick / untick everything in every section
#        1-9    jump to that section's heading
#        enter install · q quit
#
# Written for the Bash 3.2 that ships with macOS (no bash 4 features).
# ============================================================================
set -o pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
LIST_FILE="${SCRIPT_DIR}/packages.txt"
DRY_RUN=false

for arg in "$@"; do
    case "$arg" in
        --dry-run) DRY_RUN=true ;;
        -h|--help)
            sed -n '3,14p' "$0" | sed 's/^# \{0,1\}//'
            exit 0 ;;
        *) echo "Unknown option: $arg (try --help)"; exit 1 ;;
    esac
done

# --- Colors / helpers ---------------------------------------------------------
GREEN=$'\033[1;32m'; YELLOW=$'\033[1;33m'; RED=$'\033[1;31m'
CYAN=$'\033[1;36m'; PURPLE=$'\033[1;35m'; BOLD=$'\033[1m'; DIM=$'\033[2m'; RESET=$'\033[0m'

ok()   { echo "  ${GREEN}✓${RESET} $1"; }
skip() { echo "  ${YELLOW}→${RESET} $1"; }
fail() { echo "  ${RED}✗${RESET} $1"; }
dry()  { echo "  ${PURPLE}[dry-run]${RESET} $1"; }
header() { echo; echo "${CYAN}== $1 ==${RESET}"; }

if [[ ! -t 0 || ! -t 1 ]]; then
    echo "This script is interactive: run it directly in a terminal."
    exit 1
fi
if [[ ! -f "$LIST_FILE" ]]; then
    echo "packages.txt not found next to setup.sh"
    exit 1
fi

# --- Sections (shown in this order) ---------------------------------------------
SECTION_TYPES=(core lang brew task cask)
SECTION_TITLES=("Core" "Programming languages" "CLI tools" "Setup tasks" "Apps")

# --- Load packages.txt (alphabetical by name) -------------------------------------
TYPES=(); NAMES=(); DESCS=(); SEL=(); ISEC=()
while read -r type name desc; do
    sec=-1
    for (( s = 0; s < ${#SECTION_TYPES[@]}; s++ )); do
        [[ "$type" == "${SECTION_TYPES[s]}" ]] && sec=$s
    done
    if (( sec < 0 )); then
        echo "Ignoring unknown type '$type' for '$name' in packages.txt"
        continue
    fi
    TYPES+=("$type"); NAMES+=("$name"); DESCS+=("$desc"); SEL+=(1); ISEC+=("$sec")
done < <(grep -v '^[[:space:]]*#' "$LIST_FILE" | grep -v '^[[:space:]]*$' | sort -f -k2,2)

COUNT=${#NAMES[@]}
if (( COUNT == 0 )); then
    echo "packages.txt has no entries."
    exit 1
fi

# ORDER = item indices grouped by section; position within a section = priority
ORDER=()
for (( s = 0; s < ${#SECTION_TYPES[@]}; s++ )); do
    for (( i = 0; i < COUNT; i++ )); do
        (( ISEC[i] == s )) && ORDER+=("$i")
    done
done

# Rows on screen: a heading row before each section, then its items.
#   ROW_KIND = h|i   ROW_REF = section index (h) or item index (i)
#   ROW_NUM  = priority number inside the section (items),
#              or the section's jump key 1-9 (headings)
#   HEAD_ROWS = row of each heading, so key N jumps to HEAD_ROWS[N-1]
build_rows() {
    local idx prev=-1 n=0
    ROW_KIND=(); ROW_REF=(); ROW_NUM=(); HEAD_ROWS=()
    for idx in "${ORDER[@]}"; do
        if (( ISEC[idx] != prev )); then
            prev=${ISEC[idx]}; n=0
            HEAD_ROWS+=("${#ROW_KIND[@]}")
            ROW_KIND+=(h); ROW_REF+=("$prev"); ROW_NUM+=("${#HEAD_ROWS[@]}")
        fi
        n=$(( n + 1 ))
        ROW_KIND+=(i); ROW_REF+=("$idx"); ROW_NUM+=("$n")
    done
    NROWS=${#ROW_KIND[@]}
}

# Sets SEC_ON / SEC_ALL for section $1
section_stats() {
    local i
    SEC_ON=0; SEC_ALL=0
    for (( i = 0; i < COUNT; i++ )); do
        if (( ISEC[i] == $1 )); then
            SEC_ALL=$(( SEC_ALL + 1 )); SEC_ON=$(( SEC_ON + SEL[i] ))
        fi
    done
}

# Space: on an item flip it; on a heading tick all (or untick all if all ticked)
toggle_row() {
    local r=$1 i s val
    if [[ "${ROW_KIND[r]}" == i ]]; then
        i=${ROW_REF[r]}; SEL[i]=$(( 1 - SEL[i] ))
    else
        s=${ROW_REF[r]}
        section_stats "$s"
        val=1; (( SEC_ON == SEC_ALL )) && val=0
        for (( i = 0; i < COUNT; i++ )); do
            (( ISEC[i] == s )) && SEL[i]=$val
        done
    fi
}

# Section the cursor is in (heading or item)
cursor_section() {
    if [[ "${ROW_KIND[cursor]}" == h ]]; then CUR_SEC=${ROW_REF[cursor]}
    else CUR_SEC=${ISEC[ROW_REF[cursor]]}; fi
}

# set_all <0|1> [section]: without a section, applies to every item
set_all() {
    local i
    for (( i = 0; i < COUNT; i++ )); do
        if [[ -z "$2" ]] || (( ISEC[i] == $2 )); then SEL[i]=$1; fi
    done
}

# j/k: swap the item under the cursor with its neighbour in the same section
move_item() {
    local dir=$1 idx p q tmp
    [[ "${ROW_KIND[cursor]}" == i ]] || return 0
    idx=${ROW_REF[cursor]}
    for (( p = 0; p < COUNT; p++ )); do (( ORDER[p] == idx )) && break; done
    q=$(( p + dir ))
    (( q < 0 || q >= COUNT )) && return 0
    (( ISEC[ORDER[q]] == ISEC[idx] )) || return 0   # stay inside the section
    tmp=${ORDER[p]}; ORDER[p]=${ORDER[q]}; ORDER[q]=$tmp
    build_rows
    cursor=$(( cursor + dir ))
}

# --- Drawing -------------------------------------------------------------------------
cursor=0
offset=0

restore_terminal() {
    tput cnorm 2>/dev/null   # show cursor
    tput rmcup 2>/dev/null   # leave alternate screen
}

mark_for() {   # $1 = on count, $2 = total
    if (( $1 == $2 )); then MARK="${GREEN}[✔]${RESET}"
    elif (( $1 == 0 )); then MARK="${DIM}[ ]${RESET}"
    else MARK="${YELLOW}[–]${RESET}"; fi
}

draw_menu() {
    local lines cols rows end r i n=0 text desc_w ptr
    lines=$(tput lines); cols=$(tput cols)
    rows=$(( lines - 7 )); (( rows < 3 )) && rows=3
    desc_w=$(( cols - 46 )); (( desc_w < 0 )) && desc_w=0

    (( cursor < offset )) && offset=$cursor
    (( cursor >= offset + rows )) && offset=$(( cursor - rows + 1 ))
    for i in "${SEL[@]}"; do n=$(( n + i )); done

    printf '\033[H'
    printf '%s  Mac Setup: choose what to install%s\033[K\n' "$CYAN" "$RESET"
    printf '  %s↑/↓ move · space toggle (heading = whole section) · k/j move item up/down%s\033[K\n' "$DIM" "$RESET"
    printf '  %s1-%d jump to section · a/n tick/untick section · A/N everything · enter install · q quit%s\033[K\n' "$DIM" "${#HEAD_ROWS[@]}" "$RESET"
    printf '\033[K\n'

    end=$(( offset + rows )); (( end > NROWS )) && end=$NROWS
    for (( r = offset; r < end; r++ )); do
        if [[ "${ROW_KIND[r]}" == h ]]; then
            section_stats "${ROW_REF[r]}"
            mark_for "$SEC_ON" "$SEC_ALL"
            text="${CYAN}${ROW_NUM[r]}${RESET} ${BOLD}${SECTION_TITLES[ROW_REF[r]]}${RESET} ${DIM}(${SEC_ON}/${SEC_ALL})${RESET}"
            if (( r == cursor )); then
                printf '%s❯%s %s \033[7m %s %s (%s/%s) \033[0m\033[K\n' "$CYAN" "$RESET" "$MARK" "${ROW_NUM[r]}" "${SECTION_TITLES[ROW_REF[r]]}" "$SEC_ON" "$SEC_ALL"
            else
                printf '  %s %s\033[K\n' "$MARK" "$text"
            fi
        else
            i=${ROW_REF[r]}
            mark_for "${SEL[i]}" 1
            text=$(printf '%2d. %-32.32s %s%.*s%s' "${ROW_NUM[r]}" "${NAMES[i]}" "$DIM" "$desc_w" "${DESCS[i]}" "$RESET")
            if (( r == cursor )); then
                printf '%s❯%s     %s \033[7m%s\033[0m\033[K\n' "$CYAN" "$RESET" "$MARK" "$text"
            else
                printf '      %s %s\033[K\n' "$MARK" "$text"
            fi
        fi
    done

    printf '\033[K\n'
    printf '  %s%d of %d selected%s' "$GREEN" "$n" "$COUNT" "$RESET"
    (( NROWS > rows )) && printf '   %s(rows %d-%d of %d)%s' "$DIM" $(( offset + 1 )) "$end" "$NROWS" "$RESET"
    printf '\033[K\033[J'
}

read_key() {
    local rest
    KEY=""
    IFS= read -rsn1 KEY
    if [[ "$KEY" == $'\x1b' ]]; then        # arrow keys send ESC [ A/B
        IFS= read -rsn2 rest
        KEY+="$rest"
    fi
}

run_menu() {
    local i
    tput smcup 2>/dev/null   # alternate screen, so your scrollback stays clean
    tput civis 2>/dev/null   # hide cursor
    trap 'restore_terminal; exit 130' INT TERM
    printf '\033[H\033[2J'

    while true; do
        draw_menu
        read_key
        case "$KEY" in
            $'\x1b[A') cursor=$(( (cursor - 1 + NROWS) % NROWS )) ;;   # up (wraps)
            $'\x1b[B') cursor=$(( (cursor + 1) % NROWS )) ;;           # down (wraps)
            k|K)       move_item -1 ;;                                 # raise priority
            j|J)       move_item 1 ;;                                  # lower priority
            ' ')       toggle_row "$cursor" ;;
            a)         cursor_section; set_all 1 "$CUR_SEC" ;;             # this section
            n)         cursor_section; set_all 0 "$CUR_SEC" ;;
            A)         set_all 1 ;;                                    # everything
            N)         set_all 0 ;;
            [1-9])     if (( KEY <= ${#HEAD_ROWS[@]} )); then          # jump to section
                           cursor=${HEAD_ROWS[KEY-1]}; offset=$cursor  # heading at top
                       fi ;;
            '')        break ;;                                        # enter
            q|Q)       restore_terminal; echo "Cancelled, nothing installed."; exit 0 ;;
        esac
    done

    restore_terminal
    trap - INT TERM
}

build_rows
run_menu

# --- What was chosen ----------------------------------------------------------------------
total=0
for i in "${SEL[@]}"; do total=$(( total + i )); done
if (( total == 0 )); then
    echo "Nothing selected, nothing to do."
    exit 0
fi

echo
[[ "$DRY_RUN" == true ]] && echo "${PURPLE}══ DRY RUN: no changes will be made ══${RESET}"
echo "Installing ${total} item(s), in the order shown in the menu."

# --- Password, asked once up front with an alert sound -----------------------------------------
# Homebrew, some apps and the Java link need your password. Asking for it here,
# once, means the rest of the run never stops to wait for it. A bell rings when
# the prompt appears; with no answer it rings 3 times at 10s, 3 at 20s, then
# 3 every minute until you answer.
ALERT_SOUND="${ALERT_SOUND:-/System/Library/Sounds/Glass.aiff}"

ring() {   # $1 = how many bells, each starting 0.6s after the last ("ding-ding-ding")
    local i
    for (( i = 0; i < $1; i++ )); do
        (( i > 0 )) && sleep 0.6
        if [[ -f "$ALERT_SOUND" ]] && command -v afplay &>/dev/null; then
            afplay "$ALERT_SOUND" &   # let it ring out while the next one starts
        else
            printf '\a' > /dev/tty
        fi
    done
}

bell_schedule() {   # 1 bell now, 3 at 10s, 3 at 20s, then 3 every minute
    local start=$SECONDS t=0 next
    at() { next=$(( $1 - (SECONDS - start) )); (( next > 0 )) && sleep "$next"; }
    ring 1
    at 10; ring 3
    at 20; ring 3
    t=20
    while true; do t=$(( t + 60 )); at "$t"; ring 3; done
}

needs_password() {   # true if anything ticked may ask for it
    local idx
    for idx in "${ORDER[@]}"; do
        (( SEL[idx] )) || continue
        case "${TYPES[idx]}" in
            cask) return 0 ;;
            core) command -v brew &>/dev/null || return 0 ;;
        esac
        [[ "${NAMES[idx]}" == openjdk ]] && return 0
    done
    return 1
}

ask_password() {
    /usr/bin/sudo -n true 2>/dev/null && return 0   # already unlocked
    bell_schedule &
    local alert=$! status kids
    /usr/bin/sudo -v -p "  ${BOLD}Your Mac password${RESET} (needed by some installs): "
    status=$?
    # Stop the bells once answered (children first listed, so no "Terminated" noise)
    kids=$(pgrep -P "$alert"); kill "$alert" 2>/dev/null
    [[ -n "$kids" ]] && kill $kids 2>/dev/null
    wait "$alert" 2>/dev/null
    return $status
}

if [[ "$DRY_RUN" != true ]] && needs_password; then
    echo
    if ask_password; then
        # Keep sudo unlocked until the script ends, so installs don't ask again
        ( while kill -0 $$ 2>/dev/null; do /usr/bin/sudo -n true; sleep 50; done ) 2>/dev/null &
        SUDO_KEEPALIVE=$!
        trap 'kill "$SUDO_KEEPALIVE" 2>/dev/null' EXIT
    else
        fail "No password given: installs that need it will ask again or fail"
    fi
fi

# --- Installers ------------------------------------------------------------------------------
INSTALLED=(); SKIPPED=(); FAILED=()

install_homebrew() {
    if xcode-select -p &>/dev/null; then
        skip "Xcode CLI tools already installed"
    elif [[ "$DRY_RUN" == true ]]; then
        dry "Would install Xcode CLI tools"
    else
        echo "  Installing Xcode CLI tools (a dialog will open)..."
        xcode-select --install 2>/dev/null || true
        until xcode-select -p &>/dev/null; do sleep 5; done
        ok "Xcode CLI tools installed"
    fi

    if command -v brew &>/dev/null; then
        skip "Homebrew already installed"; SKIPPED+=(homebrew)
    elif [[ "$DRY_RUN" == true ]]; then
        dry "Would install Homebrew"
    else
        echo "  Installing Homebrew..."
        if /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"; then
            [[ -x /opt/homebrew/bin/brew ]] && eval "$(/opt/homebrew/bin/brew shellenv)"
            ok "Homebrew installed"; INSTALLED+=(homebrew)
        else
            fail "Homebrew"; FAILED+=(homebrew)
        fi
    fi
}

install_pkg() {   # $1 = brew|cask, $2 = name
    local kind="$1" name="$2" flag="--formula"
    [[ "$kind" == cask ]] && flag="--cask"

    if [[ "$DRY_RUN" == true ]]; then
        dry "Would run: brew install ${flag} ${name}"
        post_install "$name"; return
    fi
    if ! command -v brew &>/dev/null; then
        fail "${name}: Homebrew isn't installed (tick Core → homebrew)"; FAILED+=("$name"); return
    fi
    if brew list "$flag" "$name" &>/dev/null; then
        skip "${name} already installed"; SKIPPED+=("$name")
        post_install "$name"; return
    fi
    echo "  Installing ${name}..."
    if brew install "$flag" "$name"; then
        ok "$name"; INSTALLED+=("$name")
        post_install "$name"
    else
        fail "$name"; FAILED+=("$name")
    fi
}

# Extra steps some languages need before they work (safe to repeat)
add_to_zshrc() {   # $1 = line to add to ~/.zshrc once
    if grep -qxF "$1" "$HOME/.zshrc" 2>/dev/null; then return; fi
    printf '\n# added by mac setup\n%s\n' "$1" >> "$HOME/.zshrc"
    ok "Added to ~/.zshrc: $1"
}

post_install() {
    local prefix
    case "$1" in
        rustup)
            if [[ "$DRY_RUN" == true ]]; then
                dry "Would run: rustup default stable, and add rustup to PATH in ~/.zshrc"; return
            fi
            prefix="$(brew --prefix rustup)"
            if "$prefix/bin/rustup" default stable >/dev/null 2>&1; then
                ok "Rust stable toolchain ready (rustc, cargo)"
            else
                fail "rustup default stable failed"
            fi
            add_to_zshrc "export PATH=\"$prefix/bin:\$PATH\""
            ;;
        openjdk)
            local jvm=/Library/Java/JavaVirtualMachines/openjdk.jdk
            if [[ "$DRY_RUN" == true ]]; then
                dry "Would link the JDK into $jvm (asks for your password)"; return
            fi
            if [[ -e "$jvm" ]]; then
                skip "Java already registered with macOS"
            elif sudo ln -sfn "$(brew --prefix)/opt/openjdk/libexec/openjdk.jdk" "$jvm"; then
                ok "Java registered with macOS (java, javac now work)"
            else
                fail "Could not link the JDK into $jvm"
            fi
            ;;
    esac
}

run_task() {   # $1 = name of tasks/<name>.sh
    local script="${SCRIPT_DIR}/tasks/$1.sh"
    if [[ ! -f "$script" ]]; then
        fail "tasks/$1.sh not found"; FAILED+=("$1"); return
    fi
    if [[ "$DRY_RUN" == true ]]; then
        dry "Would run tasks/$1.sh"; return
    fi
    echo "  Running $1..."
    if bash "$script"; then ok "$1"; INSTALLED+=("$1"); else fail "$1"; FAILED+=("$1"); fi
}

export HOMEBREW_NO_ENV_HINTS=1

# Homebrew always goes first if ticked, since apps and tools depend on it
for idx in "${ORDER[@]}"; do
    if [[ "${TYPES[idx]}" == core ]] && (( SEL[idx] )); then
        header "${SECTION_TITLES[ISEC[idx]]}"
        install_homebrew
    fi
done

prev=-1
for idx in "${ORDER[@]}"; do
    (( SEL[idx] )) || continue
    [[ "${TYPES[idx]}" == core ]] && continue
    if (( ISEC[idx] != prev )); then
        prev=${ISEC[idx]}; header "${SECTION_TITLES[prev]}"
    fi
    case "${TYPES[idx]}" in
        brew|lang) install_pkg brew "${NAMES[idx]}" ;;
        cask)      install_pkg "${TYPES[idx]}" "${NAMES[idx]}" ;;
        task)      run_task "${NAMES[idx]}" ;;
    esac
done

# --- Summary -------------------------------------------------------------------------------------
header "Done"
if [[ "$DRY_RUN" == true ]]; then
    echo "  Dry run finished, nothing was changed."
else
    echo "  ${GREEN}${#INSTALLED[@]} installed${RESET}, ${YELLOW}${#SKIPPED[@]} already there${RESET}, ${RED}${#FAILED[@]} failed${RESET}"
    (( ${#FAILED[@]} > 0 )) && echo "  Failed: ${FAILED[*]}"
fi
echo
