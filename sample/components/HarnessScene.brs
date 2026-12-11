' Harness scene: a menu of moments and toggles, and a log of what the SDK did.

Sub init()
    m.cfg = HarnessConfig()
    m.ads = m.top.findNode("ads")
    m.ads.appKey = m.cfg.appKey
    if m.cfg.endpoint <> "" then m.ads.endpoint = m.cfg.endpoint
    m.sandbox = m.cfg.sandboxKey <> ""
    m.kids = false
    m.tier = "free"
    m.upgrades = 0
    m.lines = []
    m.timer = CreateObject("roTimespan")
    m.pendingMoment = ""
    m.burstLeft = 0
    m.lastFocus = ""
    m.ads.observeField("result", "onResult")
    m.ads.observeField("upgrade", "onUpgrade")
    m.moments = ["launch", "menu", "rotate", "pause", "level_complete", "game_over", "idle", "gameplay"]
    m.menu = m.top.findNode("menu")
    content = CreateObject("roSGNode", "ContentNode")
    for each label in m.moments
        content.createChild("ContentNode").title = "moment: " + label
    end for
    for each label in ["toggle kids", "toggle sandbox / live", "toggle tier", "burst 21 requests"]
        content.createChild("ContentNode").title = label
    end for
    m.menu.content = content
    m.menu.observeField("itemSelected", "onSelected")
    m.menu.setFocus(true)
    m.top.findNode("watch").observeField("fire", "onWatch")
    m.top.findNode("watch").control = "start"
    m.top.findNode("burstTimer").observeField("fire", "onBurstTick")
    applyOptions()
    say("ready")
End Sub

Sub applyOptions()
    m.ads.kids = m.kids
    m.ads.tier = m.tier
    if m.sandbox then m.ads.sandboxKey = m.cfg.sandboxKey else m.ads.sandboxKey = ""
    keyMode = "live"
    if m.sandbox then keyMode = "sandbox"
    m.top.findNode("state").text = "key: " + keyMode + "   kids: " + m.kids.ToStr() + "   tier: " + m.tier + "   upgrades: " + m.upgrades.ToStr()
End Sub

Sub onSelected()
    i = m.menu.itemSelected
    if i < m.moments.Count() then
        request(m.moments[i])
    else if i = m.moments.Count() then
        m.kids = not m.kids
        applyOptions()
        say("kids=" + m.kids.ToStr())
    else if i = m.moments.Count() + 1 then
        m.sandbox = not m.sandbox
        applyOptions()
        say("sandbox=" + m.sandbox.ToStr())
    else if i = m.moments.Count() + 2 then
        if m.tier = "free" then m.tier = "premium" else m.tier = "free"
        applyOptions()
        say("tier=" + m.tier)
    else
        startBurst(21)
    end if
End Sub

Sub onCommand()
    c = m.top.command
    if c.DoesExist("kids") then m.kids = LCase(c.kids) = "true"
    if c.DoesExist("sandbox") then m.sandbox = LCase(c.sandbox) = "on" and m.cfg.sandboxKey <> ""
    if c.DoesExist("tier") then m.tier = c.tier
    applyOptions()
    if c.DoesExist("burst") then
        startBurst(Int(Val(c.burst)))
    else if c.DoesExist("moment") then
        request(c.moment)
    end if
End Sub

Sub request(moment as String)
    m.pendingMoment = moment
    m.timer.Mark()
    say("moment=" + moment)
    m.ads.moment = moment
End Sub

' The rate limit is 20 a minute per app and device: send n moments 0.1 s apart and log each result.
Sub startBurst(n as Integer)
    m.burstLeft = n
    m.top.findNode("burstTimer").control = "start"
End Sub

Sub onBurstTick()
    if m.burstLeft <= 0 then
        m.top.findNode("burstTimer").control = "stop"
        return
    end if
    m.burstLeft = m.burstLeft - 1
    request("rotate")
End Sub

Sub onResult()
    say("result=" + m.ads.result.ToStr() + " moment=" + m.pendingMoment + " ms=" + m.timer.TotalMilliseconds().ToStr())
End Sub

Sub onUpgrade()
    m.upgrades = m.upgrades + 1
    applyOptions()
    say("upgrade count=" + m.upgrades.ToStr())
End Sub

' Logs the focused leaf whenever it changes, so scripts can check that adverts take and return focus.
Sub onWatch()
    node = m.top
    while node.focusedChild <> invalid and not node.focusedChild.isSameNode(node)
        node = node.focusedChild
    end while
    id = node.id
    if id = "" then id = node.subtype()
    if id <> m.lastFocus then
        m.lastFocus = id
        say("focus=" + id)
    end if
End Sub

Sub say(s as String)
    print "HARNESS " + s
    m.lines.Push(s)
    if m.lines.Count() > 14 then m.lines.Shift()
    m.top.findNode("log").text = m.lines.Join(Chr(10))
End Sub

Function onKeyEvent(key as String, press as Boolean) as Boolean
    ' Options (*) hides the advert, as a channel would when it leaves the screen; the SDK should send no event.
    if press and key = "options" then
        say("hideAd")
        m.ads.hideAd = true
        return true
    end if
    ' Back that reaches the channel while an advert holds focus means the SDK let it through. Log it and
    ' keep the channel open, so a script can see the failure instead of the channel closing.
    if press and key = "back" then
        say("back=channel")
        return true
    end if
    return false
End Function
