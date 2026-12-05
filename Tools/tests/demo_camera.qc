/* Drive the original client's real input callback, including its VGUI hook. */
__wrap int DemoCamera_Command(string command)
{
    if (argv(0) == "demo_camera_test") {
        float type = stof(argv(1));
        float x = stof(argv(2));
        float y = stof(argv(3));
        float handled = externcall(0, "CSQC_InputEvent", type, x, y, 0.0f);
        print(sprintf("CAMERA_INPUT type=%g x=%g forward=%g up=%g angles=%v handled=%g\n",
            type, x, demoCameraForward, demoCameraUp, demoCameraAngles, handled));
        return 1;
    }
    return prior(command);
}

__wrap void init(float previous)
{
    prior(previous);
    registercommand("demo_camera_test");
}
