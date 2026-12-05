/* Local playback addon. Hook rendering helpers, retaining the demo's exact
 * protocol decoder. FTE loads csaddon.dat alongside cached CSQC in demos. */
var float autocvar_demo_freecam_speed = 600;
float demoCameraEnabled, demoCameraReady, demoCameraTime;
float demoCameraForward, demoCameraBack, demoCameraLeft, demoCameraRight;
float demoCameraUp, demoCameraDown, demoCameraFast;
vector demoCameraOrigin, demoCameraAngles;
var void() demoOriginalSetup;
var void() demoOriginalViewModel;
var void(float, float, int) demoOriginalHUD;
var int(string) demoOriginalCommand;
var int(float, float, float, float) demoOriginalInput;

void DemoCamera_ClearInput(void)
{
    demoCameraForward = demoCameraBack = demoCameraLeft = demoCameraRight = 0;
    demoCameraUp = demoCameraDown = demoCameraFast = 0;
}

int DemoCamera_Action(string action, float down)
{
    switch (action) {
    case "forward": demoCameraForward = down; return 1;
    case "back": demoCameraBack = down; return 1;
    case "moveleft": demoCameraLeft = down; return 1;
    case "moveright": demoCameraRight = down; return 1;
    case "jump": case "gostand": case "moveup": demoCameraUp = down; return 1;
    case "duck": case "movedown": demoCameraDown = down; return 1;
    case "speed": case "sprint": demoCameraFast = down; return 1;
    case "attack": case "attack2": return 1;
    }
    return 0;
}

/* Archived clients can forward VGUI_Input's return bits straight out of the
 * float CSQC_InputEvent callback. Integer true (bits 1) becomes a denormal
 * float which FTE truncates to zero, letting the demo menu eat the key.
 * Float 1.0 is also nonzero to the client's bool checks, so use it for
 * handled events and convert the original helper's bool on the fallback. */
float DemoCamera_Input(float type, float key, float character, float device)
{
    if (isdemo() && demoCameraEnabled) {
        if (type == IE_MOUSEDELTA) {
            if (demoCameraReady) {
                demoCameraAngles_x = bound(-89, demoCameraAngles_x + character * cvar("m_pitch") * cvar("sensitivity"), 89);
                demoCameraAngles_y -= key * cvar("m_yaw") * cvar("sensitivity");
            }
            return 1;
        }
        if (type == IE_KEYDOWN || type == IE_KEYUP) {
            string binding = getkeybind(key);
            if (key == 27 || binding == "toggleconsole")
                DemoCamera_ClearInput();
            if (substring(binding, 0, 1) == "+") {
                if (DemoCamera_Action(substring(binding, 1, -1), type == IE_KEYDOWN))
                    return 1;
            }
        }
    }
    return demoOriginalInput(type, key, character, device);
}

int DemoCamera_Command(string command)
{
    string key = argv(0);
    if (isdemo() && key == "demo_freecam") {
        if (argv(1) != "")
            demoCameraEnabled = stof(argv(1)) != 0;
        else
            demoCameraEnabled = !demoCameraEnabled;
        demoCameraReady = 0;
        DemoCamera_ClearInput();
        getmousepos();
        print(demoCameraEnabled ? "Free camera: movement keys, mouse, jump up, crouch down. demo_freecam to return.\n"
            : "Recorded player camera restored.\n");
        return 1;
    }
    if (isdemo() && demoCameraEnabled) {
        float down = substring(key, 0, 1) == "+";
        string action = substring(key, 1, -1);
        if (substring(key, 0, 1) == "+" || substring(key, 0, 1) == "-") {
            if (substring(action, 0, 5) == "demo_")
                action = substring(action, 5, -1);
            if (DemoCamera_Action(action, down))
                return 1;
        }
    }
    return demoOriginalCommand(command);
}

void DemoCamera_Setup(void)
{
    demoOriginalSetup();
    if (!isdemo() || !demoCameraEnabled)
        return;
    float now = gettime(0);
    float dt = bound(0, now - demoCameraTime, 0.05);
    demoCameraTime = now;
    if (!demoCameraReady) {
        demoCameraOrigin = getproperty(VF_ORIGIN);
        demoCameraAngles = getproperty(VF_ANGLES);
        demoCameraAngles_z = 0;
        demoCameraReady = 1;
        dt = 0;
        getmousepos();
    }
    makevectors(demoCameraAngles);
    /* FTE's makevectors writes the main CSQC's engine globals. */
    vector forward = externvalue(0, "v_forward");
    vector right = externvalue(0, "v_right");
    vector movement = forward * (demoCameraForward - demoCameraBack)
        + right * (demoCameraRight - demoCameraLeft)
        + '0 0 1' * (demoCameraUp - demoCameraDown);
    if (vlen(movement) > 1)
        movement = normalize(movement);
    demoCameraOrigin += movement * bound(1, autocvar_demo_freecam_speed, 4000) * (demoCameraFast ? 3 : 1) * dt;
    setproperty(VF_ORIGIN, demoCameraOrigin);
    setproperty(VF_ANGLES, demoCameraAngles);
    setproperty(VF_VIEWENTITY, 0);
    setproperty(VF_AFOV, cvar("fov"));
    setproperty(VF_DRAWCROSSHAIR, 0);
    /* Listener/sky helpers read the view entity after SetupView. */
    entity view = externvalue(0, "g_view");
    view.origin = demoCameraOrigin;
    view.angles = demoCameraAngles;
}

void DemoCamera_ViewModel(void)
{
    if (!isdemo() || !demoCameraEnabled)
        demoOriginalViewModel();
}

void DemoCamera_HUD(float w, float h, int focus)
{
    if (!isdemo() || !demoCameraEnabled)
        demoOriginalHUD(w, h, focus);
    else if (!focus)
        DemoCamera_ClearInput();
}

void init(float previous)
{
    /* MVD already has a native spectator camera and a separate render path. */
    if (isdemo() != 1)
        return;
    demoOriginalSetup = externvalue(0, "ncView::SetupView");
    demoOriginalViewModel = externvalue(0, "View_DrawViewModel");
    demoOriginalHUD = externvalue(0, "CSQC_Update2D");
    demoOriginalCommand = externvalue(0, "Cmd_Parse");
    demoOriginalInput = externvalue(0, "VGUI_Input");
    if (!demoOriginalSetup || !demoOriginalViewModel || !demoOriginalHUD || !demoOriginalCommand || !demoOriginalInput)
        return;
    externset(0, DemoCamera_Setup, "ncView::SetupView");
    externset(0, DemoCamera_ViewModel, "View_DrawViewModel");
    externset(0, DemoCamera_HUD, "CSQC_Update2D");
    externset(0, DemoCamera_Command, "Cmd_Parse");
    externset(0, DemoCamera_Input, "VGUI_Input");
    registercommand("demo_freecam");
    registercommand("+demo_forward"); registercommand("-demo_forward");
    registercommand("+demo_back"); registercommand("-demo_back");
    registercommand("+demo_moveleft"); registercommand("-demo_moveleft");
    registercommand("+demo_moveright"); registercommand("-demo_moveright");
    registercommand("+demo_moveup"); registercommand("-demo_moveup");
    registercommand("+demo_movedown"); registercommand("-demo_movedown");
    print("Demo free camera available: demo_freecam\n");
}
