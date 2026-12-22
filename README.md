# Blender for iPad and iPhone: performance build

Builds Blender 5.3 as an iPad and iPhone app, on your own Mac or on GitHub's cloud Macs.
It compiles [-=S=-](https://github.com/arshlevon/-S-), an unofficial iPad port with a touch
interface, from a pinned release. It is not affiliated with the Blender Foundation.

**Status:** not compiled yet. The scripts are linted and the patch applies to the pinned source.
The iPhone layout is untested.

## What differs from the port

| Change | Why |
| --- | --- |
| Built for `apple-m1` and later by default | The source defaults to `apple-m5`, which uses instructions older chips lack |
| Optional whole-program optimisation (ThinLTO) | Available in the port, but off by default |
| Installs on iPhone, landscape only | The port's packaging is iPad-only |
| Compiler cache and multi-round builds | Lets the build fit GitHub's time limit |

## Build on your own Mac

Connect the iPad or iPhone by cable with Developer Mode on, then:

```bash
scripts/mac.sh check
TEAM=YOURTEAMID scripts/mac.sh
```

The first lists anything missing and changes nothing. The second builds, signs and lists connected
devices; add `DEVICE=<id>` to install straight away. Your team ID is in Xcode's account settings.

## Build in the cloud

1. In the Actions tab, run **Build iPad and iPhone app** with the default settings.
2. Download the app from the finished run. If time runs out, public repositories continue by
   themselves for up to four rounds. In a private one, run it again with the same settings.
3. Once that works, run it with **thinlto** on. Linking needs much more memory, and may fail on
   a standard runner.

Choosing a newer chip can make it faster, but the app then crashes on anything older. For an
iPhone, stay with `apple-m1`.

## Install

The `.ipa` is unsigned. Sideloadly, AltStore or SideStore signs it with your Apple ID. With a free
Apple ID it has to be re-signed every 7 days. It needs iOS or iPadOS 17, and an M1 iPad,
A17 Pro iPad mini or iPhone 15 Pro, or newer.

## Going further: profile-guided optimisation

Building with `PGO=GENERATE` makes an app that records which code your work uses. Merging that
recording with `llvm-profdata` and building with `PGO=<file>` tunes the app for it. The scripts
accept this; the workflow does not offer it yet.

## Licence

GPL-3.0-or-later, as Blender's combined source is. Anyone you give the app to must be able to get
its source. Use your own name and icon if you publish it: Blender's are trademarks.
