# Contributing

Thanks for contributing!

## Development

1. Fork the repository and create a feature branch.
2. Make focused changes with clear commit messages.
3. Run the test suite: `bats tests/`
4. Open a pull request describing what changed and why.

## Pull Requests

- Keep PRs focused — one logical change per PR
- Include testing notes
- Link related issues where possible
- Update tests for any behavioural change

## Testing

The project uses [bats](https://github.com/bats-core/bats-core) for bash testing.

### Running tests

```bash
# Install bats (Debian/Ubuntu)
sudo apt-get install -y bats

# Install exiftool (optional, enables EXIF-related tests)
sudo apt-get install -y libimage-exiftool-perl

# Run the full test suite
bats tests/
```

### Test structure

- `tests/organize_and_dedup.bats` — main test suite (110 tests)
- `tests/generate_test_data.py` — generates realistic test files with valid MIME headers
- `tests/test_helper.bash` — shared helper functions

### Writing new tests

1. Add a `@test "description" { ... }` block to `tests/organize_and_dedup.bats`
2. Use `setup` and `teardown` for temp directories (already defined)
3. For new file types, add a generator function to `generate_test_data.py`
4. Every bug fix needs a regression test that FAILS on the old code (revert your
   fix, run the test, confirm it fails, restore the fix)
5. Tests must pass as a normal user. Anything that depends on file permissions
   must `skip` when `id -u` is 0 (root ignores permission bits)
6. Prefer scenarios that also work as root, e.g. block a directory with a regular
   file instead of `chmod 000`

### Test data generator

```bash
# Generate 80 files with a fixed seed (reproducible)
python3 tests/generate_test_data.py /tmp/test_input --count 80 --seed 42

# Generate with a different seed
python3 tests/generate_test_data.py /tmp/test_input --count 200 --seed 99
```

The generator creates files with valid magic bytes so `file --mime-type`
detects them correctly. It covers 21 file types, duplicates, wrong extensions,
Unicode filenames, empty files, tar.gz edge cases, and more.

## CI

GitHub Actions (`.github/workflows/ci.yml`) runs on every push and PR:

- **ShellCheck** at `-S warning` (must be clean)
- **Tests** on Ubuntu latest and Ubuntu 22.04 (different `file`/libmagic versions)
- **macOS smoke test** (modern bash + GNU coreutils: run, dedup, idempotence, `--strict`)

Run the same checks locally before opening a PR:

```bash
shellcheck -S warning organize_and_dedup.sh
bats tests/
```

## Code style

- Bash 4.0+ compatible (use associative arrays, `${var,,}` etc.); the bash-version check must stay above the first `declare -A`
- Always dereference symlinks consistently (`file -L`, `stat -L`, `ln -L`, `cp -pL`)
- Never use a path as a glob pattern without `glob_escape` (`find -path`, `compgen -G`)
- Never trust `sha256sum` output for names: strip the leading backslash it adds for `\\` or newline names
- No external dependencies beyond coreutils + optional exiftool
- Use `set -uo pipefail`
- Quote all variable expansions: `"$var"` not `$var`
- Use `--` before paths in commands: `mkdir -p -- "$dir"`