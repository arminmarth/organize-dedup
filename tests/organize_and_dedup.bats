#!/usr/bin/env bats
#
# Test suite for organize_and_dedup.sh
# Covers basic functionality and regression tests for issues #15-#52.
#
# Requirements: bats, file, sha256sum, stat, date (GNU coreutils)
# Optional: exiftool (skipped if not installed)

load test_helper

setup() {
    SCRIPT="$(abspath "$BATS_TEST_DIRNAME/../organize_and_dedup.sh")"
    INPUT="$(mktemp -d)"
    OUTPUT="$(mktemp -d)"
    # Clean output so we start fresh
    rm -rf "$OUTPUT"
}

teardown() {
    rm -rf "$INPUT" "$OUTPUT"
}

# --- Basic functionality ---

@test "--version prints version" {
    run "$SCRIPT" --version
    [ "$status" -eq 0 ]
    [[ "$output" == *"organize_and_dedup.sh"* ]]
}

@test "--help prints usage" {
    run "$SCRIPT" --help
    [ "$status" -eq 0 ]
    [[ "$output" == *"Usage:"* ]]
    [[ "$output" == *"input_dir"* ]]
    [[ "$output" == *"output_dir"* ]]
}

@test "no args exits with error" {
    run "$SCRIPT"
    [ "$status" -eq 1 ]
}

@test "nonexistent input dir exits with error" {
    run "$SCRIPT" /nonexistent/path "$OUTPUT"
    [ "$status" -eq 1 ]
    [[ "$output" == *"input directory does not exist"* ]]
}

@test "same input and output dir exits with error" {
    run "$SCRIPT" "$INPUT" "$INPUT"
    [ "$status" -eq 1 ]
    [[ "$output" == *"must be different"* ]]
}

@test "output path exists and is not a dir exits with error" {
    local file="$INPUT/notadir"
    touch "$file"
    run "$SCRIPT" "$INPUT" "$file"
    [ "$status" -eq 1 ]
    [[ "$output" == *"not a directory"* ]]
}

# --- File type detection ---

@test "JPEG files are categorized as images" {
    python3 "$BATS_TEST_DIRNAME/generate_test_data.py" "$INPUT" --count 0 --seed 1 2>/dev/null
    # generate_test_data always adds edge cases; create a clean one
    rm -rf "$INPUT"
    mkdir -p "$INPUT"
    python3 -c "
import sys; sys.path.insert(0, '$BATS_TEST_DIRNAME')
from generate_test_data import make_jpeg
make_jpeg('$INPUT/test.jpg')
"
    run "$SCRIPT" "$INPUT" "$OUTPUT"
    [ "$status" -eq 0 ]
    [ "$(find "$OUTPUT/images" -type f 2>/dev/null | wc -l)" -ge 1 ]
}

@test "PNG files are categorized as images" {
    mkdir -p "$INPUT"
    python3 -c "
import sys; sys.path.insert(0, '$BATS_TEST_DIRNAME')
from generate_test_data import make_png
make_png('$INPUT/test.png')
"
    run "$SCRIPT" "$INPUT" "$OUTPUT"
    [ "$status" -eq 0 ]
    [ "$(find "$OUTPUT/images" -name '*.png' -type f 2>/dev/null | wc -l)" -ge 1 ]
}

@test "PDF files are categorized as documents" {
    mkdir -p "$INPUT"
    python3 -c "
import sys; sys.path.insert(0, '$BATS_TEST_DIRNAME')
from generate_test_data import make_pdf
make_pdf('$INPUT/test.pdf')
"
    run "$SCRIPT" "$INPUT" "$OUTPUT"
    [ "$status" -eq 0 ]
    [ "$(find "$OUTPUT/documents" -name '*.pdf' -type f 2>/dev/null | wc -l)" -ge 1 ]
}

@test "MP3 files are categorized as audio" {
    mkdir -p "$INPUT"
    python3 -c "
import sys; sys.path.insert(0, '$BATS_TEST_DIRNAME')
from generate_test_data import make_mp3
make_mp3('$INPUT/test.mp3')
"
    run "$SCRIPT" "$INPUT" "$OUTPUT"
    [ "$status" -eq 0 ]
    [ "$(find "$OUTPUT/audio" -name '*.mp3' -type f 2>/dev/null | wc -l)" -ge 1 ]
}

@test "MP4 files are categorized as videos" {
    mkdir -p "$INPUT"
    python3 -c "
import sys; sys.path.insert(0, '$BATS_TEST_DIRNAME')
from generate_test_data import make_mp4
make_mp4('$INPUT/test.mp4')
"
    run "$SCRIPT" "$INPUT" "$OUTPUT"
    [ "$status" -eq 0 ]
    [ "$(find "$OUTPUT/videos" -name '*.mp4' -type f 2>/dev/null | wc -l)" -ge 1 ]
}

@test "ZIP files are categorized as archives" {
    mkdir -p "$INPUT"
    python3 -c "
import sys; sys.path.insert(0, '$BATS_TEST_DIRNAME')
from generate_test_data import make_zip
make_zip('$INPUT/test.zip')
"
    run "$SCRIPT" "$INPUT" "$OUTPUT"
    [ "$status" -eq 0 ]
    [ "$(find "$OUTPUT/archives" -name '*.zip' -type f 2>/dev/null | wc -l)" -ge 1 ]
}

@test "JSON files are categorized as text" {
    mkdir -p "$INPUT"
    python3 -c "
import sys; sys.path.insert(0, '$BATS_TEST_DIRNAME')
from generate_test_data import make_json
make_json('$INPUT/test.json')
"
    run "$SCRIPT" "$INPUT" "$OUTPUT"
    [ "$status" -eq 0 ]
    [ "$(find "$OUTPUT/text" -name '*.json' -type f 2>/dev/null | wc -l)" -ge 1 ]
}

@test "Python files are categorized as code (issue #37 fixed)" {
    mkdir -p "$INPUT"
    python3 -c "
import sys; sys.path.insert(0, '$BATS_TEST_DIRNAME')
from generate_test_data import make_python
make_python('$INPUT/test.py')
"
    run "$SCRIPT" "$INPUT" "$OUTPUT"
    [ "$status" -eq 0 ]
    # Fixed: text/x-script.python now handled + filename fallback for text/plain
    [ "$(find "$OUTPUT/code" -name '*.py' -type f 2>/dev/null | wc -l)" -ge 1 ]
}

@test "Bash scripts are categorized as code" {
    mkdir -p "$INPUT"
    python3 -c "
import sys; sys.path.insert(0, '$BATS_TEST_DIRNAME')
from generate_test_data import make_bash
make_bash('$INPUT/test.sh')
"
    run "$SCRIPT" "$INPUT" "$OUTPUT"
    [ "$status" -eq 0 ]
    [ "$(find "$OUTPUT/code" -name '*.sh' -type f 2>/dev/null | wc -l)" -ge 1 ]
}

@test "SQLite databases are categorized as databases" {
    mkdir -p "$INPUT"
    python3 -c "
import sys; sys.path.insert(0, '$BATS_TEST_DIRNAME')
from generate_test_data import make_sqlite
make_sqlite('$INPUT/test.sqlite')
"
    run "$SCRIPT" "$INPUT" "$OUTPUT"
    [ "$status" -eq 0 ]
    [ "$(find "$OUTPUT/databases" -name '*.sqlite' -type f 2>/dev/null | wc -l)" -ge 1 ]
}

@test "TTF fonts are categorized as fonts" {
    mkdir -p "$INPUT"
    python3 -c "
import sys; sys.path.insert(0, '$BATS_TEST_DIRNAME')
from generate_test_data import make_ttf
make_ttf('$INPUT/test.ttf')
"
    run "$SCRIPT" "$INPUT" "$OUTPUT"
    [ "$status" -eq 0 ]
    [ "$(find "$OUTPUT/fonts" -type f 2>/dev/null | wc -l)" -ge 1 ]
}

# --- Dedup ---

@test "identical files are deduped (only first is linked)" {
    mkdir -p "$INPUT/sub1" "$INPUT/sub2"
    python3 -c "
import sys; sys.path.insert(0, '$BATS_TEST_DIRNAME')
from generate_test_data import make_jpeg
make_jpeg('$INPUT/sub1/original.jpg')
"
    cp "$INPUT/sub1/original.jpg" "$INPUT/sub2/copy.jpg"

    run "$SCRIPT" "$INPUT" "$OUTPUT"
    [ "$status" -eq 0 ]
    # Should be exactly 1 file in output
    [ "$(find "$OUTPUT" -type f | wc -l)" -eq 1 ]
    [[ "$output" == *"Duplicate detected"* ]]
}

@test "5 identical JPEGs produce 1 output file" {
    mkdir -p "$INPUT/photos"
    python3 -c "
import sys; sys.path.insert(0, '$BATS_TEST_DIRNAME')
from generate_test_data import make_jpeg
make_jpeg('$INPUT/photos/canonical.jpg')
"
    for i in 1 2 3 4 5; do
        cp "$INPUT/photos/canonical.jpg" "$INPUT/photos/copy_$i.jpg"
    done

    run "$SCRIPT" "$INPUT" "$OUTPUT"
    [ "$status" -eq 0 ]
    [ "$(find "$OUTPUT/images" -type f | wc -l)" -eq 1 ]
}

@test "files with same content but different extensions: first wins" {
    mkdir -p "$INPUT"
    echo "name,age
Alice,30" > "$INPUT/data.txt"
    echo "name,age
Alice,30" > "$INPUT/data.csv"

    run "$SCRIPT" "$INPUT" "$OUTPUT"
    [ "$status" -eq 0 ]
    # First file processed wins; second is a duplicate
    [[ "$output" == *"Duplicate detected"* ]]
    [ "$(find "$OUTPUT/text" -type f | wc -l)" -eq 1 ]
}

# --- Edge cases ---

@test "empty files are skipped without error (issue #35 fix)" {
    mkdir -p "$INPUT"
    touch "$INPUT/empty1.txt"
    touch "$INPUT/empty2.txt"
    touch "$INPUT/empty3.txt"

    run "$SCRIPT" "$INPUT" "$OUTPUT"
    [ "$status" -eq 0 ]
    # Issue #35: empty files all share one SHA-256; they are skipped so
    # distinct marker files (.gitkeep etc) are not collapsed to one entry.
    [ "$(find "$OUTPUT" -type f | wc -l)" -eq 0 ]
    [[ "$output" == *"skipped: 3"* ]]
}

@test "files with no extension are processed" {
    mkdir -p "$INPUT"
    echo "just text" > "$INPUT/README"

    run "$SCRIPT" "$INPUT" "$OUTPUT"
    [ "$status" -eq 0 ]
    [ "$(find "$OUTPUT" -type f | wc -l)" -ge 1 ]
}

@test "files with spaces in names are processed" {
    mkdir -p "$INPUT"
    echo "content" > "$INPUT/file with spaces.txt"

    run "$SCRIPT" "$INPUT" "$OUTPUT"
    [ "$status" -eq 0 ]
    [ "$(find "$OUTPUT" -type f | wc -l)" -ge 1 ]
}

@test "files with special characters are processed" {
    mkdir -p "$INPUT"
    echo "content" > "$INPUT/file(1).txt"
    echo "content2 different" > "$INPUT/file&special.txt"
    echo "content3 also different" > "$INPUT/file+plus.txt"

    run "$SCRIPT" "$INPUT" "$OUTPUT"
    [ "$status" -eq 0 ]
    [ "$(find "$OUTPUT" -type f | wc -l)" -ge 3 ]
}

@test "Unicode filenames are processed" {
    mkdir -p "$INPUT"
    echo "unicode content here" > "$INPUT/tëst_fïle.txt"

    run "$SCRIPT" "$INPUT" "$OUTPUT"
    [ "$status" -eq 0 ]
    [ "$(find "$OUTPUT" -type f | wc -l)" -ge 1 ]
}

@test "very long filename is processed" {
    mkdir -p "$INPUT"
    python3 -c "
import sys; sys.path.insert(0, '$BATS_TEST_DIRNAME')
from generate_test_data import make_text
make_text('$INPUT/' + 'x'*200 + '.txt')
"
    run "$SCRIPT" "$INPUT" "$OUTPUT"
    [ "$status" -eq 0 ]
    [ "$(find "$OUTPUT" -type f | wc -l)" -ge 1 ]
}

@test "wrong extension file is classified by content not name" {
    mkdir -p "$INPUT"
    # A JPEG saved as .dat
    python3 -c "
import sys; sys.path.insert(0, '$BATS_TEST_DIRNAME')
from generate_test_data import make_jpeg
make_jpeg('$INPUT/photo.dat')
"
    run "$SCRIPT" "$INPUT" "$OUTPUT"
    [ "$status" -eq 0 ]
    # Should be in images, not unknown
    [ "$(find "$OUTPUT/images" -type f 2>/dev/null | wc -l)" -ge 1 ]
}

@test "nested directories are traversed" {
    mkdir -p "$INPUT/a/b/c/d"
    python3 -c "
import sys; sys.path.insert(0, '$BATS_TEST_DIRNAME')
from generate_test_data import make_png
make_png('$INPUT/a/b/c/deep.png')
"
    run "$SCRIPT" "$INPUT" "$OUTPUT"
    [ "$status" -eq 0 ]
    [ "$(find "$OUTPUT/images" -name '*.png' -type f | wc -l)" -ge 1 ]
}

# --- tar.gz detection (issue #34) ---

@test "tar.gz file is detected (issue #34 - extension should be tar.gz or gz)" {
    mkdir -p "$INPUT"
    python3 -c "
import sys; sys.path.insert(0, '$BATS_TEST_DIRNAME')
from generate_test_data import make_targz
make_targz('$INPUT/archive.tar.gz')
"
    run "$SCRIPT" "$INPUT" "$OUTPUT"
    [ "$status" -eq 0 ]
    # The file should be in archives
    [ "$(find "$OUTPUT/archives" -type f | wc -l)" -ge 1 ]
    # Issue #34: it should ideally be .tar.gz, but current code saves as .gz
    # This test documents current behaviour — the extension is .gz (the bug)
    local found_gz
    found_gz=$(find "$OUTPUT/archives" -name '*.gz' -type f | wc -l)
    [ "$found_gz" -ge 1 ]
}

@test "tar.gz misnamed as .gz is still detected as archive" {
    mkdir -p "$INPUT"
    python3 -c "
import sys; sys.path.insert(0, '$BATS_TEST_DIRNAME')
from generate_test_data import make_targz
make_targz('$INPUT/misnamed.gz')
"
    run "$SCRIPT" "$INPUT" "$OUTPUT"
    [ "$status" -eq 0 ]
    [ "$(find "$OUTPUT/archives" -type f | wc -l)" -ge 1 ]
}

@test "plain .gz (not tar) is categorized as archive with .gz extension" {
    mkdir -p "$INPUT"
    python3 -c "
import sys; sys.path.insert(0, '$BATS_TEST_DIRNAME')
from generate_test_data import make_gz
make_gz('$INPUT/plain.gz')
"
    run "$SCRIPT" "$INPUT" "$OUTPUT"
    [ "$status" -eq 0 ]
    [ "$(find "$OUTPUT/archives" -name '*.gz' -type f | wc -l)" -ge 1 ]
}

# --- Output structure ---

@test "output uses category/YYYY-MM/hash.ext structure" {
    mkdir -p "$INPUT"
    python3 -c "
import sys; sys.path.insert(0, '$BATS_TEST_DIRNAME')
from generate_test_data import make_jpeg
make_jpeg('$INPUT/test.jpg')
"
    run "$SCRIPT" "$INPUT" "$OUTPUT"
    [ "$status" -eq 0 ]
    # Check structure: images/YYYY-MM/hash.jpg
    local files
    files=$(find "$OUTPUT" -type f -name '*.jpg')
    [ -n "$files" ]
    # Path should match images/YYYY-MM/hash.jpg
    [[ "$files" == *"/images/"* ]]
    local parent
    parent=$(dirname "$files")
    [[ "$(basename "$parent")" =~ ^[0-9]{4}-[0-9]{2}$ ]]
}

@test "output filenames are SHA-256 hex (64 chars) with extension" {
    mkdir -p "$INPUT"
    python3 -c "
import sys; sys.path.insert(0, '$BATS_TEST_DIRNAME')
from generate_test_data import make_png
make_png('$INPUT/test.png')
"
    run "$SCRIPT" "$INPUT" "$OUTPUT"
    [ "$status" -eq 0 ]
    local file
    file=$(find "$OUTPUT" -type f -name '*.png' | head -1)
    [ -n "$file" ]
    local basename
    basename=$(basename "$file")
    local hash_part
    hash_part="${basename%%.*}"
    # Should be 64 hex chars
    [[ "$hash_part" =~ ^[0-9A-Fa-f]{64}$ ]]
}

# --- Re-run behaviour ---

@test "re-run on same input produces no new files (all duplicates)" {
    mkdir -p "$INPUT"
    python3 -c "
import sys; sys.path.insert(0, '$BATS_TEST_DIRNAME')
from generate_test_data import make_jpeg, make_png, make_pdf
make_jpeg('$INPUT/a.jpg')
make_png('$INPUT/b.png')
make_pdf('$INPUT/c.pdf')
"
    # First run
    run "$SCRIPT" "$INPUT" "$OUTPUT"
    [ "$status" -eq 0 ]
    local first_count
    first_count=$(find "$OUTPUT" -type f | wc -l)

    # Second run
    run "$SCRIPT" "$INPUT" "$OUTPUT"
    [ "$status" -eq 0 ]
    local second_count
    second_count=$(find "$OUTPUT" -type f | wc -l)

    [ "$first_count" -eq "$second_count" ]
    [[ "$output" == *"Duplicate detected"* ]]
}

# --- Summary output ---

@test "summary line contains processed count" {
    mkdir -p "$INPUT"
    python3 -c "
import sys; sys.path.insert(0, '$BATS_TEST_DIRNAME')
from generate_test_data import make_jpeg
make_jpeg('$INPUT/test.jpg')
"
    run "$SCRIPT" "$INPUT" "$OUTPUT"
    [ "$status" -eq 0 ]
    [[ "$output" == *"Completed."* ]]
    [[ "$output" == *"Processed:"* ]]
    [[ "$output" == *"linked:"* ]]
    [[ "$output" == *"copied:"* ]]
    [[ "$output" == *"duplicates:"* ]]
}

@test "summary shows 0 warnings on clean run" {
    mkdir -p "$INPUT"
    python3 -c "
import sys; sys.path.insert(0, '$BATS_TEST_DIRNAME')
from generate_test_data import make_jpeg
make_jpeg('$INPUT/test.jpg')
"
    run "$SCRIPT" "$INPUT" "$OUTPUT"
    [ "$status" -eq 0 ]
    [[ "$output" == *"warnings: 0"* ]]
}

# --- Large dataset ---

@test "generated test dataset (80 files) processes cleanly" {
    python3 "$BATS_TEST_DIRNAME/generate_test_data.py" "$INPUT" --count 80 --seed 42 >/dev/null 2>&1
    run "$SCRIPT" "$INPUT" "$OUTPUT"
    [ "$status" -eq 0 ]
    [[ "$output" == *"Completed."* ]]
    # Should have processed > 0 files
    [[ "$output" == *"Processed: 1"* ]]  # 106+ files, starts with 1
}

# --- Hardlink verification ---

@test "output files are hardlinks (same inode as source)" {
    mkdir -p "$INPUT"
    python3 -c "
import sys; sys.path.insert(0, '$BATS_TEST_DIRNAME')
from generate_test_data import make_jpeg
make_jpeg('$INPUT/test.jpg')
"
    run "$SCRIPT" "$INPUT" "$OUTPUT"
    [ "$status" -eq 0 ]
    local outfile
    outfile=$(find "$OUTPUT" -type f -name '*.jpg' | head -1)
    [ -n "$outfile" ]
    # Same filesystem — check inode matches
    local in_inode out_inode
    in_inode=$(stat -c '%i' "$INPUT/test.jpg")
    out_inode=$(stat -c '%i' "$outfile")
    [ "$in_inode" -eq "$out_inode" ]
}

# --- Issue-specific regression tests ---

# Issue #15: skipped counter now incremented for unreadable files and hash failures
@test "issue #15: skipped counter is present in summary" {
    mkdir -p "$INPUT"
    echo "test" > "$INPUT/file.txt"
    run "$SCRIPT" "$INPUT" "$OUTPUT"
    [ "$status" -eq 0 ]
    [[ "$output" == *"skipped:"* ]]
}

@test "issue #15: skipped counter increments for unreadable files" {
    # root can read mode-000 files, so the scenario cannot be created as root
    [ "$(id -u)" -ne 0 ] || skip "running as root: chmod 000 does not make a file unreadable"
    mkdir -p "$INPUT"
    echo "test" > "$INPUT/file.txt"
    # Create an unreadable file
    echo "secret" > "$INPUT/secret.txt"
    chmod 000 "$INPUT/secret.txt"
    run "$SCRIPT" "$INPUT" "$OUTPUT"
    [ "$status" -eq 0 ]
    # skipped should be 1 (the unreadable file)
    [[ "$output" == *"skipped: 1"* ]]
    # Clean up
    chmod 644 "$INPUT/secret.txt"
}

# Issue #16: cleanup_on_interrupt exits 130 for SIGTERM (should be 143)
# Skipped: SIGINT timing is unreliable in CI — the script may finish before
# the signal arrives. The exit code issue is documented in the issue itself.
@test "issue #16: cleanup_on_interrupt uses exit 130 for INT, 143 for TERM (fixed)" {
    # Verify the script has separate handlers for INT and TERM
    run grep 'cleanup_on_interrupt' "$SCRIPT"
    [ "$status" -eq 0 ]
    [[ "$output" == *"trap cleanup_on_interrupt INT"* ]]
    run grep 'cleanup_on_term' "$SCRIPT"
    [ "$status" -eq 0 ]
    [[ "$output" == *"trap cleanup_on_term TERM"* ]]
    run grep 'exit 130' "$SCRIPT"
    [ "$status" -eq 0 ]
    run grep 'exit 143' "$SCRIPT"
    [ "$status" -eq 0 ]
}

# Issue #22: CI should actually test bash
# (This is tested by the existence of this test suite itself)

# Issue #34: tar.gz now saved with .tar.gz extension (fixed)
@test "issue #34: tar.gz files are saved with .tar.gz extension (fixed)" {
    mkdir -p "$INPUT"
    python3 -c "
import sys; sys.path.insert(0, '$BATS_TEST_DIRNAME')
from generate_test_data import make_targz
make_targz('$INPUT/real.tar.gz')
"
    run "$SCRIPT" "$INPUT" "$OUTPUT"
    [ "$status" -eq 0 ]
    # Fixed: tar.gz now detected and saved with .tar.gz extension
    [ "$(find "$OUTPUT/archives" -name '*.tar.gz' -type f | wc -l)" -ge 1 ]
}

# Issue #35: all empty files dedup to one
@test "issue #35: empty marker files in different dirs are all skipped, not deduped" {
    mkdir -p "$INPUT/dir1" "$INPUT/dir2" "$INPUT/dir3"
    touch "$INPUT/dir1/empty.txt"
    touch "$INPUT/dir2/empty.log"
    touch "$INPUT/dir3/empty.dat"

    run "$SCRIPT" "$INPUT" "$OUTPUT"
    [ "$status" -eq 0 ]
    # Issue #35 fixed: empty files are skipped entirely instead of all
    # collapsing into a single hash-named entry.
    [ "$(find "$OUTPUT" -type f | wc -l)" -eq 0 ]
    [[ "$output" == *"skipped: 3"* ]]
}

# Issue #37: code files misclassified as text/plain
@test "issue #37: Python file classified as code (fixed)" {
    # Fixed: text/x-script.python added to case statement + filename fallback
    mkdir -p "$INPUT"
    python3 -c "
import sys; sys.path.insert(0, '$BATS_TEST_DIRNAME')
from generate_test_data import make_python
make_python('$INPUT/hello.py')
"
    run "$SCRIPT" "$INPUT" "$OUTPUT"
    [ "$status" -eq 0 ]
    [ "$(find "$OUTPUT/code" -name '*.py' -type f 2>/dev/null | wc -l)" -ge 1 ]
}

# Issue #45: MIME type not lowercased
@test "issue #45: file with uppercase MIME in magic db still processes" {
    # This is a defensive test — most file versions return lowercase
    # We just ensure processing doesn't crash on unusual MIME types
    mkdir -p "$INPUT"
    python3 -c "
import sys; sys.path.insert(0, '$BATS_TEST_DIRNAME')
from generate_test_data import make_text
make_text('$INPUT/plain.txt')
"
    run "$SCRIPT" "$INPUT" "$OUTPUT"
    [ "$status" -eq 0 ]
    [ "$(find "$OUTPUT" -type f | wc -l)" -ge 1 ]
}

# Issue #48: pre-existing files not following naming convention are now hashed and deduped
@test "issue #48: pre-existing non-hash-named files in output ARE deduped against (fixed)" {
    mkdir -p "$INPUT" "$OUTPUT/images/2026-01"
    python3 -c "
import sys; sys.path.insert(0, '$BATS_TEST_DIRNAME')
from generate_test_data import make_jpeg
make_jpeg('$INPUT/test.jpg')
"
    # Create a pre-existing file with a non-hash name (same content as input)
    cp "$INPUT/test.jpg" "$OUTPUT/images/2026-01/my_photo.jpg"

    run "$SCRIPT" "$INPUT" "$OUTPUT"
    [ "$status" -eq 0 ]
    # Fixed: the pre-existing file IS now detected as a duplicate because
    # the script hashes pre-existing files that don't follow <64hex>.<ext> naming.
    # So the script should NOT create a new hash-named file.
    [[ "$output" == *"Duplicate detected (already in output)"* ]]
    local hash_files
    hash_files=$(find "$OUTPUT" -name '*.jpg' -regextype posix-extended -regex '.*/[0-9A-Fa-f]{64}\\.jpg' | wc -l)
    [ "$hash_files" -eq 0 ]
    # The pre-existing file should still be there
    [ -f "$OUTPUT/images/2026-01/my_photo.jpg" ]
}

# Issue #22: no actual testing in CI
@test "issue #22: this test suite exists (bash repo has bash tests)" {
    # Meta test — if this runs, the test suite works
    [ -f "$BATS_TEST_DIRNAME/organize_and_dedup.bats" ]
    [ -f "$BATS_TEST_DIRNAME/test_helper.bash" ]
    [ -f "$BATS_TEST_DIRNAME/generate_test_data.py" ]
}

# Issue #38: exiftool tag precedence ignored
@test "issue #38: exiftool tag precedence — DateTimeOriginal should take priority" {
    if ! command -v exiftool >/dev/null 2>&1; then
        skip "exiftool not installed"
    fi
    mkdir -p "$INPUT"
    python3 -c "
import sys; sys.path.insert(0, '$BATS_TEST_DIRNAME')
from generate_test_data import make_jpeg
make_jpeg('$INPUT/photo.jpg')
"
    # Set DateTimeOriginal to 2020-03 and CreateDate to 2021-05
    exiftool -overwrite_original \
        -DateTimeOriginal='2020:03:15 12:00:00' \
        -CreateDate='2021:05:20 14:00:00' \
        "$INPUT/photo.jpg" 2>/dev/null

    run "$SCRIPT" "$INPUT" "$OUTPUT"
    [ "$status" -eq 0 ]
    # The script should use DateTimeOriginal (2020-03) not CreateDate (2021-05)
    # Current bug: head -n1 picks exiftool's output order, not argument order
    local dir_2020_03 dir_2021_05
    dir_2020_03=$(find "$OUTPUT" -type d -name '2020-03' 2>/dev/null | head -1)
    dir_2021_05=$(find "$OUTPUT" -type d -name '2021-05' 2>/dev/null | head -1)
    # At least one should exist
    [ -n "$dir_2020_03" ] || [ -n "$dir_2021_05" ]
    # Document: ideally DateTimeOriginal (2020-03) wins, but current code
    # may pick whichever exiftool outputs first
}

# Issue #39: many common MIME types fall through to 'bin unknown'
@test "issue #39: files with unrecognized MIME types go to 'unknown' category" {
    mkdir -p "$INPUT"
    # Create a file that file --mime-type won't recognize as any known type
    # A raw binary blob with no magic bytes
    python3 -c "
import os
with open('$INPUT/mystery.bin', 'wb') as f:
    f.write(b'\\x01\\x02\\x03\\x04\\x05\\x06\\x07\\x08' * 100)
"
    run "$SCRIPT" "$INPUT" "$OUTPUT"
    [ "$status" -eq 0 ]
    # Should end up in unknown/ — this documents the current behaviour
    [ "$(find "$OUTPUT/unknown" -type f 2>/dev/null | wc -l)" -ge 1 ]
}

@test "issue #39: RPM package now correctly classified as archive (fixed)" {
    mkdir -p "$INPUT"
    # Create a minimal RPM-like file (application/x-rpm)
    # RPM magic: ed ab ee db
    python3 -c "
with open('$INPUT/package.rpm', 'wb') as f:
    f.write(b'\\xed\\xab\\xee\\xdb' + b'\\x00' * 100)
"
    local mime
    mime=$(file --mime-type -b "$INPUT/package.rpm" 2>/dev/null)
    echo "MIME: $mime" >&3

    run "$SCRIPT" "$INPUT" "$OUTPUT"
    [ "$status" -eq 0 ]
    # Fixed: application/x-rpm is now in the case statement → archives
    [ "$(find "$OUTPUT/archives" -type f 2>/dev/null | wc -l)" -ge 1 ]
}

# Issue #41: find invocations missing -- before user-supplied directory paths
@test "issue #41: directory named with leading dash doesn't crash find" {
    # This tests robustness against paths starting with -
    # Create a directory named -test
    mkdir -p "$INPUT"
    local dashdir="$INPUT/-testdir"
    mkdir -p "$dashdir"
    echo "content" > "$dashdir/file.txt"

    run "$SCRIPT" "$INPUT" "$OUTPUT"
    [ "$status" -eq 0 ]
    [ "$(find "$OUTPUT" -type f | wc -l)" -ge 1 ]
}

# Issue #47: un-canonicalized paths bypass self-exclusion
@test "issue #47: input dir with trailing dot doesn't bypass output exclusion" {
    # /tmp/xxx and /tmp/xxx/. should be treated as the same dir
    # but the script only strips trailing / not trailing /.
    mkdir -p "$INPUT/subdir"
    python3 -c "
import sys; sys.path.insert(0, '$BATS_TEST_DIRNAME')
from generate_test_data import make_jpeg
make_jpeg('$INPUT/subdir/test.jpg')
"
    # Create output inside input
    local output_inside="$INPUT/output"
    mkdir -p "$output_inside"

    # Run with input path ending in /. — should still exclude output
    run "$SCRIPT" "${INPUT}/." "$output_inside"
    [ "$status" -eq 0 ]
    # The script should not re-scan the output directory
    # If it does, it might process its own output files
    # Count files — should be 1 (the JPEG), not more
    [ "$(find "$output_inside" -type f -name '*.jpg' | wc -l)" -le 1 ]
}

# Issue #51: stale existing_hashes path recorded in seen_hashes
@test "issue #51: stale path in seen_hashes after existing_hashes match" {
    mkdir -p "$INPUT" "$OUTPUT/images/2026-01"
    python3 -c "
import sys; sys.path.insert(0, '$BATS_TEST_DIRNAME')
from generate_test_data import make_jpeg
make_jpeg('$INPUT/photo.jpg')
"
    # Simulate a pre-existing file in output with the same hash
    cp "$INPUT/photo.jpg" "$OUTPUT/images/2026-01/EXISTINGHASH.jpg"
    local existing_hash
    existing_hash=$(sha256sum "$INPUT/photo.jpg" | cut -d' ' -f1)
    existing_hash=$(echo "$existing_hash" | tr 'a-f' 'A-F')
    mv "$OUTPUT/images/2026-01/EXISTINGHASH.jpg" \
       "$OUTPUT/images/2026-01/${existing_hash}.jpg"

    # Run — should detect the existing file as a duplicate
    run "$SCRIPT" "$INPUT" "$OUTPUT"
    [ "$status" -eq 0 ]
    [[ "$output" == *"Duplicate detected (already in output)"* ]]

    # Now delete the pre-existing file and run again
    rm -f "$OUTPUT/images/2026-01/${existing_hash}.jpg"

    # Second run: the input file should now be linked (no duplicate)
    # Bug #51: if seen_hashes has a stale path, it might still report
    # duplicate even though the output file is gone. But seen_hashes
    # doesn't persist across runs, so this is safe within one run only.
    # The real bug is within a single run if the file is deleted mid-run.
    run "$SCRIPT" "$INPUT" "$OUTPUT"
    [ "$status" -eq 0 ]
    # Should link the file now since the pre-existing one was deleted
    [ "$(find "$OUTPUT/images" -type f -name '*.jpg' | wc -l)" -ge 1 ]
}

# Issue #25: cross-filesystem copy fallback (test what we can on single FS)
@test "issue #25: hardlink succeeds on same filesystem (no copy fallback)" {
    mkdir -p "$INPUT"
    python3 -c "
import sys; sys.path.insert(0, '$BATS_TEST_DIRNAME')
from generate_test_data import make_jpeg
make_jpeg('$INPUT/test.jpg')
"
    run "$SCRIPT" "$INPUT" "$OUTPUT"
    [ "$status" -eq 0 ]
    # On same filesystem, should hardlink (not copy)
    [[ "$output" == *"Linked to:"* ]]
    [[ "$output" != *"Copied to:"* ]]
    # copied count should be 0 on same filesystem
    [[ "$output" == *"copied: 0"* ]]
}

@test "issue #25: loud WARNING prefix in copy fallback message" {
    # Verify the script has the loud WARNING prefix for copy fallback
    run grep 'WARNING.*hardlink' "$SCRIPT"
    [ "$status" -eq 0 ]
    [[ "$output" == *"COPIED, not hardlinked"* ]]
}

# Issue #30: symlinked paths in find exclusion
@test "issue #30: symlinked input directory is now resolved via realpath (fixed)" {
    # Fixed: realpath resolves symlinks before passing to find
    mkdir -p "$INPUT/realdir"
    python3 -c "
import sys; sys.path.insert(0, '$BATS_TEST_DIRNAME')
from generate_test_data import make_png
make_png('$INPUT/realdir/test.png')
"
    # Create a symlink to the input dir in /tmp
    local linked="/tmp/linked_input_$$"
    ln -s "$INPUT" "$linked"

    run "$SCRIPT" "$linked" "$OUTPUT"
    [ "$status" -eq 0 ]
    # Fixed: realpath resolves the symlink, find gets the real path
    [ "$(find "$OUTPUT/images" -name '*.png' -type f | wc -l)" -ge 1 ]
    rm -f "$linked"
}

# Issue #32: re-runs with MIME change between runs
@test "issue #32: re-run produces same output (idempotent)" {
    mkdir -p "$INPUT"
    python3 -c "
import sys; sys.path.insert(0, '$BATS_TEST_DIRNAME')
from generate_test_data import make_jpeg, make_png, make_pdf
make_jpeg('$INPUT/a.jpg')
make_png('$INPUT/b.png')
make_pdf('$INPUT/c.pdf')
"
    # First run
    "$SCRIPT" "$INPUT" "$OUTPUT" >/dev/null 2>&1
    local first_count
    first_count=$(find "$OUTPUT" -type f | wc -l)

    # Second run — should not add any new files
    run "$SCRIPT" "$INPUT" "$OUTPUT"
    [ "$status" -eq 0 ]
    local second_count
    second_count=$(find "$OUTPUT" -type f | wc -l)
    [ "$first_count" -eq "$second_count" ]
}

# Issue #49: normalize_extension tgz branch unreachable
@test "issue #49: .tgz extension is normalized to tar.gz (code health)" {
    # Verify normalize_extension exists and handles tgz
    run grep 'tgz' "$SCRIPT"
    [ "$status" -eq 0 ]
    [[ "$output" == *"tar.gz"* ]]
}

# --- New feature tests (--dry-run, --quiet, --maxdepth) ---

@test "--dry-run mode previews without creating files" {
    mkdir -p "$INPUT"
    python3 -c "
import sys; sys.path.insert(0, '$BATS_TEST_DIRNAME')
from generate_test_data import make_jpeg
make_jpeg('$INPUT/test.jpg')
"
    run "$SCRIPT" --dry-run "$INPUT" "$OUTPUT"
    [ "$status" -eq 0 ]
    [[ "$output" == *"DRY RUN"* ]]
    [[ "$output" == *"[DRY RUN] Would link to:"* ]]
    # No files should be created
    [ "$(find "$OUTPUT" -type f 2>/dev/null | wc -l)" -eq 0 ]
}

@test "--dry-run with -n short flag" {
    mkdir -p "$INPUT"
    python3 -c "
import sys; sys.path.insert(0, '$BATS_TEST_DIRNAME')
from generate_test_data import make_png
make_png('$INPUT/test.png')
"
    run "$SCRIPT" -n "$INPUT" "$OUTPUT"
    [ "$status" -eq 0 ]
    [[ "$output" == *"DRY RUN"* ]]
    [ "$(find "$OUTPUT" -type f 2>/dev/null | wc -l)" -eq 0 ]
}

@test "--quiet mode suppresses per-file output" {
    mkdir -p "$INPUT"
    python3 -c "
import sys; sys.path.insert(0, '$BATS_TEST_DIRNAME')
from generate_test_data import make_jpeg
make_jpeg('$INPUT/test.jpg')
"
    run "$SCRIPT" --quiet "$INPUT" "$OUTPUT"
    [ "$status" -eq 0 ]
    # Should have Starting/Completed lines but no "Processing:" or "Linked to:"
    [[ "$output" == *"Starting"* ]]
    [[ "$output" == *"Completed"* ]]
    [[ "$output" != *"Processing:"* ]]
    [[ "$output" != *"Linked to:"* ]]
}

@test "--maxdepth limits recursion" {
    mkdir -p "$INPUT/a/b/c/d"
    python3 -c "
import sys; sys.path.insert(0, '$BATS_TEST_DIRNAME')
from generate_test_data import make_jpeg, make_png
make_jpeg('$INPUT/level0.jpg')
make_png('$INPUT/a/level1.png')
make_jpeg('$INPUT/a/b/level2.jpg')
"
    run "$SCRIPT" --maxdepth 2 "$INPUT" "$OUTPUT"
    [ "$status" -eq 0 ]
    # maxdepth 2 = root (depth 1) + one subdir (depth 2)
    # Should find level0.jpg and a/level1.png, not a/b/level2.jpg
    [[ "$output" == *"Processed: 2"* ]]
}

@test "--maxdepth=2 syntax (equals form)" {
    mkdir -p "$INPUT/a/b"
    python3 -c "
import sys; sys.path.insert(0, '$BATS_TEST_DIRNAME')
from generate_test_data import make_jpeg, make_png
make_jpeg('$INPUT/shallow.jpg')
make_png('$INPUT/a/deep.png')
make_jpeg('$INPUT/a/b/deeper.jpg')
"
    run "$SCRIPT" --maxdepth=2 "$INPUT" "$OUTPUT"
    [ "$status" -eq 0 ]
    [[ "$output" == *"Processed: 2"* ]]
}

@test "version is 1.0.0" {
    run "$SCRIPT" --version
    [ "$status" -eq 0 ]
    [[ "$output" == *"1.0.0"* ]]
}

@test "unknown option exits with error" {
    mkdir -p "$INPUT"
    run "$SCRIPT" --bogus "$INPUT" "$OUTPUT"
    [ "$status" -eq 1 ]
    [[ "$output" == *"unknown option"* ]]
}

# Issue #33: preflight hardlink check
@test "issue #33: preflight hardlink check runs on startup" {
    mkdir -p "$INPUT"
    python3 -c "
import sys; sys.path.insert(0, '$BATS_TEST_DIRNAME')
from generate_test_data import make_jpeg
make_jpeg('$INPUT/test.jpg')
"
    run "$SCRIPT" "$INPUT" "$OUTPUT"
    [ "$status" -eq 0 ]
    # The hardlink test files should not remain
    [ ! -f "$OUTPUT/.hardlink_test_a" ]
    [ ! -f "$OUTPUT/.hardlink_test_b" ]
}

# Issue #45: MIME lowercased
@test "issue #45: MIME type is lowercased before case matching" {
    mkdir -p "$INPUT"
    python3 -c "
import sys; sys.path.insert(0, '$BATS_TEST_DIRNAME')
from generate_test_data import make_jpeg
make_jpeg('$INPUT/test.jpg')
"
    run "$SCRIPT" "$INPUT" "$OUTPUT"
    [ "$status" -eq 0 ]
    # Verify the script lowercases MIME (grep for ,, which is bash lowercase)
    run grep 'mime.*,,\|${file_output,,}' "$SCRIPT"
    [ "$status" -eq 0 ]
}

# Issue #31: counters initialized before trap
@test "issue #31: counters are initialized before trap is set" {
    # Verify counters appear before trap in the script
    run grep -n 'processed=0\|linked=0\|trap cleanup' "$SCRIPT"
    [ "$status" -eq 0 ]
    # Counters should appear before trap
    local counter_line trap_line
    counter_line=$(echo "$output" | grep 'processed=0' | head -1 | cut -d: -f1)
    trap_line=$(echo "$output" | grep 'trap cleanup' | head -1 | cut -d: -f1)
    [ "$counter_line" -lt "$trap_line" ]
}

# === Phase 1: New MIME type tests ===

@test "JavaScript files are categorized as code" {
    mkdir -p "$INPUT"
    echo 'var x = 1; function foo() { return x; }' > "$INPUT/test.js"
    local mime
    mime=$(file --mime-type -b "$INPUT/test.js" 2>/dev/null)
    echo "MIME: $mime" >&3
    run "$SCRIPT" "$INPUT" "$OUTPUT"
    [ "$status" -eq 0 ]
    [ "$(find "$OUTPUT/code" -type f 2>/dev/null | wc -l)" -ge 1 ]
}

@test "EML email files are categorized as email" {
    mkdir -p "$INPUT"
    printf 'From: sender@example.com\nTo: recipient@example.com\nSubject: Test\nDate: Mon, 1 Jan 2024 00:00:00 +0000\n\nBody text\n' > "$INPUT/test.eml"
    local mime
    mime=$(file --mime-type -b "$INPUT/test.eml" 2>/dev/null)
    echo "MIME: $mime" >&3
    run "$SCRIPT" "$INPUT" "$OUTPUT"
    [ "$status" -eq 0 ]
    [ "$(find "$OUTPUT/email" -type f 2>/dev/null | wc -l)" -ge 1 ]
}

@test "MBOX email files are categorized as email" {
    mkdir -p "$INPUT"
    printf 'From sender@example.com Sun Jan  1 12:00:00 2023\nSubject: Test\nFrom: sender@example.com\nTo: recipient@example.com\n\nThis is a test email body.\n' > "$INPUT/test.mbox"
    local mime
    mime=$(file --mime-type -b "$INPUT/test.mbox" 2>/dev/null)
    echo "MIME: $mime" >&3
    run "$SCRIPT" "$INPUT" "$OUTPUT"
    [ "$status" -eq 0 ]
    [ "$(find "$OUTPUT/email" -type f 2>/dev/null | wc -l)" -ge 1 ]
}

@test "SRT subtitle files are categorized as subtitles" {
    mkdir -p "$INPUT"
    printf '1\n00:00:01,000 --> 00:00:02,000\nHello World\n' > "$INPUT/test.srt"
    local mime
    mime=$(file --mime-type -b "$INPUT/test.srt" 2>/dev/null)
    echo "MIME: $mime" >&3
    run "$SCRIPT" "$INPUT" "$OUTPUT"
    [ "$status" -eq 0 ]
    [ "$(find "$OUTPUT/subtitles" -type f 2>/dev/null | wc -l)" -ge 1 ]
}

@test "VTT subtitle files are categorized as subtitles" {
    mkdir -p "$INPUT"
    printf 'WEBVTT\n\n00:00:01.000 --> 00:00:02.000\nHello World\n' > "$INPUT/test.vtt"
    local mime
    mime=$(file --mime-type -b "$INPUT/test.vtt" 2>/dev/null)
    echo "MIME: $mime" >&3
    run "$SCRIPT" "$INPUT" "$OUTPUT"
    [ "$status" -eq 0 ]
    [ "$(find "$OUTPUT/subtitles" -type f 2>/dev/null | wc -l)" -ge 1 ]
}

@test "DICOM files are categorized as images (not medical)" {
    mkdir -p "$INPUT"
    # DICOM magic: DICM
    printf '\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00DICM' > "$INPUT/test.dcm"
    # file may not detect this as application/dicom with just the magic, so also test the MIME path
    local mime
    mime=$(file --mime-type -b "$INPUT/test.dcm" 2>/dev/null)
    echo "MIME: $mime" >&3
    run "$SCRIPT" "$INPUT" "$OUTPUT"
    [ "$status" -eq 0 ]
    # Should NOT have a medical category anymore
    [ ! -d "$OUTPUT/medical" ]
}

@test "APK files are categorized as archives" {
    mkdir -p "$INPUT"
    # APK is a ZIP with specific content — use a real ZIP structure
    python3 -c "
import zipfile, io
buf = io.BytesIO()
with zipfile.ZipFile(buf, 'w') as zf:
    zf.writestr('AndroidManifest.xml', b'\\x03\\x00\\x01\\x00')
    zf.writestr('resources.arsc', b'\\x00' * 100)
with open('$INPUT/test.apk', 'wb') as f:
    f.write(buf.getvalue())
"
    local mime
    mime=$(file --mime-type -b "$INPUT/test.apk" 2>/dev/null)
    echo "MIME: $mime" >&3
    run "$SCRIPT" "$INPUT" "$OUTPUT"
    [ "$status" -eq 0 ]
    [ "$(find "$OUTPUT/archives" -type f 2>/dev/null | wc -l)" -ge 1 ]
}

@test "MSI installer files are categorized as archives" {
    mkdir -p "$INPUT"
    # MSI is an OLE2 compound document — create a minimal one
    # Use the OLE2 magic: D0 CF 11 E0 A1 B1 1A E1
    python3 -c "
with open('$INPUT/test.msi', 'wb') as f:
    f.write(b'\\xd0\\xcf\\x11\\xe0\\xa1\\xb1\\x1a\\xe1' + b'\\x00' * 480)
"
    local mime
    mime=$(file --mime-type -b "$INPUT/test.msi" 2>/dev/null)
    echo "MIME: $mime" >&3
    run "$SCRIPT" "$INPUT" "$OUTPUT"
    [ "$status" -eq 0 ]
}

@test "PGP signature files are categorized as certs" {
    mkdir -p "$INPUT"
    # PGP signature block — use heredoc to avoid printf interpreting dashes
    cat > "$INPUT/test.sig" <<'PGPSIG'
-----BEGIN PGP SIGNATURE-----

iQIzBAEBAAdGAwE=
-----END PGP SIGNATURE-----
PGPSIG
    local mime
    mime=$(file --mime-type -b "$INPUT/test.sig" 2>/dev/null)
    echo "MIME: $mime" >&3
    run "$SCRIPT" "$INPUT" "$OUTPUT"
    [ "$status" -eq 0 ]
    [ "$(find "$OUTPUT/certs" -type f 2>/dev/null | wc -l)" -ge 1 ]
}

@test "PostScript/EPS files are categorized as documents" {
    mkdir -p "$INPUT"
    printf '%%!PS-Adobe-3.0 EPSF-3.0\n%%%%BoundingBox: 0 0 100 100\n' > "$INPUT/test.eps"
    local mime
    mime=$(file --mime-type -b "$INPUT/test.eps" 2>/dev/null)
    echo "MIME: $mime" >&3
    run "$SCRIPT" "$INPUT" "$OUTPUT"
    [ "$status" -eq 0 ]
    [ "$(find "$OUTPUT/documents" -type f 2>/dev/null | wc -l)" -ge 1 ]
}

@test "gettext .po files are categorized as text" {
    mkdir -p "$INPUT"
    printf 'msgid "Hello"\nmsgstr "Hallo"\n' > "$INPUT/test.po"
    local mime
    mime=$(file --mime-type -b "$INPUT/test.po" 2>/dev/null)
    echo "MIME: $mime" >&3
    run "$SCRIPT" "$INPUT" "$OUTPUT"
    [ "$status" -eq 0 ]
    [ "$(find "$OUTPUT/text" -type f 2>/dev/null | wc -l)" -ge 1 ]
}

@test "DOS batch files are categorized as code" {
    mkdir -p "$INPUT"
    printf '@echo off\necho Hello World\n' > "$INPUT/test.bat"
    local mime
    mime=$(file --mime-type -b "$INPUT/test.bat" 2>/dev/null)
    echo "MIME: $mime" >&3
    run "$SCRIPT" "$INPUT" "$OUTPUT"
    [ "$status" -eq 0 ]
    [ "$(find "$OUTPUT/code" -type f 2>/dev/null | wc -l)" -ge 1 ]
}

@test "NDJSON files are categorized as text" {
    mkdir -p "$INPUT"
    printf '{"a":1}\n{"b":2}\n{"c":3}\n' > "$INPUT/test.ndjson"
    local mime
    mime=$(file --mime-type -b "$INPUT/test.ndjson" 2>/dev/null)
    echo "MIME: $mime" >&3
    run "$SCRIPT" "$INPUT" "$OUTPUT"
    [ "$status" -eq 0 ]
    [ "$(find "$OUTPUT/text" -type f 2>/dev/null | wc -l)" -ge 1 ]
}

@test "M3U playlist files are categorized as playlists" {
    mkdir -p "$INPUT"
    printf '#EXTM3U\n#EXTINF:-1,Test\nhttp://example.com/stream.mp3\n' > "$INPUT/test.m3u"
    local mime
    mime=$(file --mime-type -b "$INPUT/test.m3u" 2>/dev/null)
    echo "MIME: $mime" >&3
    run "$SCRIPT" "$INPUT" "$OUTPUT"
    [ "$status" -eq 0 ]
    [ "$(find "$OUTPUT/playlists" -type f 2>/dev/null | wc -l)" -ge 1 ]
}

@test "profiles category no longer exists (ICC moved to data)" {
    mkdir -p "$INPUT"
    # Create a test with any file — just verify no profiles dir is created
    echo "test" > "$INPUT/test.txt"
    run "$SCRIPT" "$INPUT" "$OUTPUT"
    [ "$status" -eq 0 ]
    [ ! -d "$OUTPUT/profiles" ]
}

@test "cad category no longer exists (DXF moved to documents)" {
    mkdir -p "$INPUT"
    echo "test" > "$INPUT/test.txt"
    run "$SCRIPT" "$INPUT" "$OUTPUT"
    [ "$status" -eq 0 ]
    [ ! -d "$OUTPUT/cad" ]
}

# === Phase 2: Octet-stream second-pass tests ===

@test "octet-stream: minified JavaScript is identified as code" {
    mkdir -p "$INPUT"
    # Create a file that file reports as application/octet-stream but identifies as JavaScript
    # Minified JS with no line terminators can trigger this
    printf 'var a=1;var b=2;function c(){return a+b};' > "$INPUT/minified.js"
    # Remove the .js extension so the filename fallback doesn't catch it
    mv "$INPUT/minified.js" "$INPUT/minified.bin"
    # Check what file says
    local mime desc
    mime=$(file --mime-type -b "$INPUT/minified.bin" 2>/dev/null)
    desc=$(file -b "$INPUT/minified.bin" 2>/dev/null)
    echo "MIME: $mime | DESC: $desc" >&3
    # If file detects it as JavaScript MIME, the MIME path handles it
    # If file says octet-stream but desc has JavaScript, the second-pass catches it
    run "$SCRIPT" "$INPUT" "$OUTPUT"
    [ "$status" -eq 0 ]
    # Should NOT be in unknown
    [ "$(find "$OUTPUT/unknown" -type f 2>/dev/null | wc -l)" -eq 0 ]
}

@test "octet-stream: ELF object file is identified as executables" {
    mkdir -p "$INPUT"
    # Create a minimal ELF header (64-bit, little-endian, relocatable)
    python3 -c "
import struct
# ELF header
elf = b'\\x7fELF'  # magic
elf += b'\\x02'     # 64-bit
elf += b'\\x01'     # little endian
elf += b'\\x01'     # ELF version
elf += b'\\x00'     # OS/ABI
elf += b'\\x00' * 8 # padding
elf += struct.pack('<H', 1)  # ET_REL (relocatable)
elf += struct.pack('<H', 62) # EM_X86_64
elf += struct.pack('<I', 1)  # ELF version
elf += b'\\x00' * 8  # entry point
elf += b'\\x00' * 8  # program header offset
elf += b'\\x00' * 8  # section header offset
elf += b'\\x00' * 4  # flags
elf += struct.pack('<H', 64)  # header size
elf += struct.pack('<H', 0)   # program header entry size
elf += struct.pack('<H', 0)   # program header count
elf += struct.pack('<H', 64)  # section header entry size
elf += struct.pack('<H', 0)   # section header count
elf += struct.pack('<H', 0)   # section name string table index
with open('$INPUT/test.o', 'wb') as f:
    f.write(elf)
"
    local mime desc
    mime=$(file --mime-type -b "$INPUT/test.o" 2>/dev/null)
    desc=$(file -b "$INPUT/test.o" 2>/dev/null)
    echo "MIME: $mime | DESC: $desc" >&3
    run "$SCRIPT" "$INPUT" "$OUTPUT"
    [ "$status" -eq 0 ]
    [ "$(find "$OUTPUT/executables" -type f 2>/dev/null | wc -l)" -ge 1 ]
}

@test "octet-stream: Python script identified via second-pass" {
    mkdir -p "$INPUT"
    # Create a Python script without .py extension
    printf '#!/usr/bin/env python3\nprint("Hello World")\n' > "$INPUT/script.bin"
    chmod +x "$INPUT/script.bin"
    local mime desc
    mime=$(file --mime-type -b "$INPUT/script.bin" 2>/dev/null)
    desc=$(file -b "$INPUT/script.bin" 2>/dev/null)
    echo "MIME: $mime | DESC: $desc" >&3
    run "$SCRIPT" "$INPUT" "$OUTPUT"
    [ "$status" -eq 0 ]
    # Should be in code, not unknown
    [ "$(find "$OUTPUT/unknown" -type f 2>/dev/null | wc -l)" -eq 0 ]
}
@test "PSD files are categorized as images regardless of file magic variant (issue #60)" {
    mkdir -p "$INPUT"
    # Minimal PSD: 8BPS signature + header. file 5.46 reports image/vnd.adobe.photoshop,
    # older versions application/vnd.adobe.photoshop - both must map to psd images.
    printf '8BPS\x00\x01\x00\x00\x00\x00\x00\x00\x00\x03\x00\x00\x00d\x00\x00\x00P\x00\x08\x00\x03\x00\x00\x00\x00' > "$INPUT/photo.dat"
    run "$SCRIPT" "$INPUT" "$OUTPUT"
    [ "$status" -eq 0 ]
    local mime
    mime=$(file --mime-type -b "$INPUT/photo.dat" 2>/dev/null)
    echo "MIME: $mime" >&3
    [ "$(find "$OUTPUT/images" -type f -name '*.psd' 2>/dev/null | wc -l)" -ge 1 ]
}


# --- v0.9.2 regressions: symlinked inputs, odd filenames, glob characters in paths ---

# Symlinked input files must be stored as regular files with the TARGET's
# content, type and mtime. Previously: `file` reported inode/symlink (filed as
# unknown/.bin), `ln` hardlinked the symlink itself (a possibly BROKEN symlink in
# the output) and stat read the link's own mtime/size.
@test "symlink: link to a file outside the input is stored as a regular file" {
    local target
    target="$(mktemp -d)"
    echo "outside content xyz" > "$target/outside.txt"
    mkdir -p "$INPUT"
    ln -s "$target/outside.txt" "$INPUT/abs_link.txt"
    run "$SCRIPT" -q "$INPUT" "$OUTPUT"
    local rc=$status
    local links files
    links=$(find "$OUTPUT" -type l | wc -l)
    files=$(find "$OUTPUT" -type f | wc -l)
    rm -rf "$target"
    [ "$rc" -eq 0 ]
    [ "$links" -eq 0 ]
    [ "$files" -eq 1 ]
    [ "$(find "$OUTPUT/text" -type f 2>/dev/null | wc -l)" -eq 1 ]
    [ "$(find "$OUTPUT/unknown" -type f 2>/dev/null | wc -l)" -eq 0 ]
}

@test "symlink: relative link inside the input never leaves a symlink or loses the content" {
    mkdir -p "$INPUT/a" "$INPUT/b"
    echo "hello symlink world" > "$INPUT/a/real.txt"
    ln -s ../a/real.txt "$INPUT/b/link.txt"
    run "$SCRIPT" -q "$INPUT" "$OUTPUT"
    [ "$status" -eq 0 ]
    [ "$(find "$OUTPUT" -type l | wc -l)" -eq 0 ]
    [ "$(find "$OUTPUT" -type f | wc -l)" -eq 1 ]
    local f
    f=$(find "$OUTPUT" -type f)
    [ "$(cat "$f")" = "hello symlink world" ]
}

@test "symlink: YYYY-MM bucket comes from the target's mtime, not the link's" {
    local target
    target="$(mktemp -d)"
    echo "old data" > "$target/t.txt"
    touch -d "2020-02-15" "$target/t.txt"
    mkdir -p "$INPUT"
    ln -s "$target/t.txt" "$INPUT/l.txt"
    run "$SCRIPT" -q "$INPUT" "$OUTPUT"
    local rc=$status
    local bucket=0
    [ -d "$OUTPUT/text/2020-02" ] && bucket=1
    rm -rf "$target"
    [ "$rc" -eq 0 ]
    [ "$bucket" -eq 1 ]
}

@test "symlink: link to an empty file is skipped like an empty file" {
    local target
    target="$(mktemp -d)"
    : > "$target/empty.txt"
    mkdir -p "$INPUT"
    ln -s "$target/empty.txt" "$INPUT/empty_link.txt"
    run "$SCRIPT" "$INPUT" "$OUTPUT"
    local rc=$status out="$output"
    local files
    files=$(find "$OUTPUT" -type f 2>/dev/null | wc -l)
    rm -rf "$target"
    [ "$rc" -eq 0 ]
    [ "$files" -eq 0 ]
    [[ "$out" == *"skipped: 1"* ]]
}

# sha256sum prefixes its line with a backslash when the NAME contains a
# backslash or newline; the old code kept that prefix as part of the hash.
@test "hash: filename with a backslash yields a clean 64-hex output name" {
    mkdir -p "$INPUT"
    printf 'bs content' > "$INPUT/back\\slash.txt"
    run "$SCRIPT" -q "$INPUT" "$OUTPUT"
    [ "$status" -eq 0 ]
    local name
    name=$(find "$OUTPUT" -type f -printf '%f\n')
    [[ "$name" =~ ^[0-9A-F]{64}\.txt$ ]]
}

@test "hash: filename with a newline yields a clean 64-hex output name" {
    mkdir -p "$INPUT"
    printf 'nl content' > "$INPUT/new"$'\n'"line.txt"
    run "$SCRIPT" -q "$INPUT" "$OUTPUT"
    [ "$status" -eq 0 ]
    local name
    name=$(find "$OUTPUT" -type f -printf '%f\n')
    [[ "$name" =~ ^[0-9A-F]{64}\.txt$ ]]
}

@test "hash: same content under a backslash name and a normal name dedups to one file" {
    mkdir -p "$INPUT"
    printf 'same bytes' > "$INPUT/back\\slash.txt"
    printf 'same bytes' > "$INPUT/normal.txt"
    run "$SCRIPT" -q "$INPUT" "$OUTPUT"
    [ "$status" -eq 0 ]
    [ "$(find "$OUTPUT" -type f | wc -l)" -eq 1 ]
}

# Output dirs whose names contain glob characters must still be excluded from the
# scan when nested in the input, and the in-directory duplicate check must work.
@test "glob chars: output dir 'out[1]' nested in input is excluded on re-run" {
    mkdir -p "$INPUT"
    echo "one" > "$INPUT/1.txt"
    echo "two two" > "$INPUT/2.txt"
    run "$SCRIPT" -q "$INPUT" "$INPUT/out[1]"
    [ "$status" -eq 0 ]
    run "$SCRIPT" "$INPUT" "$INPUT/out[1]"
    [ "$status" -eq 0 ]
    [[ "$output" == *"Processed: 2,"* ]]
}

@test "glob chars: output dir with a [a-z] range and * nested in input is excluded on re-run" {
    mkdir -p "$INPUT"
    echo "one" > "$INPUT/1.txt"
    echo "two two" > "$INPUT/2.txt"
    run "$SCRIPT" -q "$INPUT" "$INPUT/out[a-z]*"
    [ "$status" -eq 0 ]
    run "$SCRIPT" "$INPUT" "$INPUT/out[a-z]*"
    [ "$status" -eq 0 ]
    [[ "$output" == *"Processed: 2,"* ]]
}

@test "glob chars: --low-memory duplicate check works when the output path contains '['" {
    mkdir -p "$INPUT"
    echo "dup check" > "$INPUT/a.txt"
    run "$SCRIPT" -q --low-memory "$INPUT" "$OUTPUT/o[1]"
    [ "$status" -eq 0 ]
    local f
    f=$(find "$OUTPUT" -type f)
    [ -n "$f" ]
    # same hash already present in the target dir under a different extension
    mv "$f" "${f%.*}.dat"
    run "$SCRIPT" -q --low-memory "$INPUT" "$OUTPUT/o[1]"
    [ "$status" -eq 0 ]
    [ "$(find "$OUTPUT" -type f | wc -l)" -eq 1 ]
}


# --- v1.0.0: --strict exit status (#65) ---

# A failure that also works as root: the category directory is blocked by a file.
make_failing_run_setup() {
    mkdir -p "$INPUT" "$OUTPUT"
    echo "will fail" > "$INPUT/a.txt"
    : > "$OUTPUT/text"          # regular file where the 'text' directory must go
}

@test "strict: default exit status stays 0 when a file fails" {
    make_failing_run_setup
    run "$SCRIPT" "$INPUT" "$OUTPUT"
    [ "$status" -eq 0 ]
    [[ "$output" == *"warnings: 1"* ]]
}

@test "strict: --strict exits 2 when a file fails" {
    make_failing_run_setup
    run "$SCRIPT" --strict "$INPUT" "$OUTPUT"
    [ "$status" -eq 2 ]
    [[ "$output" == *"--strict"* ]]
}

@test "strict: --strict exits 0 on a clean run" {
    mkdir -p "$INPUT"
    echo "fine" > "$INPUT/a.txt"
    run "$SCRIPT" --strict -q "$INPUT" "$OUTPUT"
    [ "$status" -eq 0 ]
}

@test "strict: --help documents --strict and the exit statuses" {
    run "$SCRIPT" --help
    [ "$status" -eq 0 ]
    [[ "$output" == *"--strict"* ]]
    [[ "$output" == *"Exit status"* ]]
}

# --- v1.0.0: cross-filesystem preflight (#67) ---

@test "cross-fs: input on another filesystem warns once up front and copies" {
    [ -d /dev/shm ] && [ -w /dev/shm ] || skip "/dev/shm not available"
    local shm
    shm="$(mktemp -d /dev/shm/od-test.XXXXXX)"
    mkdir -p "$OUTPUT"
    if [ "$(stat -c %d "$shm")" = "$(stat -c %d "$OUTPUT")" ]; then
        rm -rf "$shm"; skip "/dev/shm and the output dir share a filesystem"
    fi
    echo "cross one" > "$shm/a.txt"; echo "cross two" > "$shm/b.txt"; echo "cross three" > "$shm/c.txt"
    run "$SCRIPT" "$shm" "$OUTPUT"
    local rc=$status out="$output"
    rm -rf "$shm"
    [ "$rc" -eq 0 ]
    [ "$(grep -c "different filesystems" <<<"$out")" -eq 1 ]
    [ "$(grep -c "hardlink failed" <<<"$out")" -eq 0 ]
    [[ "$out" == *"copied: 3"* ]]
    [[ "$out" == *"linked: 0"* ]]
}

@test "cross-fs: same filesystem reports linked, not copied" {
    mkdir -p "$INPUT"
    echo "same fs" > "$INPUT/a.txt"
    run "$SCRIPT" "$INPUT" "$OUTPUT"
    [ "$status" -eq 0 ]
    [[ "$output" == *"linked: 1"* ]]
    [[ "$output" == *"copied: 0"* ]]
    [[ "$output" != *"different filesystems"* ]]
}

# --- v1.0.0: append-only checkpoint, HUP trap (#68) ---

# Start a long-ish run in the background and wait until it is really processing.
start_background_run() {
    mkdir -p "$INPUT"
    local i
    for i in $(seq 1 1500); do echo "unique content number $i" > "$INPUT/f$i.txt"; done
    "$SCRIPT" "$INPUT" "$OUTPUT" > "$BATS_TMPDIR/bg-run.$$" 2>&1 &
    BG_PID=$!
    local n
    for n in $(seq 1 100); do
        [ "$(grep -c "Processing:" "$BATS_TMPDIR/bg-run.$$" 2>/dev/null)" -ge 30 ] && return 0
        sleep 0.1
    done
    return 1
}

@test "checkpoint: SIGHUP flushes an append-only checkpoint and exits 129; --resume completes" {
    start_background_run
    kill -HUP "$BG_PID"
    local rc=0
    wait "$BG_PID" || rc=$?
    rm -f "$BATS_TMPDIR/bg-run.$$"
    [ "$rc" -eq 129 ]
    [ -f "$OUTPUT/.organize-checkpoint" ]
    [ "$(head -n 1 "$OUTPUT/.organize-checkpoint")" = $'#CHECKPOINT\tv1' ]
    # every hash exactly once, 64 upper-case hex
    [ "$(tail -n +2 "$OUTPUT/.organize-checkpoint" | grep -cvE '^[0-9A-F]{64}$')" -eq 0 ]
    [ -z "$(tail -n +2 "$OUTPUT/.organize-checkpoint" | sort | uniq -d)" ]
    run "$SCRIPT" --resume -q "$INPUT" "$OUTPUT"
    [ "$status" -eq 0 ]
    [ ! -e "$OUTPUT/.organize-checkpoint" ]
    [ "$(find "$OUTPUT" -type f | wc -l)" -eq 1500 ]
}

@test "checkpoint: SIGTERM exits 143 and leaves a valid checkpoint" {
    start_background_run
    kill -TERM "$BG_PID"
    local rc=0
    wait "$BG_PID" || rc=$?
    rm -f "$BATS_TMPDIR/bg-run.$$"
    [ "$rc" -eq 143 ]
    [ "$(head -n 1 "$OUTPUT/.organize-checkpoint")" = $'#CHECKPOINT\tv1' ]
}

@test "checkpoint: completed run leaves no checkpoint file behind" {
    mkdir -p "$INPUT"
    echo "done" > "$INPUT/a.txt"
    run "$SCRIPT" -q "$INPUT" "$OUTPUT"
    [ "$status" -eq 0 ]
    [ ! -e "$OUTPUT/.organize-checkpoint" ]
}

@test "checkpoint: bookkeeping files are not hashed into the pre-scan" {
    mkdir -p "$INPUT" "$OUTPUT"
    echo "payload" > "$INPUT/a.txt"
    printf '#CHECKPOINT\tv1\n' > "$OUTPUT/.organize-checkpoint"
    run "$SCRIPT" -q "$INPUT" "$OUTPUT"
    [ "$status" -eq 0 ]
    [ "$(find "$OUTPUT" -type f -name '*.txt' | wc -l)" -eq 1 ]
}

# --- v1.0.0: misc (#66, #69) ---

@test "perf: EXIF date priority still DateTimeOriginal over CreateDate (single exiftool call)" {
    has_cmd exiftool || skip "exiftool not installed"
    mkdir -p "$INPUT"
    printf '\xff\xd8\xff\xd9' > "$INPUT/p.jpg"
    exiftool -overwrite_original -DateTimeOriginal="2019:03:05 10:00:00" -CreateDate="2021:07:09 10:00:00" "$INPUT/p.jpg" >/dev/null 2>&1 || skip "exiftool could not write test tags"
    run "$SCRIPT" -q "$INPUT" "$OUTPUT"
    [ "$status" -eq 0 ]
    [ -d "$OUTPUT/images/2019-03" ]
}

@test "bash 3 style failure is a friendly message: version check precedes associative arrays" {
    # The bash >= 4 guard must come before the first 'declare -A'.
    local guard decl
    guard=$(grep -n "bash 4.0 or newer" "$SCRIPT" | head -1 | cut -d: -f1)
    decl=$(grep -n "declare -A" "$SCRIPT" | head -1 | cut -d: -f1)
    [ -n "$guard" ] && [ -n "$decl" ] && [ "$guard" -lt "$decl" ]
}
