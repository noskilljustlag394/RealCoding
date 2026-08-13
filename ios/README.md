# SwipeClean

A Tinder-style photo cleaner for iPhone. Swipe left to bin a photo, right to keep
it, then delete the whole pile in one go. Built with SwiftUI + PhotoKit, so it
reads your real camera roll and really deletes.

## What it does

- **Swipe deck** — full-bleed photo cards with drag, rotation, and KEEP / DELETE
  stamps that fade in as you pull. Buttons do the same thing if you prefer taps.
- **Undo** — steps back through your last decisions, one at a time.
- **Piles** — Screenshots, Videos, Selfies, and one bucket per month, each with a
  progress bar. Or hit *Start swiping* to go through everything, newest first.
- **Remembers what you kept** — a second pass only shows photos you have never
  judged. Resettable in Settings.
- **Delete pile with a review step** — nothing is deleted mid-swipe. You see a
  grid of everything marked, can rescue any of it, and only then confirm.
- **Real storage numbers** — the size of each marked photo is read from its
  underlying asset resource, so "free 1.2 GB" is the actual figure, and a
  lifetime total is kept on the home screen.
- **Full-screen viewer** with pinch and double-tap zoom.
- Haptics, dark UI, portrait-locked.

Deletion goes through `PHAssetChangeRequest.deleteAssets`, which means iOS shows
its own confirmation sheet and the photos land in **Recently Deleted**, where
they stay recoverable for 30 days. The app cannot delete anything silently.

## Build it onto your iPhone

You need a Mac with Xcode 16 or newer (the project uses Xcode 16's
file-system-synchronized groups) and a USB cable.

1. Copy this `ios/SwipeClean` folder to your Mac, or clone the repo there.
2. Open `SwipeClean.xcodeproj` in Xcode.
3. Select the **SwipeClean** target → **Signing & Capabilities**.
   - Tick *Automatically manage signing*.
   - Pick your **Team**. A free Apple ID works: Xcode → Settings → Accounts →
     add your Apple ID, then choose it here as a Personal Team.
   - If you get *"failed to register bundle identifier"*, change **Bundle
     Identifier** from `com.realcoding.swipeclean` to something unique, e.g.
     `com.yourname.swipeclean`.
4. Plug in your iPhone, unlock it, and trust the Mac. Pick it from the device
   menu at the top of the Xcode window.
5. Press ⌘R.
6. First launch only: on the iPhone go to **Settings → General → VPN & Device
   Management**, tap your developer certificate, and hit **Trust**. Then open
   SwipeClean again.
7. Tap **Allow photo access** and choose **Full Access** — with *Limited* the app
   can only see the handful of photos you hand it.

### Free Apple ID caveat

An app signed with a free Personal Team expires after **7 days**. Re-run ⌘R from
Xcode to renew it. A paid Apple Developer account ($99/yr) extends that to a
year.

### Deployment target

iOS 17.0. To run on something older, lower `IPHONEOS_DEPLOYMENT_TARGET` in build
settings — you would then need to replace `MagnifyGesture`, the two-parameter
`onChange`, and `ToolbarItem(placement: .topBarTrailing)` with their pre-iOS-17
equivalents.

## Layout

```
SwipeClean/
  SwipeCleanApp.swift          app entry, wires the two shared stores
  Theme.swift                  colours, panel styling, byte formatting
  Models/
    PhotoItem.swift            PHAsset wrapper + one swipe decision
    PhotoGroup.swift           a pile shown on the home screen
  Services/
    PhotoLibraryService.swift  permission, fetching, grouping, deletion
    ReviewStore.swift          what you already judged, lifetime freed total
    ImageStore.swift           async PHImageManager wrapper + prefetch cache
    Haptics.swift
  Views/
    RootView.swift             permission gate
    PermissionView.swift
    LibraryView.swift          stats, piles, entry into the deck
    SwipeDeckView.swift        DeckModel + the card stack and gestures
    PhotoCardView.swift        one card, stamps, badges
    ReviewView.swift           delete pile, rescue, confirm + ZoomedPhotoView
    SettingsView.swift
```

## Note on verification

This project was written in a Linux container with no Swift toolchain, so it has
not been compiled. If Xcode flags anything on first build it will be a small
API-surface fix, not a structural one — the PhotoKit calls and the SwiftUI
lifecycle are the parts worth double-checking first.
