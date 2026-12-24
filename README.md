<p align="center"><img src="Docs/MyBuds-Icon.png" width="120" alt="MyBuds"></p>

# MyBuds for Galaxy Buds4 and Buds4 Pro

Check batteries, switch noise control and adjust nine-band EQ from the Mac menu bar. MyBuds uses the paired Bluetooth connection. macOS handles audio and calls.

**Buds4 Pro (SM-R640)** has been tested on hardware. **Buds4 (SM-R540)** support is experimental as of version 1.3.0. It starts in battery-only mode. [See model differences](#compatibility-and-limits).

<p align="center">
  <img src="Docs/MyBuds-Quick.png" width="43%" alt="Noise control, ANC strength, batteries and EQ in dark mode">
  <img src="Docs/MyBuds-Standard.png" width="43%" alt="Standard Buds4 in light mode with three ambient volume levels">
</p>

*Buds4 Pro in dark mode and Buds4 in light mode, shown with sample data. Liquid Glass is most visible in the live panel.*

The connection screen shows the last pair MyBuds recognized. It remembers only the product and finish code. With no history, it shows the black Pro pair. Once connected, click the earbud photo to switch between the inner and outer views. When both buds report being docked, the panel shows their case. The opening animation respects **System Settings → Accessibility → Display → Reduce motion**.

[Equalizer in dark mode](Docs/MyBuds-Equalizer-Dark.png) · [Equalizer in light mode](Docs/MyBuds-Equalizer.png) · [Earbud controls](Docs/MyBuds-Controls.png)

[Settings](Docs/MyBuds-Settings.png) · [Mac and Galaxy phone](#mac-and-galaxy-phone) · [Build MyBuds](#build-and-open) · [Open when Buds connect](#open-when-buds-connect) · [See what works](#what-works) · [Roadmap](#upcoming-roadmap)

<details>
<summary>See battery charging and device information</summary>

<p align="center">
  <img src="Docs/MyBuds-Charging.png" width="310" alt="Battery panel showing the left earbud, right earbud and case charging, with automatic updates and a manual refresh button">
  <img src="Docs/MyBuds-About.png" width="350" alt="MyBuds About screen: creator credit, Samsung non-affiliation, earbud firmware and update guide">
</p>

</details>

## Download MyBuds

[MyBuds website](https://mybuds-mac.vercel.app/) · [Download the 1.4.1 DMG](https://github.com/ryanfer123/samsungbuds-manager/releases/download/v1.4.1/MyBuds-1.4.1-macOS-arm64.dmg) · [Release notes and SHA-256](https://github.com/ryanfer123/samsungbuds-manager/releases/tag/v1.4.1)

For Apple silicon and macOS 14 or later. Quit any running copy, open the disk image and drag MyBuds into Applications. Eject the disk image, then open MyBuds from Applications. The app is ad-hoc signed and has no Apple notarization. macOS may block it on first launch. You can also build it locally below.

## Build and open

Use Apple silicon, macOS 14 or later and Xcode 26 or newer with the macOS SDK selected. Liquid Glass controls use the native APIs on macOS 26 and later. Older supported versions use standard material.

```sh
git clone https://github.com/ryanfer123/samsungbuds-manager.git
cd samsungbuds-manager
bash test.sh
bash Tools/samsung-artwork.sh  # optional product photos
bash build.sh
open MyBuds.app
```

The optional artwork script downloads the inner, outer and case views for all five finishes from Samsung into a local build cache. Skip that step to build offline with the original fallback illustration. The app never downloads images at launch.

To package a local build as a disk image, install `dmgbuild==1.6.5` in a Python virtual environment and run `bash Tools/package.sh`. It writes the DMG and checksum under `.build/dist/`.

For everyday use, quit MyBuds and move the built app to your Applications folder. Keep one copy running so it owns the earbud control channel. This project builds locally and does not require an Android SDK, Samsung account, APK, cloud service or package manager.

1. Pair your Buds4 or Buds4 Pro in **System Settings → Bluetooth**.
2. Open MyBuds and choose **Allow Bluetooth** if prompted. If access was denied, enable MyBuds under **System Settings → Privacy & Security → Bluetooth**.
3. Click the menu bar earbuds to see the panel. Right-click or Control-click for a menu of listening modes and EQ presets. **All Settings** includes startup, menu bar and device options.

### Updating an older installation

**On 1.4.0 or earlier?** [Install 1.4.1](https://mybuds-mac.vercel.app/#install) to get future update notices. Earlier copies cannot receive them.

Starting in 1.4.1, the quick panel shows a notice when a newer stable release is ready. **View update** opens GitHub. Dismiss the notice to skip just that version. **All Settings → About** lets you check manually or turn off daily checks. MyBuds never installs updates automatically.


Quit the old app, then replace `BudsPanel.app` in Applications with `MyBuds.app`. Don’t keep both copies installed. The bundle ID, signing IDs, preference keys, and background-service label stay the same so settings and existing automation references can carry over. An ad-hoc rebuild can still trigger a new Bluetooth prompt. If a saved **Open App** action or Login Item points at the old filename, reselect **MyBuds** after replacing it.

<a id="open-on-connection"></a>

### Open when Buds connect

On **macOS 26 Tahoe or later**, use Apple’s Shortcuts app. Open the MyBuds menu and choose **Open on connection…** when disconnected, or **All Settings → Mac preferences → Open on connection** when connected. The guide opens Shortcuts; you choose the paired earbuds and create the automation on that Mac.

1. Create a shortcut in **Shortcuts**, add **Open App**, and select **MyBuds**. If MyBuds isn’t listed, move it to Applications and open it once.
2. Search the action library for **Bluetooth**. Add **Bluetooth** under **Automation**, not **Set Bluetooth**.
3. Select only your paired Galaxy Buds and set the trigger to **Connected**. Expand the trigger and leave **Enabled** on and **Confirm Before Run** off, then close the editor.
4. Quit MyBuds, then disconnect and reconnect the earbuds to test. To turn it off, disable the automation in Shortcuts.

<p align="center">
  <img src="Docs/MyBuds-Shortcuts.png" width="440" alt="MyBuds Open on connection guide showing the four steps to create and test a Bluetooth Shortcut">
</p>

[Apple’s Shortcuts automation guide](https://support.apple.com/guide/shortcuts-mac/add-automations-apdfbdbd7123/mac) has more details. This feature is separate from **Launch at login**, which does not wait for your earbuds.

Apple-signed builds can use **All Settings → Mac preferences → Built-in connection watcher** instead. If macOS asks, authorize it in **System Settings → General → Login Items & Extensions**. Ad-hoc builds do not offer this switch; use Shortcuts instead of changing your security settings. Use either method, not both. To disable the built-in watcher when disconnected, right-click the MyBuds icon or use Login Items & Extensions.

### Bluetooth permission on macOS

An unchanged authorized copy normally reconnects without asking again. The default local build uses an ad-hoc signature. Rebuilding can change its code identity, so macOS may ask again even with the same name. MyBuds checks authorization before starting the manager. Undecided access waits for an explicit click. A denied request leads to settings.

For repeat builds, pass an existing, consistent Apple code-signing identity. Set `CODE_SIGN_IDENTITY` to its exact name or certificate fingerprint before running `bash build.sh`. The script uses the selected identity and verifies the result. It never installs a certificate or modifies privacy settings. See [Apple’s explanation of signing requirements](https://developer.apple.com/documentation/technotes/tn3127-inside-code-signing-requirements) and [Bluetooth authorization](https://developer.apple.com/documentation/corebluetooth/cbmanager/authorization-swift.type.property).

## Extra features

The quick panel shows battery levels, noise control, strength and EQ. Open **All Settings** for playback gestures, Find earbuds and Mac & Galaxy phone. **Mac preferences** groups launch, menu bar and battery alert options.

Turn on **All Settings → Extra features** for quick shortcuts, app-specific EQ, motion, experimental gaming and head gestures, advanced sound and call controls, and **About → Copy diagnostics**. [See the switch](Docs/MyBuds-Extras.png).

The switch starts off, including after an upgrade. Saved EQ rules pause until you enable it. Turning it off again ends temporary motion, gesture and gaming sessions and pauses app presets. Your rules, earbud settings and Mac & Galaxy phone preferences are preserved.

## What works

The table covers the Pro model with Extra features enabled. See the [standard model limits](#compatibility-and-limits) below.

| Area | Controls and behavior |
| --- | --- |
| Power | Left, right and case levels, charging indicators and wearing status. Battery and charging update automatically while connected, even with the panel closed. The panel uses updates pushed by the Buds and checks for fresh readings in the background when none arrive. Click the refresh arrow beside **Connected** to send one immediate request if a reading looks stuck. **Requested** means the request was sent, not that a new level has arrived. When neither earbud is docked the case may repeat an old percentage, labeled Last reported. Open the lid with an earbud inside to get a fresh case reading. A dash means no level is available. |
| Noise control | Off, Ambient, Adaptive and ANC. Drag the five-stop slider or use the step buttons. The Buds can reject modes while unworn. |
| Sound | Presets, nine-band custom EQ, balance, adaptive EQ and volume, voice detect, siren detection, ambient customization and call settings. |
| App presets | In EQ, choose a running app and a preset. While that app is in front, the preset affects all Mac audio. The previous preset is restored on leaving unless manually changed. An abrupt disconnection can leave the last preset active. |
| Earbud controls | Pinch, hold, swipe, left and right assignments, noise cycles and auto-pause. Assistant and app actions depend on host support. |
| Motion | Start a local 60-second preview of relative rotation, recenter or stop. Leaving the page stops the stream. No motion history is saved. |
| Low battery alerts | Optional macOS notifications for fresh, noncharging earbud or case readings at 15% or less. Enable in **All Settings → Mac preferences**. No alerts for last-reported case levels. |
| Utilities | Local finder, fit test and firmware version. Remove both earbuds before using the finder. Its sound stops on exit or after 15 seconds. |

## Mac and Galaxy phone

**Buds4 Pro** can stay connected to a Mac and a Galaxy phone. Enable this in MyBuds if you use both devices. Samsung officially supports [Auto Switch on compatible Galaxy devices](https://www.samsung.com/us/support/answer/ANS10002627/). Spotify switching worked in a Mac and Galaxy phone test. Short clips were less reliable, and phone audio sometimes took time to return. Call handoff remains unverified.

1. Pair the earbuds with both devices. Enable **Auto Switch** on the Galaxy phone.
2. Connect the Buds to the Mac. In **All Settings → Mac & Galaxy phone**, enable **Seamless earbud connection** and **Keep both connected**. Setup may briefly interrupt audio.
3. If the phone disconnected, reconnect it. Check both Bluetooth menus. **Mac ready** means the Buds confirmed the Mac setup. It does not establish that both audio links stayed up.
4. For automatic handoff, enable **Switch on Mac playback** and select the Buds as the Mac’s audio output. Test Mac playback, then phone media and a phone call. One source plays at a time.

MyBuds advertises a temporary version on a separate Bluetooth service after it recognizes a paired Pro. It leaves pairing and account data alone. The opt-in preference applies to subsequent Buds4 Pro connections. A new period of active Mac audio can trigger one focus request when the version is confirmed and a fresh report indicates background focus without a call. Core Audio reports device activity, which can include silent streams. MyBuds neither records audio nor changes system volume. The phone and earbud firmware handle phone-side switching.

Turn off **Keep both connected** and close the case with both buds inside to clear the temporary setting. The regular **Disconnect** and **Connect on Mac** controls remain available.

[Preview the setup panel](Docs/MyBuds-Multipoint.png)

## Compatibility and limits

### Galaxy Buds4 · SM-R540

The Mac can identify a paired Buds4 by name, check the reported ear type and device IDs, and read the shared status layout. Controls stay locked if the model checks disagree. Select **Try controls** to enable commands for the current connection. Reconnecting returns to battery-only mode.

- Includes Off, Ambient, Adaptive and ANC modes, three ambient volume steps, EQ, balance and gesture settings.
- Omits Pro-only controls including ANC strength, custom ambient levels, voice and siren detection, and the ear tip fit test.
- Verified with synthetic packets for black and white Buds4 and offline UI previews. Pairing, battery values, reconnects and command responses still need a physical SM-R540.

### Galaxy Buds4 Pro · SM-R640

Device testing focused on SM-R640 firmware R640XXU0AZD2. The Mac uses the paired Bluetooth control channel. A device reply confirms a setting, not its acoustic performance.

- Dialogue boost and loudness normalization were read back across reconnects. Their audible effect on Mac playback has not been measured.
- The Buds acknowledged changing the head-tracking flag. The Mac received live orientation data. The spatial switches do not add Samsung's system-wide 360 Audio renderer.
- Gaming mode and nod or shake shortcuts are experimental. The UI indicates the request. Latency improvements and gesture recognition remain unverified.
- Adapt Sound is read-only. MyBuds can display the current setting but cannot create or edit the personalized profile.
- Samsung Seamless Codec (24-bit/96 kHz), Galaxy Auto Switch, and Galaxy AI translation depend on supported Galaxy devices or services. The local ring tool is not the Samsung Find network. See [Samsung's feature and platform notes](https://www.samsung.com/us/audio-sound/galaxy-buds4-pro/).
- For firmware updates, **All Settings → About** shows the installed version and links to [Samsung's update guide](https://www.samsung.com/in/support/mobile-devices/update-samsung-galaxy-buds-software/). MyBuds does not send firmware updates.

## Upcoming roadmap

| Priority | Planned work |
| --- | --- |
| **Galaxy Buds4** | Verify charging, reconnects, listening modes and EQ on hardware before enabling controls by default. |
| **Galaxy Buds3 and Buds3 Pro** | Test each model separately and show only the controls its hardware and firmware support. |
| More reliable connections | Test reconnects after sleep, lid open/close, and switching audio devices. Make stale battery readings and reconnect errors easier to understand. |
| Easier installation | Work toward Developer ID signing and notarization. Verify the signed background watcher separately; the macOS 26 Shortcuts setup remains available. |
| Better hardware coverage | Maintain a model and firmware compatibility table and record which features were tested on real devices. |

Have Buds3, Buds3 Pro or Buds4? [Volunteer to test or contribute code](CONTRIBUTING.md).

[Open a GitHub issue](https://github.com/ryanfer123/samsungbuds-manager/issues/new) with your exact Buds model, firmware, and macOS version. Leave out serial numbers and Bluetooth addresses.

## Development and privacy

- MyBuds checks GitHub’s public latest release endpoint once a day by default and when you click **Check for updates**. GitHub receives ordinary network information such as your IP address. The request contains no Bluetooth names, device settings, logs or account credentials. The last check time, release version and skipped version stay on your Mac.

- From 1.3.1, **Copy diagnostics** includes the model, firmware when recognized, app and macOS versions, and recent connection events. Bluetooth names, service names, installation paths, serial numbers and raw device bytes are excluded. The app keeps up to 400 events in memory and copies a report only on request. Review reports before sharing. Older builds can include private information.
- The 1.4.1 app and helper use Hardened Runtime. Ad-hoc signing does not establish publisher identity. Check the release checksum against the DMG. In Terminal, run `shasum -a 256 ~/Downloads/MyBuds-1.4.1-macOS-arm64.dmg` and compare the result with the release’s SHA-256 file.
- `bash test.sh` runs offline packet, state, profile, battery refresh timing, charging, slider, preference and release-check tests.
- `MyBuds.app/Contents/MacOS/MyBuds --preview .build/previews` renders sample screens without a Bluetooth session.
- Quit a running copy before using `MyBuds.app/Contents/MacOS/MyBuds --probe` to inspect a paired device for ten seconds. Append `--capture .build/live` for live renders. Live captures may show your Bluetooth name and personal preferences. Review them before sharing.
- `bash Tools/artwork.sh` regenerates the icon and original fallback illustration from the drawing code. All required artwork is checked in.
- App preset rules and preferences are local. The repository contains sample UI screenshots. Device logs, APKs, original Samsung gallery files and personal screenshots stay out of Git.

### Website and release checks

The static site in `site/` is served by Vercel. The preview and EQ demo run locally in the browser without device permissions. **Check your download** reads the selected file only if its size matches the release, then compares a SHA-256 digest locally. The site’s content security policy blocks script-initiated network connections. The website and GitHub still receive ordinary page and download requests.

For each release, update the versioned links, digest and byte count in `site/index.html`, then run `node Tests/site.mjs path/to/MyBuds-1.4.1-macOS-arm64.dmg` on the downloaded release with Node 20 or later. Use the actual release filename.

## Credits and license

MyBuds is a modified version of [Budsy by Vedat Kılıç](https://github.com/vedatkilic/budsy/tree/c2b4ebb50638daa320a05261831a57be6744d37e). Its native menu bar architecture, Bluetooth transport, settings views and localization resources provided the starting point. The original copyright notice and [MIT license](LICENSE) are retained.

Thank you to [Tim Schneeberger and the GalaxyBudsClient contributors](https://github.com/timschneeb/GalaxyBudsClient) for their public protocol research. The [extended status decoder](https://github.com/timschneeb/GalaxyBudsClient/blob/89fb91e2c8e6a05975691f2133b750cfb4a1fce8/GalaxyBudsClient/Message/Decoder/ExtendedStatusUpdateDecoder.cs) and [Buds4 Pro fixtures](https://github.com/timschneeb/GalaxyBudsClient/tree/89fb91e2c8e6a05975691f2133b750cfb4a1fce8/GalaxyBudsClient.Tests/Buds4Pro) helped cross-check the SM-R640 layout.

The Mac and Galaxy phone feature draws on [id6917824’s multipoint research and device reports](https://github.com/timschneeb/GalaxyBudsClient/pull/729) and [hoshsadiq’s Buds4 Pro macOS focus experiments](https://github.com/hoshsadiq/buds4-pro-poc). MyBuds implements its own Swift session and playback policy.

The SM-R540 implementation references the [Buds4 device specification](https://github.com/timschneeb/GalaxyBudsClient/blob/89fb91e2c8e6a05975691f2133b750cfb4a1fce8/GalaxyBudsClient/Model/Specifications/Buds4DeviceSpec.cs), the [shorter Buds4 status test](https://github.com/timschneeb/GalaxyBudsClient/blob/89fb91e2c8e6a05975691f2133b750cfb4a1fce8/GalaxyBudsClient.Tests/Buds4Pro/ExtendedStatusUpdateTests.cs) and [Samsung’s feature matrix](https://image-us.samsung.com/us/wearables/galaxy-buds4/images/Buds4_Series_Available_Features_by_Device.pdf).

Product photography included in the 1.4.1 download and shown in the UI previews and website belongs to Samsung Electronics. The optional script references Samsung’s [Buds4](https://www.samsung.com/us/audio-sound/galaxy-buds4/), [Buds4 Pro](https://www.samsung.com/us/audio-sound/galaxy-buds4-pro/) and [UK black Pro](https://www.samsung.com/uk/audio-sound/galaxy-buds/galaxy-buds4-pro-black-sm-r640nzkaeub/) galleries. Samsung images are outside the project’s MIT license.

Buds4 series interoperability work also drew on local analysis of Samsung Galaxy Wearable and the separate Galaxy Buds plugin (`com.samsung.accessory.budsunitemgr`, version 9.0.10.3700) using [JADX](https://github.com/skylot/jadx), plus tests on paired hardware. The repository contains the Swift implementation. Samsung and Galaxy Buds are trademarks of Samsung Electronics. This is an independent project with no Samsung affiliation or endorsement.
