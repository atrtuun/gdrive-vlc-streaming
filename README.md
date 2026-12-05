# gdrive-vlc-streaming

On-demand Google Drive FUSE mount and progressive pre-caching helper for smooth **VLC** movie streaming on Linux — designed to work reliably even on slow or unstable internet connections.

## Features

- **On-demand `rclone mount` (`--vfs-cache-mode full`)** — Mounts your Google Drive at `~/GDrive` only when you need it, with VFS disk caching (`5G` default limit, `24h` max age, automatic LRU eviction).
- **Play-while-caching (Tail-First Pre-Caching)** — `gdrive-precache` caches the **last 4 MiB** of the movie first (so MKV `Cues`/`Tags` and MP4 trailing `moov` atoms are immediately local), then streams sequentially from byte 0. You can open the movie in VLC as soon as enough of the start is buffered, without waiting for 100% completion.
- **Live progress & resilient resume** — Uses `python3` when available to display movie name, `copied / total (%)`, rolling speed, and `ETA`, resuming from the exact byte offset on network interruptions (automatically falls back to `dd` on minimal distros without `python3`).
- **Sidecar subtitle pre-caching** — Automatically pre-caches matching `.srt`, `.ass`, `.ssa`, `.sub`, and `.vtt` subtitle files alongside the movie (and in `Subs/` or `Subtitles/` folders).
- **Sleep inhibition & safe unmounting** — Uses `systemd-inhibit` so your laptop does not sleep mid-cache, checks for pending uploads and busy apps (`fuser`) before unmounting, and offers a one-key temporary cache-limit remount when a movie exceeds 90% of your active cache limit.
- **Desktop launchers** — Includes `.desktop` entries for one-click mounting (opening `~/GDrive` in your file manager) and safe unmounting.

## Prerequisites

- **Linux** with FUSE 3 (`fuse3` / `fusermount3`) and `systemd` (`systemd-inhibit`)
- **[rclone](https://rclone.org/install/)** configured with a Google Drive remote (default name: `gdrive`)
- **VLC** (or any local media player)
- **Recommended tools:** `python3` (for rich progress & exact-offset resume; falls back to `dd` if absent), `jq` (for `gdrive-status` & upload-flush checks), `zenity` (for GUI file picker & error dialogs), `libnotify-bin` (`notify-send`), `psmisc` (`fuser`)

On Debian / Ubuntu:

```bash
sudo apt install fuse3 jq zenity libnotify-bin psmisc vlc
```

## Setup

### 1. Configure `rclone` for Google Drive

Install [rclone](https://rclone.org/install/) and create a remote named `gdrive`:

```bash
rclone config
```

Choose `n` (New remote) → name it `gdrive` → select **Google Drive** → enter your own `client_id` and `client_secret` → follow the OAuth prompts.

> [!IMPORTANT]
> **Use your own Google Cloud OAuth Client ID:** Google Drive uses OAuth 2.0 authentication, and `rclone`'s built-in shared OAuth Client ID is being retired during 2026. Instead of leaving `client_id` and `client_secret` blank, create your own Google Cloud Project and credentials (this also avoids shared API rate limits):
>
> 1. In the [Google Cloud Console](https://console.cloud.google.com/), create a new project and enable the **Google Drive API** (**APIs & Services → Library**).
> 2. Configure the **OAuth consent screen** (**External**) and add your Google account under **Test users** *(note: refresh tokens in Testing mode expire every 7 days unless the app is published)*.
> 3. Under **APIs & Services → Credentials**, create an **OAuth client ID** with application type **Desktop app**, then copy the generated **Client ID** and **Client Secret**.
> 4. Paste them when `rclone config` prompts for `client_id` and `client_secret`. If migrating an existing `gdrive` remote, run `rclone config` → `e` (Edit), set both values, and answer **Y** when asked to refresh the token.
>
> See the official [rclone guide for making your own `client_id`](https://rclone.org/drive/#making-your-own-client-id) for detailed steps.

### 2. Install `gdrive-vlc-streaming`

```bash
git clone https://github.com/atrtuun/gdrive-vlc-streaming.git
cd gdrive-vlc-streaming
./install.sh
```

This installs `gdrive-movies` and its command symlinks (`gdrive-mount`, `gdrive-unmount`, `gdrive-status`, `gdrive-precache`, `gdrive-clear-cache`) into `~/.local/bin`, custom SVG icons into `~/.local/share/icons/hicolor/scalable/apps`, and desktop launchers into `~/.local/share/applications`.

To uninstall later:

```bash
./uninstall.sh
```

## Usage

| Command | Description |
| --- | --- |
| `gdrive-mount [--open]` | Mount Google Drive at `~/GDrive` (`--open` launches your file manager) |
| `gdrive-precache [file]` | Pre-cache a movie (+ matching subtitles) into the VFS cache; opens a GUI picker if `[file]` is omitted |
| `gdrive-status` | Show mount health, VFS cache disk usage, and active/queued uploads |
| `gdrive-unmount` | Wait for pending uploads, check for open apps, and safely unmount `~/GDrive` |
| `gdrive-clear-cache` | Safely unmount (if mounted) and delete the local VFS cache |

### Example workflow

1. Mount Google Drive (or click **Mount Google Drive Movies** in your app launcher):
   ```bash
   gdrive-mount --open
   ```
2. Start pre-caching a movie:
   ```bash
   gdrive-precache ~/GDrive/Movies/Example.Movie.1080p.mkv
   ```
   ```text
   Movie: Example.Movie.1080p.mkv (1.8GiB)
   Pre-caching into VFS cache (Ctrl+C to stop anytime)...
   [Example.Movie.1080p.mkv] Tail metadata: 4.0 MiB / 4.0 MiB
   Tail metadata cached. Continuing sequential pre-cache (safe to open in VLC once buffered)...
   [Example.Movie.1080p.mkv] 612.0 MiB / 1.8 GiB ( 33.4%) | 529.0 KiB/s | ETA 38m12s
   ```
3. Once tail metadata is cached and a comfortable buffer has downloaded, open the file in VLC from `~/GDrive` and watch immediately while `gdrive-precache` finishes in the background.

## Configuration

Override defaults via environment variables:

| Variable | Default | Description |
| --- | --- | --- |
| `GDRIVE_REMOTE` | `gdrive` | `rclone` remote name |
| `GDRIVE_MOUNT_DIR` | `$HOME/GDrive` | Local mount point |
| `GDRIVE_CACHE_SIZE` | `5G` | `--vfs-cache-max-size` limit |
| `RCLONE_BIN` | auto-detected | Path to `rclone` binary (`~/.local/bin/rclone` or `PATH`) |

Example:

```bash
GDRIVE_CACHE_SIZE=10G gdrive-mount
```

## Important Fix for VLC on Ubuntu 26.04 / TagLib 2.2.x

If partially cached `.mkv` files still hang or refuse to start in VLC until 100% downloaded, you are likely hitting a known **TagLib 2.2.x** Matroska parsing regression (present in Ubuntu 26.04's `libtag2 2.2.1`).

When VLC opens an `.mkv` file, its `libtaglib_plugin.so` invokes TagLib, which walks **every single MKV cluster from start to end** instead of using `SeekHead` — forcing `rclone` to download the entire uncached remainder of the movie before playback begins.

VLC's native `libmkv_plugin.so` demuxer already reads MKV titles, durations, chapters, tracks, and tags directly, so `libtaglib_plugin.so` is not needed for MKV playback. Disable it cleanly in an upgrade-safe, reversible way:

```bash
sudo dpkg-divert --local --rename --add /usr/lib/x86_64-linux-gnu/vlc/plugins/meta_engine/libtaglib_plugin.so
sudo /usr/lib/x86_64-linux-gnu/vlc/vlc-cache-gen /usr/lib/x86_64-linux-gnu/vlc/plugins
```

To restore it once your distro ships a fixed `libtag2`:

```bash
sudo dpkg-divert --local --rename --remove /usr/lib/x86_64-linux-gnu/vlc/plugins/meta_engine/libtaglib_plugin.so
sudo /usr/lib/x86_64-linux-gnu/vlc/vlc-cache-gen /usr/lib/x86_64-linux-gnu/vlc/plugins
```

## How Cache Eviction Works

- **Under the cache limit (`5G` default):** As you cache new movies, `rclone` checks cache usage every minute and automatically evicts the least-recently-used (`ATime`) **closed** cached files to stay under the limit. Open files (currently playing in VLC or actively pre-caching) are never evicted. Your files on Google Drive are never modified or deleted.
- **Single file larger than 90% of the cache limit:** `gdrive-precache` warns you upfront and prompts to temporarily remount with `file_size + 2G` so `rclone` won't evict the file after pre-caching finishes.

## Verifying Cache Hits in Real Time

Because the mount exposes a local `rclone` RC Unix socket (`/run/user/$UID/rclone-gdrive.sock`), you can verify in real time that VLC reads from local cache without opening new network requests:

```bash
# 1. Enable DEBUG logging live (no unmount required)
rclone rc --unix-socket /run/user/$(id -u)/rclone-gdrive.sock options/set --json '{"main":{"LogLevel":"DEBUG"}}'

# 2. Watch cache range lookups and remote opens
tail -f ~/.local/state/rclone-gdrive.log | grep -E "vfs cache: looking for range|ChunkedReader.openRange"

# 3. Restore NOTICE logging when done
rclone rc --unix-socket /run/user/$(id -u)/rclone-gdrive.sock options/set --json '{"main":{"LogLevel":"NOTICE"}}'
```

You can also inspect cached sparse byte ranges live:

```bash
watch -n 2 'jq .Rs ~/.cache/rclone/vfsMeta/gdrive*/*.mkv'
```

## License

[MIT](LICENSE)
