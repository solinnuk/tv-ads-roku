Sub init()
    m.top.functionName = "execute"
End Sub

' Gives up after 1.5 s so a slow network never holds up the app (05).
Sub execute()
    port = CreateObject("roMessagePort")
    xfer = CreateObject("roUrlTransfer")
    xfer.SetCertificatesFile("common:/certs/ca-bundle.crt")
    xfer.InitClientCertificates()
    xfer.SetMessagePort(port)
    xfer.SetUrl(m.top.url)
    m.top.status = 0
    m.top.text = ""
    if m.top.mode = "post" then
        xfer.AddHeader("Content-Type", "application/json")
        if xfer.AsyncPostFromString(m.top.body) then wait(5000, port)
        m.top.done = true
        return
    end if
    if xfer.AsyncGetToString() then
        msg = wait(1500, port)
        if Type(msg) = "roUrlEvent" then
            m.top.status = msg.GetResponseCode()
            if m.top.status = 200 then m.top.text = msg.GetString()
        else
            xfer.AsyncCancel()
        end if
    end if
    m.top.done = true
End Sub
