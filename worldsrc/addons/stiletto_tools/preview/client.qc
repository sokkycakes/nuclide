/* Editor-only CSQC: native particles, native world collision and native rendering.
 * No gameplay HUD or viewmodel. Fixed numeric file protocol, no command input.
 * A 15-second heartbeat timeout prevents an abandoned renderer after Godot exits.
 */
#pragma target fte_5768
#pragma forcecrc 54730
#define CSQC
#include "../../../../src/common/fteextensions.qc"

var float revision = -1;
var float heartbeat = -1;
var float heartbeatTime;
var float nextPoll;
var float nextEmission;
var float nextCapture;
var float sequence;
var float pendingFrame = -1;
var float interval = 1;
var float emitting = 1;
var float distance = 180;
var float yaw = 90;
var float pitch = 8;
var float readyAt;
var float session;

void CSQC_Init(float apilevel, string enginename, float engineversion)
{
    heartbeatTime = cltime;
    session = cvar("stiletto_particle_session");
    print("FTE_PARTICLE_PREVIEW: native renderer ready\n");
}

void CSQC_UpdateView(float width, float height, float focus)
{
    if (pendingFrame >= 0) {
        float output = fopen(sprintf("stiletto_particle_preview/%g/frame.txt", session), FILE_WRITE);
        if (output >= 0) { fputs(output, sprintf("%g\n", pendingFrame)); fclose(output); }
        pendingFrame = -1;
    }
    if (cltime >= nextPoll) {
        nextPoll = cltime + 0.05;
        float input = fopen(sprintf("stiletto_particle_preview/%g/control.txt", session), FILE_READ);
        if (input >= 0) {
            float beat = stof(fgets(input));
            float update = stof(fgets(input));
            interval = bound(0.016, stof(fgets(input)), 30);
            emitting = stof(fgets(input));
            distance = bound(24, stof(fgets(input)), 1600);
            yaw = stof(fgets(input));
            pitch = bound(-80, stof(fgets(input)), 80);
            float stop = stof(fgets(input));
            fclose(input);
            if (beat != heartbeat) { heartbeat = beat; heartbeatTime = cltime; }
            if (stop) localcmd("quit\n");
            if (update != revision) {
                revision = update;
                // Reload clears old particle state, then applies the staged definitions.
                localcmd(sprintf("r_particledesc \"\"\nr_particledesc classic\nexec particles/_stiletto_preview_%g.cfg\n", session));
                readyAt = cltime + 0.1;
                nextEmission = readyAt;
                print(sprintf("FTE_PARTICLE_PREVIEW: revision %g\n", revision));
            }
        }
        if (cltime - heartbeatTime > 15) localcmd("quit\n");
    }
    clearscene();
    setproperty(VF_MIN, [0,0,0]);
    setproperty(VF_SIZE, [width,height,0]);
    setproperty(VF_DRAWWORLD, 1);
    setproperty(VF_DRAWENGINESBAR, 0);
    setproperty(VF_DRAWCROSSHAIR, 0);
    vector angles = [pitch,yaw,0];
    makevectors(angles);
    setproperty(VF_ORIGIN, [0,0,64] - v_forward * distance);
    setproperty(VF_ANGLES, angles);
    setproperty(VF_AFOV, 65);
    if (revision >= 0 && emitting && cltime >= readyAt && cltime >= nextEmission) {
        pointparticles(particleeffectnum(sprintf("_stiletto_preview_%g.effect", session)), [0,0,64], [0,0,1], 1);
        nextEmission = cltime + interval;
    }
    // Native model particles use the temporary-entity path, not sprite batches.
    addentities(MASK_ENGINE);
    renderscene();
    if (revision >= 0 && cltime >= nextCapture) {
        nextCapture = cltime + 0.125;
        localcmd(sprintf("screenshot data/stiletto_particle_preview/%g/frame%g.png\n", session, mod(sequence,3)));
        pendingFrame = sequence;
        sequence++;
    }
}

void CSQC_Shutdown(void) {}
