# Extras used on the tested iPad2,7

Small helpers for the Alpine root on the iPad's flash. They are not part of the
build; copy them to `/usr/local/bin` on the iPad.

- `yt`: YouTube in a 240p window with `mpv` and `yt-dlp`. 360p or full screen
  drops frames on this CPU (the GPU path was no better in a test), 240p plays
  without dropping. `yt-dlp` needs a JavaScript runtime for YouTube: Node.js
  takes about 30 s to start a video, QuickJS about 110 s.
- `volume-osd`: a notification for the volume buttons (`p105-keys` has none).
  `wob` was tried first and dies with "Bad system call" (its seccomp sandbox).

Browser: `apk add badwolf`. It needs the kernel's namespaces (`CONFIG_USER_NS`
and friends, now in `config/p105ap.config`) for WebKit's sandbox, and, with no
GPU path for WebKit, these in `/etc/xdg/labwc/environment`:

    WEBKIT_DISABLE_COMPOSITING_MODE=1
    WEBKIT_DISABLE_DMABUF_RENDERER=1
    GSK_RENDERER=cairo

Do not switch the sandbox off (`WEBKIT_DISABLE_SANDBOX_THIS_IS_DANGEROUS`): the
root runs as root and can write the flash.
