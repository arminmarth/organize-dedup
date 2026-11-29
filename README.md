# organize-dedup

[![CI](https://github.com/arminmarth/organize-dedup/actions/workflows/ci.yml/badge.svg)](https://github.com/arminmarth/organize-dedup/actions/workflows/ci.yml)
[![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)
![Version](https://img.shields.io/badge/version-1.0.0-green.svg)

`organize_and_dedup.sh` turns a messy pile of files into a clean, **deduplicated**
archive. It scans a folder recursively, works out each file's real type from its
**content** (not its name), and hardlinks it into:

```
<output_dir>/<category>/<YYYY-MM>/<SHA256>.<ext>
```

One file per unique content, named by its SHA-256, filed by type and by the month
it was created. Your originals are never modified or deleted.

- Single self-contained Bash script, no install step, no database.
- Safe to re-run: the second run on the same input finds only duplicates.
- Built for large archives, and for awkward names: spaces, Unicode, newlines, symlinks.

## Contents

- [Quick start](#quick-start) - [How it works](#how-it-works) - [Options](#options)
- [Exit status](#exit-status) - [Output layout and categories](#output-layout-and-categories)
- [Behaviour you should know about](#behaviour-you-should-know-about)
- [Large runs: resume and performance](#large-runs-resume-and-performance)
- [Requirements](#requirements) - [Installation](#installation) - [Testing](#testing)
- [Troubleshooting](#troubleshooting) - [Contributing](#contributing) - [License](#license)

## Quick start

```bash
# 1. Preview first - changes nothing
./organize_and_dedup.sh --dry-run ~/Downloads ~/Archive

# 2. Do it
./organize_and_dedup.sh ~/Downloads ~/Archive

# 3. Automation: summary only, non-zero exit if any file failed
./organize_and_dedup.sh --quiet --strict /data/inbox /data/archive
```

The last line of output is always a summary:

```
Completed. Processed: 5000, linked: 4210, copied: 0, skipped: 12, duplicates: 778, warnings: 0
```

## How it works

For each file (symlinks are followed):

1. **Detect the type** with `file --mime-type` (and a second pass on the description
   for ambiguous `application/octet-stream` files). A small filename fallback covers
   code/text formats that libmagic reports as plain text (Go, Rust, TOML, Markdown ...).
2. **Choose the month**: photos and videos use the EXIF date (`DateTimeOriginal`,
   then `CreateDate`, then `MediaCreateDate`; needs `exiftool`), everything else uses
   the file's modification time.
3. **Hash** the content with SHA-256 (upper-case hex).
4. **Dedup**: if that hash was already stored (this run, an earlier run, or already
   present in the output folder under any name), the file is counted as a duplicate.
5. **Link**: otherwise it is hardlinked to `<category>/<YYYY-MM>/<HASH>.<ext>`
   (copied only when a hardlink is impossible).

## Options

| Option | Description |
|---|---|
| `-n`, `--dry-run` | Show what would happen; nothing is created or modified |
| `-q`, `--quiet` | Per-file logging off, summary only |
| `--strict` | Exit with status **2** if any file failed (see below) |
| `--maxdepth N` | Limit recursion depth (positive integer) |
| `--resume` | Continue an interrupted run using its checkpoint |
| `--low-memory` | Skip the pre-scan of the output folder (see [Large runs](#large-runs-resume-and-performance)) |
| `-v`, `--version` | Print the version |
| `-h`, `--help` | Print usage |

```bash
./organize_and_dedup.sh [options] <input_dir> <output_dir>
```

## Exit status

| Code | Meaning |
|---|---|
| `0` | Finished. Individual file problems are reported as `warnings` in the summary (unless `--strict`) |
| `1` | Usage or setup error (bad option, missing tool, input missing, input equals output, bash too old ...) |
| `2` | Finished, but at least one file failed **and `--strict` was given** |
| `129` / `130` / `143` | Interrupted by HUP / INT (Ctrl-C) / TERM; checkpoint saved, use `--resume` |

Summary counters:

| Counter | Meaning |
|---|---|
| `processed` | Files looked at |
| `linked` | New files stored as hardlinks |
| `copied` | New files stored as copies (hardlink impossible) |
| `skipped` | Empty, unreadable, or un-hashable files |
| `duplicates` | Files whose content was already stored |
| `warnings` | Failures: unreadable file, hash failure, directory or copy failure |

## Output layout and categories

```
Archive/
├── images/2024-03/A1B2...C3D4.jpg
├── documents/2024-01/F7A8...9B0C.pdf
├── archives/2023-11/1234...ABCD.tar.gz
└── unknown/2022-05/9F9F...0E0E.bin
```

| Category | Extensions produced |
|---|---|
| `images` | jpg, png, gif, webp, tiff, avif, bmp, svg, ico, heic, jp2, jxl, psd, xcf, raw formats (cr2, cr3, crw, raf, rw2, mrw, x3f ...), dcm, and more |
| `videos` | mp4, mov, m4v, avi, mkv, webm, mpeg, 3gp, flv, wmv, asf, ts, m2ts, mxf, r3d, swf, rm, wtv, dv |
| `audio` | mp3, wav, flac, aac, m4a, ogg, aiff, wma, mid, amr, ape, mpc, ra, ac3, aa |
| `documents` | pdf, doc, docx, xls, xlsx, ppt, pptx, rtf, odt/ods/odp/odg, epub, mobi, chm, djvu, ps, ics, vcf, vsdx, indd, skp, dxf |
| `archives` | zip, 7z, rar, tar, gz, tar.gz, bz2, xz, zlib, lzma, Z, iso, deb, rpm, jar, apk, msi, lha, a, arc, sqsh, torrent |
| `code` | py, pyc, js, ts, go, rs, rb, java, c, cpp, sh, pl, php, bat, ps1, asm, bas, makefile |
| `text` | txt, md, json, csv, xml, html, yaml, toml, ini, css, sql, log, tex, po, reg, diff, env, url, m4, tfm |
| `fonts` | ttf, otf, woff, woff2, eot, pfb, pfm, dfont, amiga |
| `databases` | sqlite, gdbm |
| `executables` | exe, wasm, lnk |
| `email` | eml, mbox, msg |
| `subtitles` | srt, vtt |
| `playlists` | m3u |
| `certs` | pem (PEM/DER keys and certificates, PGP keys and signatures) |
| `firmware` | rom, img |
| `data` | icc, pcap, npy, h5, mat, cdf, fits, git, dbt, etl, aco, thm |
| `config` | plist |
| `unknown` | bin (anything that cannot be identified) |

## Behaviour you should know about

- **Hardlinks, not copies.** Output files share storage (and the same inode) with
  your originals. That saves space, but it also means **editing a file in the output
  edits the original**, and deleting the input folder afterwards does *not* free the
  space until the output is gone too. Use a copy tool instead if you need independent files.
- **Same filesystem.** Hardlinks only work within one filesystem. The script checks
  this up front: if input and output are on different filesystems (or the output
  filesystem has no hardlink support) it warns **once** and copies instead. Copies
  are counted under `copied`, not `linked`.
- **Symlinks are followed.** A symlinked file is stored as a regular file with the
  target's content, type and date, never as a symlink.
- **Empty files are skipped** (they would all collapse to one identical hash).
- **Output inside input is fine.** The output folder is excluded from the scan, including
  when its name contains `[`, `*` or `?`.
- **Idempotent.** Re-running on the same data only reports duplicates.
- **Existing output is respected.** Files already in the output folder are hashed and
  recognised regardless of how they are named.
- **Filenames are safe.** Spaces, Unicode, leading dashes, newlines and backslashes
  are handled.

## Large runs: resume and performance

- `--resume` uses a checkpoint file (`<output>/.organize-checkpoint`) that is
  **append-only**, so it stays cheap on multi-million-file runs. It is written every
  10,000 files and on Ctrl-C, `SIGTERM` and `SIGHUP` (for example a dropped SSH
  session), and removed when a run completes. Resume skips the *linking* of files
  already done; every file is still re-hashed, so a resumed run is faster but not instant.
- Per file the script starts about four processes (`file`, `stat`, `sha256sum`, `ln`),
  plus one `exiftool` for photos and videos. Install `exiftool` only if you want EXIF
  dates; without it the file's modification time is used.
- `--low-memory` skips loading the output folder's hashes into memory at start-up.
  Duplicate detection then relies on the target path only, so duplicates of files
  that live in a *different* month folder than the new file will not be found.
- For very large archives run it inside `tmux`/`screen` or `systemd-run` and use `--quiet`.

## Requirements

| Needed | Notes |
|---|---|
| Bash 4.0+ | 4.2+ is faster (no `date` forks). macOS ships 3.2: `brew install bash` |
| `file` | libmagic; 5.45+ recommended |
| `sha256sum` or `shasum` | GNU coreutils / macOS |
| GNU `stat` and `date` | On macOS: `brew install coreutils` (provides `gstat`, `gdate`) |
| `exiftool` | Optional, for photo/video dates |

Linux works out of the box. macOS needs `brew install bash coreutils`.

## Installation

```bash
# From a release (verifies the checksum)
curl -fsSLO https://github.com/arminmarth/organize-dedup/releases/latest/download/organize_and_dedup.sh
curl -fsSLO https://github.com/arminmarth/organize-dedup/releases/latest/download/organize_and_dedup.sh.sha256
sha256sum -c organize_and_dedup.sh.sha256
chmod +x organize_and_dedup.sh

# Or clone
git clone https://github.com/arminmarth/organize-dedup.git
```

## Testing

```bash
sudo apt-get install -y bats file libimage-exiftool-perl shellcheck   # Debian/Ubuntu
bats tests/                                   # full suite
shellcheck -S warning organize_and_dedup.sh   # lint, must be clean
python3 tests/generate_test_data.py /tmp/in --count 80 --seed 42   # sample data
```

CI runs ShellCheck, the full suite on Ubuntu (latest and 22.04), and a macOS smoke test.
Some tests (unreadable files) are skipped when run as root.

## Troubleshooting

| Symptom | Cause / fix |
|---|---|
| `Error: bash 4.0 or newer is required` | macOS system bash is 3.2; `brew install bash` and run with the new bash |
| `'gstat' not found` on macOS | `brew install coreutils` |
| Everything is `copied` | Input and output are on different filesystems, or the output filesystem (FAT/exFAT/some network shares) has no hardlinks. Put the output on the same filesystem |
| Photos land in the wrong month | `exiftool` not installed, or the file has no EXIF date, so the modification time is used |
| Lots of files in `unknown/` | Types libmagic cannot identify. Check with `file -b <path>` and open an issue |
| A run was interrupted | Re-run the same command with `--resume` |
| Exit status 2 | You used `--strict` and some file failed; look for `Warning:` lines |

## Contributing

See [CONTRIBUTING.md](CONTRIBUTING.md). Please add a regression test for any behavioural
change, run `bats tests/` and `shellcheck -S warning organize_and_dedup.sh`. Changes are
recorded in [CHANGELOG.md](CHANGELOG.md).

## License

MIT License. Copyright (c) 2026 Armin Marth. See [LICENSE](LICENSE).
