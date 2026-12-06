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

' state: appKey, tier, kids, sandboxKey, endpoint, session, seconds, last, installed, deviceId, limitAdTracking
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
    ad = {
        id: SolinnAds_Str(a.id),
        surface: surface,
        corner: SolinnAds_Str(a.corner),
        imageUrl: SolinnAds_Str(a.imageUrl),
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
    q = SolinnAds_QrBox(ad.surface)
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
        return { x: 24, bottom: Int(SolinnAds_QrBox("pause_panel").y * k) - 12, maxWidth: f.w - 48, lines: 2 }
    end if
    return { x: 24, bottom: f.h - 20, maxWidth: f.w - 48, lines: 0 }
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
