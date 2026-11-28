# TV House Ads · Roku SDK

A SceneGraph component. Copy `components/SolinnAds/` into your channel and add it as the last child of your Scene.

```xml
<SolinnAds id="ads" appKey="your-app-key" />
```

```brightscript
m.ads = m.top.findNode("ads")
m.ads.observeField("upgrade", "openPremium")
m.ads.observeField("result", "onAdResult")   ' true if an advert showed
m.ads.moment = "menu"                        ' at each moment
```

Fields: `tier` ("free" or "premium"), `kids` (true sends no RIDA), `sandboxKey`, `installedApps` (other app keys of yours on this device), `hideAd` (set true when your app leaves the screen).

Adverts that take focus (overlay, pause panel, screensaver) hold focus until dismissed and give it back to the node that had it. Corner and bottom adverts never take focus.

Unit tests for the logic run in the `brs` interpreter: `pnpm test`. Certification on a real Roku device is still to do; see docs/SDK-CERTIFICATION.md.
