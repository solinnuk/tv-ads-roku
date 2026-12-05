' TV House Ads for Roku: request, render, report. Every failure is silent.

Sub init()
    di = CreateObject("roDeviceInfo")
    m.state = {
        appKey: "", tier: "free", kids: false, sandboxKey: "", endpoint: "https://ads.solinn.uk",
        session: di.GetRandomUUID(), seconds: 0, last: "", installed: [],
        deviceId: "", limitAdTracking: false
    }
    m.launched = CreateObject("roTimespan")
    m.frame = m.top.findNode("frame")
    m.scrim = m.top.findNode("scrim")
    m.poster = m.top.findNode("poster")
    m.labelBg = m.top.findNode("labelBg")
    m.skip = m.top.findNode("skip")
    m.enlargedGroup = m.top.findNode("enlarged")
    m.bigQr = m.top.findNode("bigQr")
    m.shortUrl = m.top.findNode("shortUrl")
    m.tick = m.top.findNode("tick")
    m.loadTimeout = m.top.findNode("loadTimeout")
    m.tick.observeField("fire", "onTick")
    m.loadTimeout.observeField("fire", "onLoadTimeout")
    m.poster.observeField("loadStatus", "onLoadStatus")
    m.enter = m.top.findNode("enter")
    m.enterMove = m.top.findNode("enterMove")
    m.leave = m.top.findNode("leave")
    m.leaveMove = m.top.findNode("leaveMove")
    m.leaveFade = m.top.findNode("leaveFade")
    m.leave.observeField("state", "onLeaveState")
    m.ad = invalid
    m.pending = invalid
    m.isEnlarged = false
    m.ctaSent = false
    m.prevFocus = invalid
    ' shown: an advert is on screen and counted. leaving: the frame is still fading out after one.
    m.shown = false
    m.leaving = false
End Sub

Sub readOptions()
    m.state.appKey = m.top.appKey
    m.state.tier = m.top.tier
    if m.state.tier <> "premium" then m.state.tier = "free"
    m.state.kids = m.top.kids
    m.state.sandboxKey = m.top.sandboxKey
    m.state.endpoint = m.top.endpoint
    m.state.installed = []
    if m.top.installedApps <> invalid then m.state.installed = m.top.installedApps
    m.state.seconds = m.launched.TotalSeconds()
    m.state.deviceId = ""
    m.state.limitAdTracking = false
    ' Kids mode reads no device ID at all (05, 10).
    if not m.state.kids then
        di = CreateObject("roDeviceInfo")
        m.state.limitAdTracking = di.IsRIDADisabled()
        m.state.deviceId = di.GetRIDA()
    end if
End Sub

Sub onMoment()
    if m.ad <> invalid or m.pending <> invalid or m.top.appKey = "" then
        m.top.result = false
        return
    end if
    readOptions()
    task = CreateObject("roSGNode", "SolinnAdsTask")
    task.mode = "get"
    task.url = SolinnAds_Url(m.state, m.top.moment)
    task.observeField("done", "onFetched")
    m.pending = task
    task.control = "RUN"
End Sub

Sub onFetched()
    task = m.pending
    m.pending = invalid
    if task = invalid then return
    ad = invalid
    if task.status = 200 then ad = SolinnAds_Parse(task.text)
    if ad = invalid then
        m.top.result = false
        return
    end if
    clearFrame()
    m.ad = ad
    m.ctaSent = false
    m.isEnlarged = false
    m.elapsed = 0
    f = SolinnAds_Frame(ad)
    m.poster.translation = [f.x, f.y]
    m.poster.width = f.w
    m.poster.height = f.h
    m.labelBg.translation = [f.x + 16, f.y + 16]
    m.skip.translation = [f.x + f.w - 436, f.y + f.h - 56]
    m.scrim.visible = ad.surface = "overlay" or ad.surface = "screensaver"
    m.poster.uri = ad.imageUrl
    m.loadTimeout.control = "start"
End Sub

Sub onLoadStatus()
    if m.ad = invalid or m.shown then return
    if m.poster.loadStatus = "ready" then
        m.loadTimeout.control = "stop"
        showAd()
    else if m.poster.loadStatus = "failed" then
        m.loadTimeout.control = "stop"
        reset()
        m.top.result = false
    end if
End Sub

Sub onLoadTimeout()
    if m.ad <> invalid and not m.shown then
        reset()
        m.top.result = false
    end if
End Sub

Sub showAd()
    m.shown = true
    motion = SolinnAds_Motion(m.ad)
    m.frame.opacity = 0
    m.frame.translation = motion.offset
    m.enterMove.keyValue = [motion.offset, [0, 0]]
    m.enter.duration = motion.inSeconds
    m.frame.visible = true
    m.enter.control = "start"
    updateSkip()
    if m.ad.takesFocus then
        m.prevFocus = focusedLeaf()
        m.top.setFocus(true)
    end if
    m.state.last = m.ad.id
    report("impression")
    m.tick.control = "start"
    m.top.result = true
End Sub

Function focusedLeaf() as Dynamic
    node = m.top.getScene()
    while node <> invalid and node.focusedChild <> invalid and not node.focusedChild.isSameNode(node)
        node = node.focusedChild
    end while
    return node
End Function

Sub updateSkip()
    if m.ad = invalid then return
    m.skip.visible = m.ad.takesFocus
    m.skip.text = SolinnAds_SkipLabel(m.ad, m.elapsed)
End Sub

Sub onTick()
    if m.ad = invalid then return
    m.elapsed = m.elapsed + 1
    updateSkip()
    if not m.isEnlarged and SolinnAds_IsComplete(m.ad, m.elapsed) then finish("complete")
End Sub

Sub report(eventType as String)
    if m.ad = invalid then return
    task = CreateObject("roSGNode", "SolinnAdsTask")
    task.mode = "post"
    endpoint = m.state.endpoint
    while Right(endpoint, 1) = "/"
        endpoint = Left(endpoint, Len(endpoint) - 1)
    end while
    task.url = endpoint + "/v1/ad/events"
    task.body = SolinnAds_EventBody(m.ad.impressionToken, eventType)
    task.control = "RUN"
End Sub

' eventType "" removes the advert without reporting (the app hid it).
' animate false removes it at once, for when the channel itself is leaving the screen.
Sub finish(eventType as String, animate = true as Boolean)
    if eventType <> "" then report(eventType)
    restoreFocus()
    animate = animate and m.shown and m.ad <> invalid
    if animate then
        ' From here the advert is gone as far as the SDK and the app are concerned; only the picture lingers.
        ' Set leaving first so reset() leaves the frame for the fade-out.
        motion = SolinnAds_Motion(m.ad)
        m.enter.control = "stop"
        m.leaveMove.keyValue = [m.frame.translation, motion.offset]
        m.leaveFade.keyValue = [m.frame.opacity, 0.0]
        m.leave.duration = motion.outSeconds
        m.leaving = true
    end if
    reset()
    if animate then m.leave.control = "start"
End Sub

Sub restoreFocus()
    if m.prevFocus <> invalid then m.prevFocus.setFocus(true)
    m.prevFocus = invalid
End Sub

' Clears the advert's state. The frame is cleared by clearFrame(), now or after the fade-out.
Sub reset()
    m.tick.control = "stop"
    m.enlargedGroup.visible = false
    m.ad = invalid
    m.shown = false
    m.isEnlarged = false
    if not m.leaving then clearFrame()
End Sub

Sub clearFrame()
    m.leaving = false
    m.enter.control = "stop"
    m.leave.control = "stop"
    m.frame.visible = false
    m.frame.opacity = 1
    m.frame.translation = [0, 0]
    m.poster.uri = ""
End Sub

Sub onLeaveState()
    if m.leaving and m.leave.state = "stopped" then clearFrame()
End Sub

Sub onHide()
    if m.ad <> invalid then finish("", false)
End Sub

Sub doCta()
    if m.ctaSent then return
    m.ctaSent = true
    report("cta")
    action = m.ad.action
    if action.type = "upgrade" then
        m.top.upgrade = true
        finish("")
    else if action.type = "store" and action.storeId <> "" then
        CreateObject("roAppManager").ShowChannelStoreSpringboard(action.storeId)
    else if action.type = "qr" then
        m.bigQr.uri = action.qrUrl
        m.shortUrl.text = action.shortUrl
        m.enlargedGroup.visible = true
        m.isEnlarged = true
    end if
End Sub

Function onKeyEvent(key as String, press as Boolean) as Boolean
    if not press or m.ad = invalid or not m.shown then return false
    r = SolinnAds_OnKey(m.ad, key, m.elapsed, m.isEnlarged)
    if r = "pass" then return false
    if r = "dismiss" then finish("dismiss")
    if r = "cta" then
        if m.ctaSent and m.ad.action.type = "qr" then
            m.enlargedGroup.visible = true
            m.isEnlarged = true
        else
            doCta()
        end if
    end if
    if r = "shrink" then
        m.enlargedGroup.visible = false
        m.isEnlarged = false
    end if
    return true
End Function
