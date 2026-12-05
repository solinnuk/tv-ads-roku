' TV House Ads: pure logic shared by the SolinnAds component and its Task.
' No SceneGraph calls here, so it runs under the brs interpreter in tests.

Function SolinnAds_Escape(s as String) as String
    safe = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_.~"
    hex = "0123456789ABCDEF"
    out = ""
    for i = 1 to Len(s)
        c = Mid(s, i, 1)
        if Instr(1, safe, c) > 0 then
            out = out + c
        else
            code = Asc(c)
            if code > 255 then code = 63
            out = out + "%" + Mid(hex, (code \ 16) + 1, 1) + Mid(hex, (code mod 16) + 1, 1)
        end if
    end for
    return out
End Function

' state: appKey, tier, kids, sandboxKey, endpoint, session, seconds, last, installed, deviceId, limitAdTracking, animated
Function SolinnAds_Url(state as Object, moment as String) as String
    endpoint = state.endpoint
    while Right(endpoint, 1) = "/"
        endpoint = Left(endpoint, Len(endpoint) - 1)
    end while
    app = state.appKey
    if state.sandboxKey <> "" then app = state.sandboxKey
    q = "app=" + SolinnAds_Escape(app)
    q = q + "&moment=" + SolinnAds_Escape(moment)
    q = q + "&tier=" + SolinnAds_Escape(state.tier)
    q = q + "&session=" + SolinnAds_Escape(state.session)
    q = q + "&t=" + Int(state.seconds).ToStr()
    if state.sandboxKey <> "" then q = q + "&for=" + SolinnAds_Escape(state.appKey)
    if state.last <> "" then q = q + "&last=" + SolinnAds_Escape(state.last)
    if state.installed.Count() > 0 then
        has = ""
        n = 0
        for each k in state.installed
            if n < 100 then
                if n > 0 then has = has + ","
                has = has + k
                n = n + 1
            end if
        end for
        q = q + "&has=" + SolinnAds_Escape(has)
    end if
    ' formats: what this device can show, so the server only picks animated creatives for it (04).
    if state.animated then q = q + "&formats=" + SolinnAds_Escape("image,animated")
    if not state.kids and state.deviceId <> "" then
        q = q + "&device=" + SolinnAds_Escape(state.deviceId)
        if state.limitAdTracking then q = q + "&lat=1"
    end if
    return endpoint + "/v1/ad?" + q
End Function

Function SolinnAds_Str(v as Dynamic) as String
    if v = invalid then return ""
    t = Type(v)
    if t = "roString" or t = "String" then return v
    return ""
End Function

Function SolinnAds_Num(v as Dynamic, fallback as Dynamic) as Dynamic
    if v = invalid then return fallback
    t = Type(v)
    if t = "roInt" or t = "Integer" or t = "roFloat" or t = "Float" or t = "Double" or t = "roDouble" or t = "LongInteger" or t = "roLongInteger" then return Int(v)
    return fallback
End Function

' Parses a 200 body. Returns invalid for anything unexpected (fail silently).
Function SolinnAds_Parse(text as String) as Dynamic
    if text = "" then return invalid
    j = ParseJson(text)
    if j = invalid or Type(j) <> "roAssociativeArray" then return invalid
    a = j.ad
    if a = invalid or Type(a) <> "roAssociativeArray" then return invalid
    surface = SolinnAds_Str(a.surface)
    surfaces = { corner: false, bottom: false, pause_panel: true, overlay: true, screensaver: true }
    if not surfaces.DoesExist(surface) then return invalid
    act = a.action
    if act = invalid or Type(act) <> "roAssociativeArray" then return invalid
    actionType = SolinnAds_Str(act.type)
    action = { type: actionType }
    if actionType = "qr" then
        action.qrUrl = SolinnAds_Str(act.qrUrl)
        action.shortUrl = SolinnAds_Str(act.shortUrl)
        if action.qrUrl = "" then return invalid
    else if actionType = "store" then
        action.storeUrl = SolinnAds_Str(act.storeUrl)
        action.storeId = SolinnAds_Str(act.storeId)
    else if actionType <> "upgrade" then
        return invalid
    end if
    ' format: "image" (a still, QR code composed in) or "animated" (an animation plus a still
    ' without the QR code, which the SDK draws). Anything else this SDK can't show.
    format = SolinnAds_Str(a.format)
    if format = "" then format = "image"
    if format <> "image" and format <> "animated" then return invalid
    imageUrl = SolinnAds_Str(a.imageUrl)
    animation = invalid
    if format = "animated" then
        still = SolinnAds_Str(a.stillUrl)
        if still <> "" then imageUrl = still
        animation = SolinnAds_Animation(a, surface)
    end if
    ad = {
        id: SolinnAds_Str(a.id),
        format: format,
        animation: animation,
        qrBox: SolinnAds_ParseQrBox(a.qrBox),
        surface: surface,
        corner: SolinnAds_Str(a.corner),
        imageUrl: imageUrl,
        width: SolinnAds_Num(a.width, 0),
        height: SolinnAds_Num(a.height, 0),
        displaySeconds: SolinnAds_Num(a.displaySeconds, invalid),
        skippableAfterSeconds: SolinnAds_Num(a.skippableAfterSeconds, 0),
        ctaLabel: SolinnAds_Str(a.ctaLabel),
        action: action,
        impressionToken: SolinnAds_Str(a.impressionToken),
        sandbox: a.sandbox = true,
        takesFocus: surfaces[surface]
    }
    if ad.corner = "" then ad.corner = "bottom_right"
    if ad.id = "" or ad.imageUrl = "" or ad.impressionToken = "" or ad.width <= 0 or ad.height <= 0 then return invalid
    return ad
End Function

' The animation of an "animated" advert, or invalid to show its still: only on the small surfaces,
' and only animated WebP or Lottie (a VP9 MP4 in AnimatedImage may count as a video ad on Roku).
Function SolinnAds_Animation(a as Object, surface as String) as Dynamic
    if surface <> "corner" and surface <> "bottom" and surface <> "pause_panel" then return invalid
    url = SolinnAds_Str(a.animationUrl)
    mimeType = SolinnAds_Str(a.animationMimeType)
    if url = "" then return invalid
    if mimeType <> "video/webp" and mimeType <> "video/lottie+json" then return invalid
    return { url: url, mimeType: mimeType, loops: 3 }
End Function

' qrBox from the response: { left, top, size } in the surface's own pixels. invalid if absent or malformed.
Function SolinnAds_ParseQrBox(b as Dynamic) as Dynamic
    if b = invalid or Type(b) <> "roAssociativeArray" then return invalid
    x = SolinnAds_Num(b.left, -1)
    y = SolinnAds_Num(b.top, -1)
    size = SolinnAds_Num(b.size, 0)
    if x < 0 or y < 0 or size <= 0 then return invalid
    return { x: x, y: y, w: size, h: size }
End Function

' Models without AnimatedImage (Liberty, Littlefield, Austin, Briscoe, Ft. Worth, Gilbert, Amarillo),
' as roDeviceInfo.GetModel() names them.
Function SolinnAds_CanAnimate(model as String, memoryPercent as Integer) as Boolean
    old = { "3600X": 1, "3700X": 1, "3710X": 1, "3800X": 1, "3810X": 1, "3811X": 1, "3900X": 1, "3910X": 1, "3920X": 1, "3921X": 1, "4200X": 1, "5000X": 1, "6000X": 1 }
    if old.DoesExist(model) then return false
    ' Roku's first low-memory threshold is 80 % of the app's limit: show stills from there.
    return memoryPercent < 80
End Function

' What to do as the AnimatedImage's state changes: "show" (a frame is up: show it over the still), "fallback"
' (it failed: keep the still), "again" (a loop ended and more are allowed), "hold" (last loop ended:
' keep the last frame) or "wait".
Function SolinnAds_AnimationStep(state as String, playing as Boolean, loopsDone as Integer, loops as Integer) as String
    if state = "error" then return "fallback"
    if state = "first" or state = "decode" then return "show"
    if state = "stop" and playing then
        if loopsDone + 1 < loops then return "again"
        return "hold"
    end if
    return "wait"
End Function

' Position on the 1920 x 1080 frame, inside the 1720 x 1000 title-safe area.
Function SolinnAds_Frame(ad as Object) as Object
    L = 100 : T = 40 : R = 1820 : B = 1040
    if ad.surface = "corner" then
        left = ad.corner = "top_left" or ad.corner = "bottom_left"
        top = ad.corner = "top_left" or ad.corner = "top_right"
        if left then x = L + 24 else x = R - 24 - ad.width
        if top then y = T + 24 else y = B - 24 - ad.height
        return { x: x, y: y, w: ad.width, h: ad.height }
    else if ad.surface = "bottom" then
        return { x: (1920 - ad.width) \ 2, y: B - ad.height, w: ad.width, h: ad.height }
    else if ad.surface = "pause_panel" then
        return { x: R - 24 - ad.width, y: (1080 - ad.height) \ 2, w: ad.width, h: ad.height }
    end if
    return { x: 0, y: 0, w: 1920, h: 1080 }
End Function

' How an advert moves in and out: it slides "offset" px in from the nearest edge
' while fading in, and leaves the same way. Full-screen surfaces only fade.
Function SolinnAds_Motion(ad as Object) as Object
    dx = 0 : dy = 0
    if ad.surface = "corner" then
        if ad.corner = "top_left" or ad.corner = "bottom_left" then dx = -48 else dx = 48
    else if ad.surface = "bottom" then
        dy = 48
    else if ad.surface = "pause_panel" then
        dx = 48
    end if
    return {
        offset: [dx, dy], inSeconds: 0.25, outSeconds: 0.2,
        pulseAfter: 2, pulseSeconds: 0.6, pulseScale: 1.08,
        qrGrowSeconds: 0.3, qrShrinkSeconds: 0.2
    }
End Function

' Where the small QR code is on screen, given the advert's frame from SolinnAds_Frame().
Function SolinnAds_QrOnScreen(ad as Object, f as Object) as Object
    q = SolinnAds_AdQrBox(ad)
    nominal = 1920
    if ad.surface = "corner" or ad.surface = "pause_panel" then nominal = 640
    if ad.surface = "bottom" then nominal = 1600
    k = f.w / nominal
    return { x: Int(f.x + q.x * k), y: Int(f.y + q.y * k), size: Int(q.w * k) }
End Function

' The status line on adverts that take focus: the skip countdown, then the call to action,
' as on the other SDKs ("Skip in 3 · Press OK to get it").
Function SolinnAds_StatusText(ad as Object, elapsed as Integer) as String
    s = SolinnAds_SkipLabel(ad, elapsed)
    if ad.ctaLabel <> "" then s = s + " " + Chr(183) + " " + ad.ctaLabel
    return s
End Function

' Where the status line sits, in the surface's own pixels: left edge x, bottom edge y, the widest
' it may be, and lines (0 = one line). On the pause panel the QR code fills the bottom middle, so the
' line goes above it (bottom edge 12 px over it) and wraps to two lines, then truncates; upgrade
' adverts have no QR code and keep it at the bottom. Same rule as the web, Android and tvOS SDKs.
Function SolinnAds_StatusBox(ad as Object, f as Object) as Object
    if ad.surface = "pause_panel" and ad.action.type <> "upgrade" then
        k = f.w / 640
        return { x: 24, bottom: Int(SolinnAds_AdQrBox(ad).y * k) - 12, maxWidth: f.w - 48, lines: 2 }
    end if
    return { x: 24, bottom: f.h - 20, maxWidth: f.w - 48, lines: 0 }
End Function

' The QR code's box in the surface's pixels: the one the server sent, or the surface's default.
Function SolinnAds_AdQrBox(ad as Object) as Object
    if ad.qrBox <> invalid then return ad.qrBox
    return SolinnAds_QrBox(ad.surface)
End Function

Function SolinnAds_QrBox(surface as String) as Object
    if surface = "corner" then return { x: 356, y: 76, w: 260, h: 260 }
    if surface = "bottom" then return { x: 1320, y: 20, w: 260, h: 260 }
    if surface = "pause_panel" then return { x: 160, y: 556, w: 320, h: 320 }
    return { x: 1412, y: 632, w: 360, h: 360 }
End Function

' What a remote key does while an advert shows: "pass" (leave it to the app),
' "none" (swallow it), "dismiss", "cta" or "shrink" (close the enlarged QR code).
Function SolinnAds_OnKey(ad as Object, key as String, elapsed as Integer, enlarged as Boolean) as String
    if not ad.takesFocus then return "pass"
    if key = "back" then
        if enlarged then return "shrink"
        if elapsed >= ad.skippableAfterSeconds then return "dismiss"
        return "none"
    end if
    if key = "OK" and not enlarged then return "cta"
    return "none"
End Function

Function SolinnAds_SkipLabel(ad as Object, elapsed as Integer) as String
    left = ad.skippableAfterSeconds - elapsed
    if left > 0 then return "Skip in " + left.ToStr()
    return "Press Back to skip"
End Function

Function SolinnAds_IsComplete(ad as Object, elapsed as Integer) as Boolean
    if ad.displaySeconds = invalid then return false
    return elapsed >= ad.displaySeconds
End Function

Function SolinnAds_EventBody(token as String, eventType as String) as String
    return FormatJson({ token: token, type: eventType })
End Function
