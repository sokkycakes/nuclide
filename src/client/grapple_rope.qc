/* Quake II CTF-style straight cable: no sag or flight/latch transition.
 * CTFGrappleDrawCable uses a 16-forward/16-right/eye-minus-8 start and
 * hides the cable below 64 units. Follow rendered endpoints every frame.
 */
.float grappleOwnerNum;
.float grappleHookNum;
.float grappleLatched;
.vector grappleNetOrigin;
.vector grappleNetVelocity;
.float grappleNetTime;

entity grappleRopes[128];
int grappleRopeCount;

float GrappleRope_Queue(void)
{
    for (int i=0; i<grappleRopeCount; i++) if (grappleRopes[i] == self) return PREDRAW_NEXT;
    if (grappleRopeCount < 128) grappleRopes[grappleRopeCount++] = self;
    return PREDRAW_NEXT;
}

/* The rope entity also stands in for the hook (see Grapple_SendRope):
 * it is drawn with the hook model at the hook's position. While flying the
 * position is extrapolated from the last update and clipped at the world,
 * so the hook moves smoothly between the server's 20 Hz updates. */
float GrappleRope_Predraw(void)
{
    vector pos = self.grappleNetOrigin;
    if (!self.grappleLatched && self.grappleNetVelocity != [0,0,0]) {
        float dt = bound(0, time - self.grappleNetTime, 0.15);
        traceline(pos, pos + self.grappleNetVelocity * dt, MOVE_NOMONSTERS, self);
        pos = trace_endpos;
    }
    setorigin(self, pos);
    GrappleRope_Queue();
    return self.modelindex ? PREDRAW_AUTOADD : PREDRAW_NEXT;
}

void GrappleRope_Read(void)
{
    self.classname = "stiletto_grapple_rope";
    self.grappleOwnerNum = readentitynum();
    self.grappleHookNum = readentitynum();
    self.grappleLatched = readbyte();
    self.grappleNetOrigin[0] = readcoord();
    self.grappleNetOrigin[1] = readcoord();
    self.grappleNetOrigin[2] = readcoord();
    self.grappleNetVelocity[0] = readcoord();
    self.grappleNetVelocity[1] = readcoord();
    self.grappleNetVelocity[2] = readcoord();
    self.angles[0] = readangle();
    self.angles[1] = readangle();
    self.angles[2] = readangle();
    float hookModel = readshort();
    if (hookModel != self.modelindex) setmodelindex(self, hookModel);
    self.grappleNetTime = time;
    setorigin(self, self.grappleNetOrigin);
    self.solid = SOLID_NOT;
    self.drawmask = MASK_ENGINE;
    self.predraw = GrappleRope_Predraw;
}

vector GrappleRope_Start(ncPlayer pl, float ownerNumber)
{
    vector eye = getproperty(VF_ORIGIN);
    vector start = pl.GetEyePos();
    vector facing = pl.v_angle;
    /* VF_VIEWENTITY is write-only in FTE. Resolve the viewed player from the
     * seat, then use eye proximity to exclude chase/free cameras. */
    ncPlayer viewer = __NULL__;
    if (pSeat) viewer = (ncPlayer)pSeat->m_ePlayer;
    bool firstPerson = false;
    if (viewer == pl && g_view) firstPerson = !g_view.m_bDrawLocalPlayer;
    if (!firstPerson && viewer && Client_IsSpectator(viewer)) {
        ncSpectator spectator = (ncSpectator)viewer;
        firstPerson = spectator.m_spectatingEntity == ownerNumber;
    }
    firstPerson = firstPerson && vlen(eye-start) < 32;
    /* Collier has no separate hook viewmodel/socket: use the hand position.
     * Camera coordinates keep this attached through prediction and spectating. */
    if (firstPerson) {
        start = eye;
        facing = getproperty(VF_ANGLES);
    }
    vector savedForward = v_forward, savedRight = v_right, savedUp = v_up;
    makevectors(facing);
    start += v_forward * 16 + v_right * 16 - [0,0,8];
    v_forward = savedForward; v_right = savedRight; v_up = savedUp;
    return start;
}

void GrappleRope_Draw(entity rope)
{
    ncPlayer pl = (ncPlayer)findfloat(world, entnum, rope.grappleOwnerNum);
    if (!pl || !is.Player(pl) || pl.health <= 0 || pl.HasVFlags(VFL_FAKESPEC)) return;
    /* the rope entity sits on the hook; getentity() has no engine-side
     * entities to read in Bulwark */
    vector end = rope.origin;
    vector start = GrappleRope_Start(pl, rope.grappleOwnerNum);
    float distance = vlen(end-start);
    if (autocvar(cg_grappleDebug, 0))
        printf("GRAPPLE_DRAW start %v end %v dist %d model %d latched %d\n", start, end, distance, rope.modelindex, rope.grappleLatched);
    if (distance < 64) return;

    vector light = getlight((start+end)*0.5) / 255;
    light[0] = bound(0.45,light[0],1);
    light[1] = bound(0.45,light[1],1);
    light[2] = bound(0.45,light[2],1);
    /* One depth-tested ribbon connects the endpoints directly. Its shape is
     * identical in flight and while pulling; there is no rope simulation. */
    vector eye = getproperty(VF_ORIGIN);
    vector direction = end-start;
    vector side = crossproduct(direction, eye-start);
    if (vlen(side) < 0.001) side = crossproduct(direction, [0,0,1]);
    if (vlen(side) < 0.001) side = [1,0,0];
    side = normalize(side);
    R_BeginPolygon("textures/grapple/rope", 0, 0);
    R_PolygonVertex(start-side, [0,0], light, 1);
    R_PolygonVertex(start+side, [1,0], light, 1);
    R_PolygonVertex(end+side, [1,distance/32], light, 1);
    R_PolygonVertex(end-side, [0,distance/32], light, 1);
    R_EndPolygon();
}

void GrappleRope_Render(void)
{
    for (int i=0; i<grappleRopeCount; i++) {
        entity rope = grappleRopes[i];
        if (rope && !wasfreed(rope)) GrappleRope_Draw(rope);
    }
    grappleRopeCount = 0;
}
__wrap void clearscene(void) { grappleRopeCount = 0; prior(); }
__wrap void renderscene(void) { GrappleRope_Render(); prior(); }
