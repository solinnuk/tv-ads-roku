# Certification harness channel

A small Roku channel for on-device certification of the SDK (see `docs/SDK-CERTIFICATION.md` in solinnuk/solinn-tv-ads). It is not a channel to ship.

It shows a menu of moments and toggles (kids, sandbox or live key, tier, a 21-request burst), counts upgrade-handler calls, and prints every outcome to the debug console as `HARNESS …` lines: the `moment()` result with its time in ms, the focused node whenever it changes, and upgrade calls. Press Options (*) to set `hideAd`, as a channel does when it leaves the screen.

## Build and side-load

The Roku must be in developer mode (Home ×3, Up ×2, Right, Left, Right, Left, Right) on the same network.

```sh
cp sample/keys.example.json sample/keys.json   # the Roku app's key and the workspace sandbox key; gitignored
node sample/build.mjs                          # → sample/out/harness.zip, with the SDK from components/SolinnAds
ROKU=192.168.1.50 ROKU_DEV_PASSWORD=... sample/sideload.sh
```

Use the key of an app whose platform is Roku in the dashboard: the sandbox then gives Roku its corner advert instead of a screensaver for `idle`. Set `endpoint` in `keys.json` to an HTTP reverse proxy on your LAN (for example `mitmproxy --mode reverse:https://tvapi.solinn.uk`) to check the request parameters: RIDA, `lat=1`, nothing in kids mode, `formats=`.

## Scripted checks

```sh
ROKU=192.168.1.50 node sample/smoke.mjs
```

It drives the channel over ECP and reads the debug console on port 8085. It checks that the channel runs with no BrightScript errors, that each moment returns a sandbox advert on the right surface, that corner and bottom adverts never take focus, that pause panels and overlays take focus, ignore Back until the skip time and then hand focus back, the QR enlarge and Back sequence, and that `gameplay` shows nothing. It exits non-zero on any failure.

You can also send any command yourself:

```sh
curl -d '' "http://$ROKU:8060/input?moment=pause"
curl -d '' "http://$ROKU:8060/input?kids=true&sandbox=off"
curl -d '' "http://$ROKU:8060/input?burst=21"       # live key: the last calls should log result=false (429)
telnet $ROKU 8085                                   # watch the HARNESS lines
```

Still done by hand: no-network timing (unplug the network, then trigger a moment), title-safe on a real TV, scanning the QR code with a phone, the Limit Ad Tracking setting, animated adverts on a model with and without `AnimatedImage`, and the checks that need a live key.
