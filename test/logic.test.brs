' Unit tests for SolinnAdsLogic.brs. Run with `pnpm test` (brs interpreter).
Sub Main()
    m.count = 0
    testUrl()
    testUrlKids()
    testUrlSandbox()
    testParse()
    testParseRejects()
    testFrames()
    testMotion()
    testStatus()
    testQrOnScreen()
    testUrlFormats()
    testAnimated()
    testAnimatedFallsBack()
    testCanAnimate()
    testAnimationSteps()
    testKeys()
    testSkip()
    print "ALL " + m.count.ToStr() + " PASSED"
End Sub

Sub check(name as String, actual as Dynamic, expected as Dynamic)
    m.count = m.count + 1
    if FormatJson(actual) <> FormatJson(expected) then
        print "FAIL " + name + ": got " + FormatJson(actual) + " want " + FormatJson(expected)
    end if
End Sub

Function baseState() as Object
    return {
        appKey: "quiz-roku-a1b2", tier: "premium", kids: false, sandboxKey: "",
        endpoint: "https://tvapi.solinn.uk/", session: "11111111-2222-3333-4444-555555555555",
        seconds: 42, last: "", installed: ["puzzle-roku-c3d4"],
        deviceId: "RIDA-1", limitAdTracking: true, animated: false
    }
End Function

Sub testUrl()
    u = SolinnAds_Url(baseState(), "menu")
    check("url", u, "https://tvapi.solinn.uk/v1/ad?app=quiz-roku-a1b2&moment=menu&tier=premium&session=11111111-2222-3333-4444-555555555555&t=42&has=puzzle-roku-c3d4&device=RIDA-1&lat=1")
    s = baseState()
    s.last = "ad_9"
    s.installed = []
    s.limitAdTracking = false
    check("url last", SolinnAds_Url(s, "pause"), "https://tvapi.solinn.uk/v1/ad?app=quiz-roku-a1b2&moment=pause&tier=premium&session=11111111-2222-3333-4444-555555555555&t=42&last=ad_9&device=RIDA-1")
End Sub

Sub testUrlKids()
    s = baseState()
    s.kids = true
    check("kids sends no device", Instr(1, SolinnAds_Url(s, "menu"), "device="), 0)
End Sub

Sub testUrlSandbox()
    s = baseState()
    s.sandboxKey = "sbx_abc"
    s.deviceId = ""
    s.installed = []
    check("sandbox", SolinnAds_Url(s, "game_over"), "https://tvapi.solinn.uk/v1/ad?app=sbx_abc&moment=game_over&tier=premium&session=11111111-2222-3333-4444-555555555555&t=42&for=quiz-roku-a1b2")
End Sub

Function body(over as Object) as String
    a = {
        id: "ad_1", surface: "overlay", corner: "bottom_right", imageUrl: "https://tvapi.solinn.uk/i/x.webp",
        width: 1920, height: 1080, displaySeconds: 15, skippableAfterSeconds: 5, ctaLabel: "Press OK to get it",
        action: { type: "qr", qrUrl: "https://tvapi.solinn.uk/q/v.png", shortUrl: "https://go.solinn.uk/x?s=k" },
        impressionToken: "tok"
    }
    a.Append(over)
    return FormatJson({ ad: a, rotateAfterSeconds: 15 })
End Function

Sub testParse()
    ad = SolinnAds_Parse(body({}))
    check("parse id", ad.id, "ad_1")
    check("parse action", ad.action.type, "qr")
    check("parse takesFocus", ad.takesFocus, true)
    check("parse skip", ad.skippableAfterSeconds, 5)
    corner = SolinnAds_Parse(body({ surface: "corner", width: 640, height: 360 }))
    check("corner no focus", corner.takesFocus, false)
    up = SolinnAds_Parse(body({ surface: "pause_panel", action: { type: "upgrade" } }))
    check("upgrade", up.action.type, "upgrade")
End Sub

Sub testParseRejects()
    check("bad json", SolinnAds_Parse("not json"), invalid)
    check("empty", SolinnAds_Parse(""), invalid)
    check("unknown surface", SolinnAds_Parse(body({ surface: "banner" })), invalid)
    check("no token", SolinnAds_Parse(body({ impressionToken: "" })), invalid)
    check("no ad", SolinnAds_Parse("{}"), invalid)
End Sub

Sub testFrames()
    c = SolinnAds_Parse(body({ surface: "corner", corner: "bottom_right", width: 640, height: 360 }))
    check("corner br", SolinnAds_Frame(c), { x: 1156, y: 656, w: 640, h: 360 })
    c.corner = "top_left"
    check("corner tl", SolinnAds_Frame(c), { x: 124, y: 64, w: 640, h: 360 })
    b = SolinnAds_Parse(body({ surface: "bottom", width: 1600, height: 300 }))
    check("bottom", SolinnAds_Frame(b), { x: 160, y: 740, w: 1600, h: 300 })
    p = SolinnAds_Parse(body({ surface: "pause_panel", width: 640, height: 900 }))
    check("pause", SolinnAds_Frame(p), { x: 1156, y: 90, w: 640, h: 900 })
    check("overlay", SolinnAds_Frame(SolinnAds_Parse(body({}))), { x: 0, y: 0, w: 1920, h: 1080 })
    check("qr overlay", SolinnAds_QrBox("overlay"), { x: 1412, y: 632, w: 360, h: 360 })
End Sub

Sub testMotion()
    c = SolinnAds_Parse(body({ surface: "corner", corner: "bottom_right", width: 640, height: 360 }))
    check("motion corner right", SolinnAds_Motion(c).offset, [48, 0])
    check("motion times", SolinnAds_Motion(c).inSeconds, 0.25)
    check("pulse after", SolinnAds_Motion(c).pulseAfter, 2)
    c = SolinnAds_Parse(body({ surface: "corner", corner: "top_left", width: 640, height: 360 }))
    check("motion corner left", SolinnAds_Motion(c).offset, [-48, 0])
    b = SolinnAds_Parse(body({ surface: "bottom", width: 1600, height: 300 }))
    check("motion bottom", SolinnAds_Motion(b).offset, [0, 48])
    p = SolinnAds_Parse(body({ surface: "pause_panel", width: 640, height: 900 }))
    check("motion pause", SolinnAds_Motion(p).offset, [48, 0])
    check("motion overlay fades only", SolinnAds_Motion(SolinnAds_Parse(body({}))).offset, [0, 0])
    check("motion screensaver fades only", SolinnAds_Motion(SolinnAds_Parse(body({ surface: "screensaver" }))).offset, [0, 0])
End Sub

Sub testStatus()
    dot = " " + Chr(183) + " "
    ad = SolinnAds_Parse(body({}))
    check("status early", SolinnAds_StatusText(ad, 2), "Skip in 3" + dot + "Press OK to get it")
    check("status late", SolinnAds_StatusText(ad, 5), "Press Back to skip" + dot + "Press OK to get it")
    ad.ctaLabel = ""
    check("status no cta", SolinnAds_StatusText(ad, 5), "Press Back to skip")
    o = SolinnAds_Parse(body({}))
    check("status box overlay", SolinnAds_StatusBox(o, SolinnAds_Frame(o)), { x: 24, bottom: 1060, maxWidth: 1872, lines: 0 })
    p = SolinnAds_Parse(body({ surface: "pause_panel", width: 640, height: 900 }))
    check("status box pause, over the QR", SolinnAds_StatusBox(p, SolinnAds_Frame(p)), { x: 24, bottom: 544, maxWidth: 592, lines: 2 })
    u = SolinnAds_Parse(body({ surface: "pause_panel", width: 640, height: 900, action: { type: "upgrade" } }))
    check("status box pause upgrade", SolinnAds_StatusBox(u, SolinnAds_Frame(u)), { x: 24, bottom: 880, maxWidth: 592, lines: 0 })
End Sub

Sub testQrOnScreen()
    o = SolinnAds_Parse(body({}))
    check("qr on screen overlay", SolinnAds_QrOnScreen(o, SolinnAds_Frame(o)), { x: 1412, y: 632, size: 360 })
    p = SolinnAds_Parse(body({ surface: "pause_panel", width: 640, height: 900 }))
    check("qr on screen pause", SolinnAds_QrOnScreen(p, SolinnAds_Frame(p)), { x: 1316, y: 646, size: 320 })
    b = SolinnAds_Parse(body({ surface: "bottom", width: 1600, height: 300 }))
    check("qr on screen bottom", SolinnAds_QrOnScreen(b, SolinnAds_Frame(b)), { x: 1480, y: 760, size: 260 })
End Sub

Sub testKeys()
    ad = SolinnAds_Parse(body({}))
    ' Before the skip time Back does nothing; OK always opens the QR.
    check("back early", SolinnAds_OnKey(ad, "back", 2, false), "none")
    check("back late", SolinnAds_OnKey(ad, "back", 5, false), "dismiss")
    check("ok qr", SolinnAds_OnKey(ad, "OK", 0, false), "cta")
    check("ok when enlarged", SolinnAds_OnKey(ad, "OK", 0, true), "none")
    check("back when enlarged", SolinnAds_OnKey(ad, "back", 0, true), "shrink")
    check("other key consumed", SolinnAds_OnKey(ad, "left", 0, false), "none")
    corner = SolinnAds_Parse(body({ surface: "corner", width: 640, height: 360 }))
    check("corner passes keys", SolinnAds_OnKey(corner, "OK", 9, false), "pass")
End Sub

Sub testSkip()
    ad = SolinnAds_Parse(body({}))
    check("skip label early", SolinnAds_SkipLabel(ad, 2), "Skip in 3")
    check("skip label late", SolinnAds_SkipLabel(ad, 5), "Press Back to skip")
    check("complete", SolinnAds_IsComplete(ad, 15), true)
    check("not complete", SolinnAds_IsComplete(ad, 14), false)
    ad.displaySeconds = invalid
    check("no display limit", SolinnAds_IsComplete(ad, 9999), false)
End Sub

Sub testUrlFormats()
    s = baseState()
    s.animated = true
    s.deviceId = ""
    s.installed = []
    check("url formats", SolinnAds_Url(s, "menu"), "https://tvapi.solinn.uk/v1/ad?app=quiz-roku-a1b2&moment=menu&tier=premium&session=11111111-2222-3333-4444-555555555555&t=42&formats=image%2Canimated")
    check("no formats on a still-only device", Instr(1, SolinnAds_Url(baseState(), "menu"), "formats="), 0)
End Sub

Function animatedBody(over as Object) as String
    a = {
        surface: "corner", width: 640, height: 360, format: "animated",
        animationUrl: "https://tvapi.solinn.uk/a/x.webp", animationMimeType: "video/webp",
        stillUrl: "https://tvapi.solinn.uk/i/still.webp", qrBox: { left: 350, top: 70, size: 270 }
    }
    a.Append(over)
    return body(a)
End Function

Sub testAnimated()
    ad = SolinnAds_Parse(animatedBody({}))
    check("animated format", ad.format, "animated")
    check("animated animation", ad.animation, { url: "https://tvapi.solinn.uk/a/x.webp", mimeType: "video/webp", loops: 3 })
    check("animated still is the picture", ad.imageUrl, "https://tvapi.solinn.uk/i/still.webp")
    check("animated qr box", ad.qrBox, { x: 350, y: 70, w: 270, h: 270 })
    check("qr on screen from qrBox", SolinnAds_QrOnScreen(ad, SolinnAds_Frame(ad)), { x: 1506, y: 726, size: 270 })
    lottie = SolinnAds_Parse(animatedBody({ animationMimeType: "video/lottie+json" }))
    check("lottie", lottie.animation.mimeType, "video/lottie+json")
    still = SolinnAds_Parse(body({}))
    check("image format by default", still.format, "image")
    check("image has no animation", still.animation, invalid)
    check("image has no qr box", still.qrBox, invalid)
    p = SolinnAds_Parse(animatedBody({ surface: "pause_panel", width: 640, height: 900, qrBox: { left: 160, top: 500, size: 320 } }))
    check("status box follows qrBox", SolinnAds_StatusBox(p, SolinnAds_Frame(p)).bottom, 488)
End Sub

' An animated advert the SDK can't play still shows: its still, with the QR code drawn separately.
Sub testAnimatedFallsBack()
    check("mp4 not played", SolinnAds_Parse(animatedBody({ animationMimeType: "video/mp4" })).animation, invalid)
    check("gif not played", SolinnAds_Parse(animatedBody({ animationMimeType: "image/gif" })).animation, invalid)
    check("no url", SolinnAds_Parse(animatedBody({ animationUrl: "" })).animation, invalid)
    ov = SolinnAds_Parse(animatedBody({ surface: "overlay", width: 1920, height: 1080 }))
    check("overlay stays still", ov.animation, invalid)
    check("overlay still keeps format", ov.format, "animated")
    noStill = SolinnAds_Parse(animatedBody({ stillUrl: "" }))
    check("no stillUrl uses imageUrl", noStill.imageUrl, "https://tvapi.solinn.uk/i/x.webp")
    check("bad qrBox ignored", SolinnAds_Parse(animatedBody({ qrBox: { left: 1, top: 2 } })).qrBox, invalid)
    check("video format rejected", SolinnAds_Parse(body({ format: "vast_video" })), invalid)
End Sub

Sub testCanAnimate()
    check("current model", SolinnAds_CanAnimate("4850X", 40), true)
    check("Littlefield", SolinnAds_CanAnimate("3700X", 10), false)
    check("Roku TV Liberty", SolinnAds_CanAnimate("5000X", 10), false)
    check("memory high", SolinnAds_CanAnimate("4850X", 80), false)
    check("memory just under", SolinnAds_CanAnimate("4850X", 79), true)
End Sub

Sub testAnimationSteps()
    check("downloading", SolinnAds_AnimationStep("downloading", false, 0, 3), "wait")
    check("first frame", SolinnAds_AnimationStep("first", false, 0, 3), "show")
    check("error", SolinnAds_AnimationStep("error", true, 0, 3), "fallback")
    check("stop before play", SolinnAds_AnimationStep("stop", false, 0, 3), "wait")
    check("loop again", SolinnAds_AnimationStep("stop", true, 1, 3), "again")
    check("hold after the last loop", SolinnAds_AnimationStep("stop", true, 2, 3), "hold")
End Sub
