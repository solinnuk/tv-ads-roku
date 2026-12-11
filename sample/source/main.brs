' Certification harness for the TV House Ads Roku SDK. Not a channel to ship.
' Drive it with the remote, or over ECP so scripts can run the checklist:
'   curl -d '' "http://$ROKU:8060/launch/dev?moment=menu"
'   curl -d '' "http://$ROKU:8060/input?moment=pause"
'   curl -d '' "http://$ROKU:8060/input?kids=true"   (also sandbox=on|off, tier=free|premium, burst=21)
' Every observable outcome is printed to the debug console (port 8085) as a "HARNESS " line.
Sub Main(args as Dynamic)
    screen = CreateObject("roSGScreen")
    port = CreateObject("roMessagePort")
    screen.setMessagePort(port)
    scene = screen.CreateScene("HarnessScene")
    screen.show()
    input = CreateObject("roInput")
    input.setMessagePort(port)
    forward(scene, args)
    while true
        msg = wait(0, port)
        t = type(msg)
        if t = "roSGScreenEvent" and msg.isScreenClosed() then
            print "HARNESS exit"
            return
        else if t = "roInputEvent" and msg.isInput() then
            forward(scene, msg.getInfo())
        end if
    end while
End Sub

' Passes ECP/deep-link parameters to the scene as one command.
Sub forward(scene as Object, info as Dynamic)
    if info = invalid then return
    cmd = {}
    for each k in ["moment", "kids", "sandbox", "tier", "burst"]
        if info.DoesExist(k) then cmd[k] = info[k]
    end for
    if cmd.Count() > 0 then scene.command = cmd
End Sub
