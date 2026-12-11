# TV House Ads · Roku SDK

A SceneGraph component that shows your TV House Ads adverts in a Roku channel. Roku has no package manager, so you add the SDK by copying one folder into your channel.

## Install

1. Get the SDK: clone this repository, or download a release from the Releases page (pick the newest `v` tag).
2. Copy `components/SolinnAds/` into your channel's `components/` folder, so the files end up at `pkg:/components/SolinnAds/`.
3. Add one `SolinnAds` node as the last child of your main Scene, so adverts draw on top.

## Use

Your app key and sandbox key are on the app's **Integration** tab in the dashboard.

```xml
<SolinnAds id="ads" appKey="your-app-key" />
```

Or create it in code, in your scene's `init()`:

```brightscript
m.ads = m.top.createChild("SolinnAds")
m.ads.appKey = "your-app-key"
m.ads.tier = "free"                          ' or "premium"
' Testing? m.ads.sandboxKey = "sbx_..."
m.ads.observeField("upgrade", "openPremium") ' viewer pressed OK on an upgrade advert
m.ads.observeField("result", "onAdResult")   ' true if an advert showed
```

At each moment:

```brightscript
m.ads.moment = "menu"   ' launch, menu, pause, level_complete, game_over, idle or gameplay
```

The component is configured through fields, not functions:

| Field | Meaning |
| --- | --- |
| `appKey` | Your app key. Required. |
| `tier` | `"free"` or `"premium"`. |
| `kids` | `true` sends no RIDA. |
| `sandboxKey` | Set while testing: always returns a test advert marked "Sandbox", never counted in Insights or your quota. Clear it to go live. |
| `installedApps` | Other app keys of yours installed on this device. |
| `moment` | Set at each moment to request an advert. |
| `result` | Set by the SDK: `true` if an advert showed, `false` if nothing did (always set, within about 1.5 s). |
| `upgrade` | Set by the SDK when the viewer presses OK on an upgrade advert. |
| `hideAd` | Set `true` when your channel leaves the screen. |

Adverts that take focus (overlay, pause panel) hold focus until dismissed and give it back to the node that had it. Corner and bottom adverts never take focus.

Adverts slide in from the nearest edge while fading in (0.25 s), and leave the same way (0.2 s); full-screen adverts only fade. Adverts that take focus show a status line along the bottom with the skip countdown and the call to action (above the QR code on the pause panel); it pulses once, 2 s in, to draw the eye. When a viewer presses OK on a QR advert, the code grows out of the advert to the middle of the screen (0.3 s) and shrinks back when they press Back (0.2 s). Setting `hideAd` removes the advert at once, with no animation. Every failure is silent: on an error or timeout nothing shows and your channel carries on.

### Animated adverts

Corner, bottom and pause-panel adverts can be animated: a short animated WebP or Lottie file played with Roku's `AnimatedImage` node, up to three loops, then it holds its last frame. The SDK asks for them (`formats=image,animated`) only when the device can play them: not on the models without `AnimatedImage` (Liberty, Littlefield, Austin, Briscoe, Ft. Worth, Gilbert, Amarillo), and not while the app uses 80 % or more of its memory limit. The still image always loads first and is what counts as the impression; the animation covers it once its first frame is ready, and if the animation fails the still stays. On full-screen surfaces animated adverts show their still.

Roku advises one animation on screen at a time. Avoid running your own animations while an animated advert shows.

## Roku certification

**Declare this SDK when you submit your channel.** Roku requires partners to disclose every non-Roku SDK or library that inserts video, audio or banner adverts, and may approve or refuse it (Roku advertising requirements, ADS 1.1). In the submission, say that the channel uses the TV House Ads SDK from SOLINN CLOUD LTD to show image adverts for your own apps (stills, and animated WebP or Lottie on corner, bottom and pause-panel adverts), served from `tvapi.solinn.uk`, with no third-party demand and no video.

Other rules this SDK follows for you:

- No screensaver. Roku only allows screensavers in standalone screensaver apps (certification 4.5), so the server never sends the `screensaver` surface to Roku apps.
- No deprecated network calls: the SDK doesn't use `InitClientCertificates()`, which Roku's Static Analysis blocks from 1 April 2027.
- Back returns focus to your channel, and every failure is silent.

## Status

Version 1.0.1, pre-certification: the logic is unit-tested, but on-device certification is not finished yet.

## Development

Unit tests for the logic run in the `brs` interpreter:

```sh
pnpm install
pnpm test
```

## Licence

MIT, © SOLINN CLOUD LTD. See [LICENSE](LICENSE). The SDK only shows adverts from TV House Ads, which needs an app key from [app.solinn.uk](https://app.solinn.uk).

Using an AI coding assistant? Point it at the step-by-step guide at https://app.solinn.uk/docs/roku.md.
