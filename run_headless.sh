#!/usr/bin/env bash
set -e

CALLER_DIR="$(pwd)"
PROJECT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

abs_path() {
    [[ "$1" == /* ]] && printf '%s' "$1" || printf '%s/%s' "$CALLER_DIR" "$1"
}

require_file() {
    [[ -f "$1" ]] || { echo "File not found: $1" >&2; exit 1; }
}

need_arg() {
    [[ $# -ge 2 ]] || { echo "Missing value for $1" >&2; usage 1; }
}

DIGITAL_PATH=""
PROGRAM=""
INPUT_FILE=""
EXPECTED_FILE=""
TIMEOUT=10
QUIET=0
CIRCUIT="$PROJECT_DIR/RV5-PROCESSOR.dig"

usage() {
    cat << EOF >&2
Usage: $(basename "$0") <digital_jar> <program> [options]

Options:
  -i, --input <file>     Input file (or pipe to stdin)
  -e, --expected <file>  Compare against expected file (prints program output to stdout if omitted)
  -t, --timeout <sec>    Timeout in seconds (default: 10)
  -q, --quiet            Suppress compilation messages
  -h, --help             Show this help
EOF
    exit "${1:-1}"
}

POSITIONAL=()
while [[ $# -gt 0 ]]; do
    case "$1" in
        -i|--input)    need_arg "$@"; INPUT_FILE="$2"; shift 2 ;;
        -e|--expected) need_arg "$@"; EXPECTED_FILE="$2"; shift 2 ;;
        -t|--timeout)  need_arg "$@"; TIMEOUT="$2"; shift 2 ;;
        -q|--quiet)    QUIET=1; shift ;;
        -h|--help)     usage 0 ;;
        -*)            echo "Unknown option: $1" >&2; usage 1 ;;
        *)             POSITIONAL+=("$1"); shift ;;
    esac
done

[[ ${#POSITIONAL[@]} -ge 2 ]] || usage 1

DIGITAL_PATH="$(abs_path "${POSITIONAL[0]}")"
PROGRAM="$(abs_path "${POSITIONAL[1]}")"
[[ -z "$INPUT_FILE" ]] || INPUT_FILE="$(abs_path "$INPUT_FILE")"
[[ -z "$EXPECTED_FILE" ]] || EXPECTED_FILE="$(abs_path "$EXPECTED_FILE")"

cd "$PROJECT_DIR"

require_file "$DIGITAL_PATH"
require_file "$PROGRAM"
[[ -z "$INPUT_FILE" ]] || require_file "$INPUT_FILE"
[[ -z "$EXPECTED_FILE" ]] || require_file "$EXPECTED_FILE"

if [[ -z "${MAKE:-}" ]]; then
    if make --version 2>/dev/null | grep -q 'GNU Make'; then
        MAKE=make
    elif command -v gmake >/dev/null 2>&1; then
        MAKE=gmake
    else
        echo "GNU Make (make or gmake) not found in PATH" >&2
        exit 1
    fi
fi

case "$PROGRAM" in
    *.s|*.S|*.asm|*.ASM)
        if [[ $QUIET -eq 0 ]]; then echo "Compiling: $PROGRAM" >&2; fi
        "$MAKE" -C "$PROJECT_DIR" "$PROGRAM" >&2
        BIN_FILE="${PROGRAM%.*}.bin"
        [[ -f "$BIN_FILE" ]] || { echo "Build failed: $BIN_FILE" >&2; exit 1; }
        ;;
    *.bin)
        BIN_FILE="$PROGRAM"
        ;;
    *)
        echo "Unsupported file type: $PROGRAM" >&2
        exit 1
        ;;
esac

"$MAKE" -C "$PROJECT_DIR" firmware >/dev/null

AUTORUN_TARGET="$PROJECT_DIR/autorun.bin"
INPUT_TARGET="$PROJECT_DIR/input.txt"
for f in "$AUTORUN_TARGET" "$INPUT_TARGET"; do
    if [[ -f "$f" ]]; then
        mv "$f" "$f.bak.$$"
    fi
done

FIFO_DIR=$(mktemp -d)
FIFO="$FIFO_DIR/sim_pipe"
SIM_ERR="$FIFO_DIR/sim.err"
mkfifo "$FIFO"
SIM_PID=""

stop_sim() {
    if [[ -n "$SIM_PID" ]]; then
        pkill -9 -P "$SIM_PID" >/dev/null 2>&1 || true
        kill -9 "$SIM_PID" 2>/dev/null || true
        wait "$SIM_PID" 2>/dev/null || true
        SIM_PID=""
    fi
}

cleanup() {
    stop_sim
    rm -rf "$FIFO_DIR"
    for f in "$AUTORUN_TARGET" "$INPUT_TARGET"; do
        rm -f "$f"
        if [[ -f "$f.bak.$$" ]]; then
            mv "$f.bak.$$" "$f"
        fi
    done
}
trap cleanup EXIT INT TERM

cp "$BIN_FILE" "$AUTORUN_TARGET"
if [[ -n "$INPUT_FILE" ]]; then
    cp "$INPUT_FILE" "$INPUT_TARGET"
elif [[ ! -t 0 ]]; then
    cat > "$INPUT_TARGET"
    [[ -s "$INPUT_TARGET" ]] || rm -f "$INPUT_TARGET"
fi

java -Djava.awt.headless=true -cp "$DIGITAL_PATH" CLI run -dig "$CIRCUIT" > "$FIFO" 2>"$SIM_ERR" &
SIM_PID=$!

OUTPUT=""
IN_OUTPUT=0
FINISHED=0
DEADLINE=$(( $(date +%s) + TIMEOUT ))

exec 3< "$FIFO"
while true; do
    REMAINING=$(( DEADLINE - $(date +%s) ))
    (( REMAINING > 0 )) || break
    IFS= read -r -t "$REMAINING" -u 3 line || break

    if [[ "$line" == *"--- BEGIN PROGRAM OUTPUT ---"* ]]; then
        IN_OUTPUT=1
        suffix="${line#*--- BEGIN PROGRAM OUTPUT ---}"
        if [[ -n "$suffix" ]]; then OUTPUT+="$suffix"$'\n'; fi
        continue
    fi
    if [[ "$line" == *"--- END PROGRAM OUTPUT ---"* ]]; then
        prefix="${line%--- END PROGRAM OUTPUT ---*}"
        if [[ -n "$prefix" ]]; then OUTPUT+="$prefix"$'\n'; fi
        FINISHED=1
        break
    fi
    if [[ $IN_OUTPUT -eq 1 ]]; then OUTPUT+="$line"$'\n'; fi
done
exec 3<&-

stop_sim

if [[ $FINISHED -eq 0 ]]; then
    if [[ -s "$SIM_ERR" ]]; then cat "$SIM_ERR" >&2; fi
    echo "Timeout (${TIMEOUT}s)" >&2
    exit 124
fi

if [[ -n "$EXPECTED_FILE" ]]; then
    if diff -u "$EXPECTED_FILE" <(printf '%s' "$OUTPUT") >/dev/null 2>&1; then
        echo "PASS"
        exit 0
    else
        echo "FAIL"
        diff -u --label expected --label actual "$EXPECTED_FILE" <(printf '%s' "$OUTPUT")
        exit 1
    fi
else
    printf '%s' "$OUTPUT"
fi
