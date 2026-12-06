' TV House Ads for Roku: request, render, report. Every failure is silent.

Sub init()
    di = CreateObject("roDeviceInfo")
    m.state = {
        appKey: "", tier: "free", kids: false, sandboxKey: "", endpoint: "https://tvapi.solinn.uk",
        session: di.GetRandomUUID(), seconds: 0, last: "", installed: [],
        deviceId: "", limitAdTracking: false, animated: false
    }
    ' animatable: this device has AnimatedImage (checked once; the memory check is per request).
    m.model = di.GetModel()
    m.animatable = CreateObject("roSGNode", "AnimatedImage") <> invalid
    m.launched = CreateObject("roTimespan")
    m.frame = m.top.findNode("frame")
    m.scrim = m.top.findNode("scrim")
    m.poster = m.top.findNode("poster")
    m.motionLayer = m.top.findNode("motionLayer")
    m.qr = m.top.findNode("qr")
    m.anim = invalid
    m.labelBg = m.top.findNode("labelBg")
    m.status = m.top.findNode("status")
    m.statusBg = m.top.findNode("statusBg")
    m.statusText = m.top.findNode("statusText")
    m.enlargedBg = m.top.findNode("enlargedBg")
    m.pulse = m.top.findNode("pulse")
    m.qrGrow = m.top.findNode("qrGrow")
    m.qrGrowMove = m.top.findNode("qrGrowMove")
    m.qrGrowScale = m.top.findNode("qrGrowScale")
    m.qrShrink = m.top.findNode("qrShrink")
    m.qrShrinkMove = m.top.findNode("qrShrinkMove")
    m.qrShrinkScale = m.top.findNode("qrShrinkScale")
    m.qrShrinkFade = m.top.findNode("qrShrinkFade")
    m.qrShrink.observeField("state", "onQrShrinkState")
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
    ' shrinking: the enlarged QR code is still animating back into the advert.
    m.shrinking = false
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
    m.state.animated = m.animatable and SolinnAds_CanAnimate(m.model, memoryPercent())
End Sub

' How much of the app's memory limit is in use, or 0 where the device can't say.
Function memoryPercent() as Integer
    mon = CreateObject("roAppMemoryMonitor")
    if mon = invalid then return 0
    return mon.GetMemoryLimitPercent()
End Function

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
    m.f = f
    m.statusBox = SolinnAds_StatusBox(ad, f)
    if ad.surface = "overlay" or ad.surface = "screensaver" then
        m.statusText.font = "font:MediumSystemFont"
    else
        m.statusText.font = "font:SmallestSystemFont"
    end if
    if m.statusBox.lines > 0 then
        m.statusText.width = m.statusBox.maxWidth - 28
        m.statusText.wrap = true
        m.statusText.maxLines = m.statusBox.lines
        m.statusText.ellipsizeOnBoundary = true
    else
        m.statusText.width = 0
        m.statusText.wrap = false
        m.statusText.maxLines = 0
    end if
    m.scrim.visible = ad.surface = "overlay" or ad.surface = "screensaver"
    if ad.format = "animated" and ad.action.type = "qr" then
        q = SolinnAds_QrOnScreen(ad, f)
        m.qr.translation = [q.x, q.y]
        m.qr.width = q.size
        m.qr.height = q.size
        m.qr.uri = ad.action.qrUrl
        m.qr.visible = true
    end if
    ' Memory may have risen since the request; then the still is enough.
    if ad.animation <> invalid and m.animatable and SolinnAds_CanAnimate(m.model, memoryPercent()) then startAnimation(ad, f)
    m.poster.uri = ad.imageUrl
    m.loadTimeout.control = "start"
End Sub

' The animation downloads alongside the still and covers it from its first frame. The still is what
' counts for the impression, so a slow or failed animation never holds the advert up.
Sub startAnimation(ad as Object, f as Object)
    anim = CreateObject("roSGNode", "AnimatedImage")
    if anim = invalid then return
    anim.translation = [f.x, f.y]
    anim.width = f.w
    anim.height = f.h
    anim.loadWidth = f.w
    anim.loadHeight = f.h
    anim.loadDisplayMode = "scaleToFit"
    anim.mimeType = ad.animation.mimeType
    anim.visible = false
    anim.observeField("state", "onAnimState")
    anim.uri = ad.animation.url
    m.motionLayer.appendChild(anim)
    m.anim = anim
    m.animPlaying = false
    m.animLoops = 0
End Sub

Sub onAnimState()
    if m.anim = invalid or m.ad = invalid or m.ad.animation = invalid then return
    nextStep = SolinnAds_AnimationStep(m.anim.state, m.animPlaying, m.animLoops, m.ad.animation.loops)
    if nextStep = "show" then
        m.animPlaying = true
        m.anim.visible = true
    else if nextStep = "fallback" then
        removeAnimation()
    else if nextStep = "again" then
        m.animLoops = m.animLoops + 1
        m.anim.control = "play"
    else if nextStep = "hold" then
        m.animPlaying = false
    end if
End Sub

Sub removeAnimation()
    if m.anim = invalid then return
    m.anim.unobserveField("state")
    m.anim.control = "pause"
    m.motionLayer.removeChild(m.anim)
    m.anim = invalid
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
    if m.anim <> invalid then m.anim.control = "play"
    updateStatus()
    if m.ad.takesFocus and m.ad.ctaLabel <> "" then
        m.pulse.delay = motion.pulseAfter
        m.pulse.duration = motion.pulseSeconds
        m.pulse.control = "start"
    end if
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

' Sets the status line's text, sizes its backing to fit, and keeps it bottom-anchored in its box.
Sub updateStatus()
    if m.ad = invalid then return
    m.status.visible = m.ad.takesFocus
    if not m.ad.takesFocus then return
    sb = m.statusBox
    m.statusText.text = SolinnAds_StatusText(m.ad, m.elapsed)
    r = m.statusText.boundingRect()
    w = r.width + 28
    if w > sb.maxWidth then w = sb.maxWidth
    h = r.height + 12
    m.statusBg.width = w
    m.statusBg.height = h
    m.status.translation = [m.f.x + sb.x, m.f.y + sb.bottom - h]
    m.status.scaleRotateCenter = [w / 2, h / 2]
End Sub

Sub onTick()
    if m.ad = invalid then return
    m.elapsed = m.elapsed + 1
    updateStatus()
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
    m.qrGrow.control = "stop"
    m.qrShrink.control = "stop"
    m.shrinking = false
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
    m.pulse.control = "stop"
    m.status.scale = [1, 1]
    m.frame.visible = false
    m.frame.opacity = 1
    m.frame.translation = [0, 0]
    m.poster.uri = ""
    removeAnimation()
    m.qr.visible = false
    m.qr.uri = ""
End Sub

Sub onLeaveState()
    if m.leaving and m.leave.state = "stopped" then clearFrame()
End Sub

' Grows the QR code out of its place in the advert to the middle of the screen.
Sub enlargeQr()
    m.qrShrink.control = "stop"
    m.shrinking = false
    motion = SolinnAds_Motion(m.ad)
    small = SolinnAds_QrOnScreen(m.ad, m.f)
    k = small.size / 640
    m.qrGrowMove.keyValue = [[small.x, small.y], [640, 140]]
    m.qrGrowScale.keyValue = [[k, k], [1, 1]]
    m.qrGrow.duration = motion.qrGrowSeconds
    m.bigQr.translation = [small.x, small.y]
    m.bigQr.scale = [k, k]
    m.enlargedBg.opacity = 0
    m.enlargedGroup.visible = true
    m.isEnlarged = true
    m.qrGrow.control = "start"
End Sub

' Sends the QR code back into the advert, from wherever the grow animation got to.
Sub shrinkQr()
    m.isEnlarged = false
    m.qrGrow.control = "stop"
    motion = SolinnAds_Motion(m.ad)
    small = SolinnAds_QrOnScreen(m.ad, m.f)
    k = small.size / 640
    m.qrShrinkMove.keyValue = [m.bigQr.translation, [small.x, small.y]]
    m.qrShrinkScale.keyValue = [m.bigQr.scale, [k, k]]
    m.qrShrinkFade.keyValue = [m.enlargedBg.opacity, 0.0]
    m.qrShrink.duration = motion.qrShrinkSeconds
    m.shrinking = true
    m.qrShrink.control = "start"
End Sub

Sub onQrShrinkState()
    if m.shrinking and m.qrShrink.state = "stopped" then
        m.shrinking = false
        m.enlargedGroup.visible = false
    end if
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
        enlargeQr()
    end if
End Sub

Function onKeyEvent(key as String, press as Boolean) as Boolean
    if not press or m.ad = invalid or not m.shown then return false
    r = SolinnAds_OnKey(m.ad, key, m.elapsed, m.isEnlarged)
    if r = "pass" then return false
    if r = "dismiss" then finish("dismiss")
    if r = "cta" then
        if m.ctaSent and m.ad.action.type = "qr" then
            enlargeQr()
        else
            doCta()
        end if
    end if
    if r = "shrink" then shrinkQr()
    return true
End Function
