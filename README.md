# Emacs

A literate Emacs configuration, written from scratch to replace Doom. One file,
[`config.org`](config.org), holds every line of elisp next to the reason it
exists; `init.el` and friends are generated from it.

![config.org in the paper-dark theme](assets/screenshot.png)

It was designed from evidence rather than taste: seven weeks of command logs
showed that half the time goes to talking with Claude agents, a seventh to
org, a tenth to a terminal, and almost none to programming modes. So it is
built around those, and it keeps logging (`SPC h u`) so the next round of
changes is decided the same way.

## What's in it

- **Evil, with a `SPC` leader** laid out like Doom's, built from two small
  helpers instead of a framework. elpaca for packages, with a lock file.
- **Built-ins first:** `project.el`, tab-bar workspaces, `eglot`, `treesit`,
  `which-key`, SQLite, `use-package`.
- **paper / paper-dark,** two themes derived from the Modus engine from one
  23-colour palette that also paints the rest of the desktop.
- **Agents:** Claude Code in [agent-shell](https://github.com/xenodium/agent-shell)
  buffers styled like documents, a live session dashboard, mode-line status,
  Emacs tools exposed to Claude over MCP, org links to conversations, search
  across every past transcript, sessions on a second machine over TRAMP.
- **Capture from anywhere:** a one-line capture frame from the desktop and the
  browser, org-capture templates, and a sway-native "Emacs everywhere".
- **Reading:** elfeed with full-text fetching and reading time, a library of
  saved articles as org files, Kindle-style highlights and margin notes,
  a serif reading view, EPUB, subscribe-to-anything.
- **Mail** with notmuch and org-msg, per-address SMTP routing.
- **A usage log** (`lisp/my-usage.el`): commands, keys, time per mode and
  project, repeated-motion habits, all in a local SQLite file, never text.

## Using it

This is a personal config. It assumes sway, notmuch, Proton Bridge, a homelab
and so on, but every section explains itself, so it is meant to be read and
borrowed from more than cloned whole.

To run it anyway (Emacs 31):

```sh
git clone https://github.com/MaxwellIsaacs/emacs ~/.config/emacs
cp ~/.config/emacs/private.example.el ~/.config/emacs/private.el   # then edit
emacs   # the first start installs everything; give it a few minutes
```

Edit `config.org`, not the generated files. Saving it in Emacs re-tangles;
from a shell, `bin/tangle`. `bin/emacs-try` runs it in a second daemon beside
whatever you use now.

Personal settings (mail accounts, hostnames) live in a git-ignored
`private.el`; see the "Private settings" section of `config.org`.

## Credits

Built on the work of many people, chiefly Protesilaos Stavrou (Modus,
spacious-padding), Álvaro Ramírez / xenodium (agent-shell, dwim-shell-command,
ready-player, and the welcome-screen logo, `assets/emacs.png`, from his
[dotsies](https://github.com/xenodium/dotsies), BSD-licensed), Daniel Mendler
(vertico, corfu, consult, orderless), Omar Antolín Camarena (embark), and
Karthik Chikmagalur, whose writing shaped a lot of this.

The configuration is MIT licensed; see [LICENSE](LICENSE).
