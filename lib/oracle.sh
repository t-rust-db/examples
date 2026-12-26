# Runs the same SQL through sqlite-rs and sqlite3 and compares them.
#
#   . "$ROOT/../lib/oracle.sh"
#
# The caller sets BIN (sqlite-rs). ORACLE is the sqlite3 to compare with:
# $ORACLE, else Homebrew's, else the one on PATH.

if [ -z "${ORACLE:-}" ]; then
    ORACLE=/opt/homebrew/opt/sqlite/bin/sqlite3
    [ -x "$ORACLE" ] || ORACLE="$(command -v sqlite3)"
fi

PASSED=0
FAILED=0

pass() {
    PASSED=$((PASSED + 1))
    echo "  ok    $1"
}

fail() {
    FAILED=$((FAILED + 1))
    echo "  FAIL  $1"
    shift
    printf '        %s\n' "$@"
}

# A .sql file without its comment lines, on one line.
sql_of() {
    grep -v '^[[:space:]]*--' "$1" | tr '\n' ' '
}

# Stops unless $BIN enforces foreign keys, which needs tools#141.
require_foreign_keys() {
    local db="$1/probe.db"
    "$ORACLE" "$db" "CREATE TABLE p(x)"
    if ! "$BIN" exec "$db" "PRAGMA foreign_keys = ON" >/dev/null 2>&1; then
        echo "$BIN does not support PRAGMA foreign_keys; build t-rust-db/tools with" >&2
        echo "https://github.com/t-rust-db/tools/pull/141 or set SQLITE_RS." >&2
        exit 2
    fi
}

# same_query <label> <our db> <their db> <SELECT>: sqlite-rs on ours must
# print what sqlite3 prints on theirs.
same_query() {
    local label="$1" ours theirs
    ours="$("$BIN" query "$2" "$4" 2>&1)" || true
    theirs="$("$ORACLE" "$3" "$4" 2>&1)" || true
    if [ "$ours" = "$theirs" ]; then
        pass "$label"
    else
        fail "$label" "sqlite-rs: $(echo "$ours" | tr '\n' ' ')" "sqlite3:   $(echo "$theirs" | tr '\n' ' ')"
    fi
}

# same_write <label> <our db> <their db> <script> <ok|error>: both must end
# as expected and print the same, and ours must still pass sqlite3's
# integrity check.
same_write() {
    local label="$1" ours theirs our_end=ok their_end=ok check
    ours="$("$BIN" exec "$2" "$4" 2>/dev/null)" || our_end=error
    theirs="$("$ORACLE" "$3" "$4" 2>/dev/null)" || their_end=error
    check="$("$ORACLE" "$2" "PRAGMA integrity_check")"
    if [ "$our_end" != "$5" ] || [ "$their_end" != "$5" ]; then
        fail "$label" "expected $5; sqlite-rs: $our_end, sqlite3: $their_end" \
            "$("$BIN" exec "$2" "$4" 2>&1 | head -1)"
    elif [ "$ours" != "$theirs" ]; then
        fail "$label" "sqlite-rs printed: $ours" "sqlite3 printed:   $theirs"
    elif [ "$check" != "ok" ]; then
        fail "$label" "integrity_check: $check"
    else
        pass "$label"
    fi
}

summary() {
    echo
    echo "$PASSED passed, $FAILED failed"
    [ "$FAILED" -eq 0 ]
}
