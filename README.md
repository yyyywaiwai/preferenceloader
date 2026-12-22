# PreferenceLoader for iOS 27

This fork of [dhinakg/preferenceloader](https://github.com/dhinakg/preferenceloader)
adds each tweak directly below the last system row in Settings. In compact
layouts the rows form a rounded group; Back returns directly from a tweak's
root pane to Settings. In two-column layouts, switching tweaks replaces
the previous pane, including its subpages. Back returns to the system pane.

## Build and install

Use Theos with the iPhoneOS 16.5 SDK (including the private Preferences
framework stubs), GNU Make and `dpkg-deb`:

```sh
THEOS="$HOME/theos" gmake package FINALPACKAGE=1
```

Install the resulting `packages/preferenceloader_*_iphoneos-arm64.deb` with
your rootless package manager. It upgrades the existing `preferenceloader`
package and includes `libprefs` (arm64 and arm64e). Quit and reopen Settings
after installing or changing tweaks. Entries are read from
`/var/jb/Library/PreferenceLoader/Preferences`; no per-tweak registration
or separate Tweaks menu is needed.

## Releases

Update the version in `control` and `luzconf.py`, add matching sections to
`CHANGELOG.md` and `CHANGELOG.ja.md`, then commit and push. Git tags cannot
contain `~`, so use `_` in its place **only in the tag**:

```sh
tag=$(awk '/^Version: / { gsub(/~/, "_", $2); print "v" $2; exit }' control)
git tag "$tag"
git push origin "refs/tags/$tag"
```

For example, `v2.4.0_ios27.4` publishes `2.4.0~ios27.4`. CI uploads the
rootless package and SHA-256 checksum to GitHub Releases. [yyyywaiwai Repo](https://repo.yyyywaiwai.com/)
imports it on the next scheduled sync, or immediately when the
`JBREPO_DISPATCH_TOKEN` repository secret is configured.

## Verification

Tested in two-column and compact (390 × 844 pt) layouts on a vphone iPad
running iPadOS 27.0.1 (24A446), not on a physical iPhone. The iOS 27 code
identifies the SwiftUI Settings sidebar by its data source and appends a
scrolling footer without changing native item indices.

With Settings open, scroll to the bottom so the last native row and all
expected tweaks are visible. Replace the VM name and labels as appropriate:

```sh
vphone-launchpad-cli guest rpc ipad-27.0.1 ui.tree '{"max_elements":150}' | \
  python3 tests/check-sidebar.py AppData 'Cylinder Reborn' PowerSelector
```

In single-column mode, `sh tests/check-compact.sh VM AppData 'Cylinder Reborn' PowerSelector`
also opens each pane and checks that one Back tap restores the list (requires `jq`).

## Upstream notes

This is a drop-in replacement for Thomas Moore's PreferenceLoader project.
I personally found this necessary, as there were various things about the existing PreferenceLoader I did not like.

### Complaints about the Original ###
* unnecessary hooking
 * <tt>+[NSData initWithContentsOfFile:]</tt>
 * <tt>-[NSBundle pathForResource:ofType:]</tt>
 * <tt>-[PSSpecifier setupIconImageWithPath:]</tt>
* Due to the way PreferenceLoader was implemented (intercepting the toplevel settings plists as they were read from disk and inserting our data directly into them (!)) it had certain filenames hardcoded, such as Settings-(iPhone|iPod).plist, and wouldn't work for other devices.
* Due to the broad hooks above, all sorts of things that don't need to be intercepted are. Every resource path calculated from a bundle gets extra checks tacked onto it, and every NSData-read-from-file gets a filename check.
* Its current lack of compatibility with iPhoneOS 3.2 and the iPad (relies on a removed ivar, and Settings-Wildcat.plist is not processed.)

### What this Replacement offers ###
* source availability
* error recovery (loading a bad bundle results in a simple "There was an error loading ..." instead of a blank preferences panel)
* cleaner design
* iPhoneOS 3.2 and iPad compatibility.

### License ###
PreferenceLoader is made available under the provisions of the GNU Lesser General Public License (LGPL), version 3.
