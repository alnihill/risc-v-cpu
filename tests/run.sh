#!/usr/bin/env bash
set -euo pipefail

TESTS_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(cd "$TESTS_DIR/.." && pwd)"
DIGITAL_ARG="${1:-${DIGITAL_JAR:-$PROJECT_DIR/../Digital.jar}}"
[[ "$DIGITAL_ARG" == /* ]] && DIGITAL_JAR="$DIGITAL_ARG" || DIGITAL_JAR="$(pwd)/$DIGITAL_ARG"

if [[ ! -f "$DIGITAL_JAR" ]]; then
    echo "Digital.jar not found: $DIGITAL_JAR (pass DIGITAL_JAR=/path/to/Digital.jar)" >&2
    exit 1
fi

SHELL_PID=""
SHELL_FIFO_DIR=""
cleanup() {
    if [[ -n "$SHELL_PID" ]]; then
        pkill -9 -P "$SHELL_PID" >/dev/null 2>&1 || true
        kill -9 "$SHELL_PID" 2>/dev/null || true
        wait "$SHELL_PID" 2>/dev/null || true
    fi
    [[ -z "$SHELL_FIFO_DIR" ]] || rm -rf "$SHELL_FIFO_DIR"
    rm -f /tmp/rv5_fio_*.txt "$TESTS_DIR"/*.elf "$TESTS_DIR"/*.bin "$TESTS_DIR"/*.o
    for f in "$PROJECT_DIR/autorun.bin" "$PROJECT_DIR/input.txt"; do
        rm -f "$f"
        if [[ -f "$f.testbak.$$" ]]; then
            mv "$f.testbak.$$" "$f"
        fi
    done
}
trap cleanup EXIT INT TERM

for f in "$PROJECT_DIR/autorun.bin" "$PROJECT_DIR/input.txt"; do
    if [[ -f "$f" ]]; then
        mv "$f" "$f.testbak.$$"
    fi
done

PASS_COUNT=0
FAIL_COUNT=0

run_case() {
    local name="$1"
    local src="$TESTS_DIR/$2"
    local expected="$TESTS_DIR/$3"
    local timeout="${4:-15}"
    local input="${5:-}"

    local -a args=("$DIGITAL_JAR" "$src" -e "$expected" -t "$timeout" -q)
    if [[ -n "$input" ]]; then
        args+=(-i "$TESTS_DIR/$input")
    fi

    printf "%-14s " "$name:"
    if "$PROJECT_DIR/run_headless.sh" "${args[@]}"; then
        PASS_COUNT=$((PASS_COUNT + 1))
    else
        FAIL_COUNT=$((FAIL_COUNT + 1))
    fi
}

run_case "rv32i"   "rv32i.s"   "pass.expected"    15
run_case "zicsr"   "zicsr.s"   "pass.expected"    15
run_case "trap_sp" "trap_sp.s" "trap_sp.expected" 15
run_case "ecalls"  "ecalls.s"  "ecalls.expected"  15 "ecalls.in"
rm -f /tmp/rv5_fio_*.txt
run_case "fileio"  "fileio.s"  "pass.expected"    25

# make sure booting without autorun.bin drops into the shell and doesn't create one
printf "%-14s " "shell_boot:"
rm -f "$PROJECT_DIR/autorun.bin" "$PROJECT_DIR/input.txt"
SHELL_FIFO_DIR=$(mktemp -d)
SHELL_OUT="$SHELL_FIFO_DIR/shell.out"
(
    cd "$PROJECT_DIR"
    exec java -Djava.awt.headless=true -cp "$DIGITAL_JAR" CLI run -dig "$PROJECT_DIR/RV5-PROCESSOR.dig" </dev/null >"$SHELL_OUT" 2>&1
) &
SHELL_PID=$!

SAW_SHELL=0
DEADLINE=$(( $(date +%s) + 15 ))
while (( $(date +%s) < DEADLINE )); do
    if grep -q 'Available commands:' "$SHELL_OUT" 2>/dev/null && grep -q '^\$ ' "$SHELL_OUT" 2>/dev/null; then
        SAW_SHELL=1
        break
    fi
    sleep 0.2
done

pkill -9 -P "$SHELL_PID" >/dev/null 2>&1 || true
kill -9 "$SHELL_PID" 2>/dev/null || true
wait "$SHELL_PID" 2>/dev/null || true
SHELL_PID=""

if [[ $SAW_SHELL -eq 1 && ! -e "$PROJECT_DIR/autorun.bin" ]]; then
    echo "PASS"
    PASS_COUNT=$((PASS_COUNT + 1))
else
    echo "FAIL"
    FAIL_COUNT=$((FAIL_COUNT + 1))
fi

echo "Summary: $PASS_COUNT passed, $FAIL_COUNT failed"
(( FAIL_COUNT == 0 ))
