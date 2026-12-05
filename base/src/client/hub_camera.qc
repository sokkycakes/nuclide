/* Stiletto Online Hub camera & movement controller (BBTag/DBFZ angled top-down
 * avatar lounge with Q/E + right-stick yaw orbit, camera-relative WASD/stick
 * movement, and Deadlock Hideout-style smooth transition into 1st-person
 * hero gameplay inside the Sparring Pit). */

#define HUB_CAM_DIST   320.0f
#define HUB_CAM_HEIGHT 265.0f
#define HUB_CAM_PITCH  41.0f
#define HUB_CAM_ORBIT_SPEED 115.0f

#define HUB_PIT_MIN_X  288.0f
#define HUB_PIT_MAX_X  928.0f
#define HUB_PIT_MIN_Y -320.0f
#define HUB_PIT_MAX_Y  320.0f
#define HUB_PIT_MIN_Z  -16.0f
#define HUB_PIT_MAX_Z  256.0f

var float g_hubCamYaw = 180.0f;
var float g_hubCamBlend = 0.0f;     /* 0 = top-down avatar mode, 1 = 1st-person sparring */
var float g_hubAvatarYaw = 180.0f;
var bool  g_hubOrbitLeft = false;
var bool  g_hubOrbitRight = false;
var float g_hubStickOrbit = 0.0f;
var float g_hubNextSparFire = 0.0f;
var bool  g_hubWasActive = false;

bool
Hub_IsActive(void)
{
	if (cvar("hub_active") == 1)
		return (true);
	if (serverkey("g_gametype") == "hub" || serverkey("hub_mode") == "1")
		return (true);
	return (false);
}

bool
Hub_IsSeated(void)
{
	if (!Hub_IsActive())
		return (false);
	string s = cvar_string("hub_seated");
	return (STRING_SET(s));
}

float
Hub_SeatedYaw(void)
{
	string s = cvar_string("hub_seated");
	if (!STRING_SET(s))
		return g_hubAvatarYaw;
	tokenizebyseparator(s, ":");
	int seat = (int)stof(argv(1));
	return (seat == 0i) ? 180.0f : 0.0f;
}

bool
Hub_IsLocalSparring(void)
{
	if (!Hub_IsActive())
		return (false);
	if (Hub_IsSeated())
		return (false);
	vector org = pSeat->m_vecPredictedOrigin;
	if (org[0] >= HUB_PIT_MIN_X && org[0] <= HUB_PIT_MAX_X &&
	    org[1] >= HUB_PIT_MIN_Y && org[1] <= HUB_PIT_MAX_Y &&
	    org[2] >= HUB_PIT_MIN_Z && org[2] <= HUB_PIT_MAX_Z)
		return (true);
	return (getplayerkeyfloat(player_localnum, "*hub_sparring") > 0);
}

static float
Hub_WrapAngle(float a)
{
	while (a > 180.0f) a -= 360.0f;
	while (a < -180.0f) a += 360.0f;
	return (a);
}

static float
Hub_LerpAngle(float a, float b, float t)
{
	float d = Hub_WrapAngle(b - a);
	return Hub_WrapAngle(a + d * t);
}

void HubAvatars_TryInteract(void);
void HubAvatars_TrySparAttack(vector eye, vector aimDir);

bool
HubCamera_InputEvent(float evtype, float key, float character)
{
	if (!Hub_IsActive()) {
		g_hubOrbitLeft = false;
		g_hubOrbitRight = false;
		g_hubStickOrbit = 0.0f;
		return (false);
	}

	/* Right-stick X axis orbits camera in avatar mode */
	if (evtype == IE_JOYAXIS && !Hub_IsLocalSparring()) {
		if (key == 2 || key == 3) {
			float v = character;
			if (fabs(v) < 0.2f)
				v = 0.0f;
			g_hubStickOrbit = v;
			return (true);
		}
	}

	if (evtype == IE_KEYDOWN || evtype == IE_KEYUP) {
		bool down = (evtype == IE_KEYDOWN);
		if (!Hub_IsLocalSparring()) {
			if (key == 'q' || key == 'Q' || key == K_GP_LSHOULDER) {
				g_hubOrbitLeft = down;
				return (true);
			}
			if (key == 'e' || key == 'E' || key == K_GP_RSHOULDER) {
				g_hubOrbitRight = down;
				return (true);
			}
			if (down && (key == 'f' || key == 'F' || key == K_GP_X)) {
				if (Hub_IsSeated()) {
					localcmd("hub_stand\n");
				} else {
					HubAvatars_TryInteract();
				}
				return (true);
			}
			if (down && Hub_IsSeated() && (key == K_SPACE || key == K_BACKSPACE || key == K_GP_B)) {
				localcmd("hub_stand\n");
				return (true);
			}
		}
		if (down && (key == K_TAB || key == K_GP_VIEW)) {
			localcmd("hub_menu_toggle\n");
			return (true);
		}
	}
	return (false);
}

void
HubCamera_InputFrame(void)
{
	if (!Hub_IsActive()) {
		g_hubWasActive = false;
		return;
	}

	if (!g_hubWasActive) {
		g_hubWasActive = true;
		g_hubCamYaw = 180.0f;
		g_hubAvatarYaw = 180.0f;
		g_hubCamBlend = Hub_IsLocalSparring() ? 1.0f : 0.0f;
	}

	bool sparring = Hub_IsLocalSparring();

	if (!sparring) {
		/* NOTE: Nuclide zeros frametime/clframetime at the end of CSQC_UpdateView,
		 * so CSQC_Input_Frame MUST use input_timelength (the command delta time). */
		float dt = (input_timelength > 0.0f) ? min(input_timelength, 0.1f) : 0.016f;

		/* Orbit yaw with Q/E or right-stick */
		float orbit = 0.0f;
		if (g_hubOrbitLeft) orbit += 1.0f;
		if (g_hubOrbitRight) orbit -= 1.0f;
		orbit -= g_hubStickOrbit;
		if (orbit != 0.0f) {
			g_hubCamYaw = Hub_WrapAngle(g_hubCamYaw + orbit * HUB_CAM_ORBIT_SPEED * dt);
		}

		/* Seated at a Duel Cabinet: lock in place facing the screen in a seated/crouched pose */
		if (Hub_IsSeated()) {
			g_hubAvatarYaw = Hub_SeatedYaw();
			input_angles = [0, g_hubAvatarYaw, 0];
			input_movevalues = [0, 0, 0];
			input_buttons = INPUT_CROUCH;
			return;
		}

		/* Camera-relative WASD / left-stick movement */
		float fwd = input_movevalues[0];
		float side = input_movevalues[1];
		float mag = sqrt(fwd * fwd + side * side);
		if (mag > 5.0f) {
			/* Compute desired world move direction relative to g_hubCamYaw */
			makevectors([0, g_hubCamYaw, 0]);
			vector worldDir = v_forward * fwd + v_right * side;
			vector wantAng = vectoangles(worldDir);
			g_hubAvatarYaw = Hub_LerpAngle(g_hubAvatarYaw, wantAng[1], min(1.0f, dt * 16.0f));
			/* Project world wish velocity into g_hubAvatarYaw space so movement starts
			 * immediately in the exact pressed direction while the avatar smoothly turns. */
			vector wishVel = normalize(worldDir) * min(mag, 320.0f);
			makevectors([0, g_hubAvatarYaw, 0]);
			input_angles = [0, g_hubAvatarYaw, 0];
			input_movevalues = [dotproduct(wishVel, v_forward), dotproduct(wishVel, v_right), input_movevalues[2]];
		} else {
			input_angles = [0, g_hubAvatarYaw, 0];
			input_movevalues = [0, 0, input_movevalues[2]];
		}

		/* Peaceful lounge: suppress weapon firing outside Sparring Pit */
		input_buttons &= ~(INPUT_PRIMARY | INPUT_SECONDARY);
		return;
	}

	/* Inside Sparring Pit: full 1st-person hero controls + online sparring hit dispatch */
	if ((input_buttons & INPUT_PRIMARY) && time >= g_hubNextSparFire && cvar("hub_online") == 1) {
		g_hubNextSparFire = time + 0.35f;
		makevectors(input_angles);
		vector eye = pSeat->m_vecPredictedOrigin + [0, 0, 22];
		HubAvatars_TrySparAttack(eye, v_forward);
	}
}

bool
HubCamera_IsThirdPerson(void)
{
	return (Hub_IsActive() && g_hubCamBlend < 0.75f);
}

void
HubCamera_PreDraw(void)
{
	if (!Hub_IsActive())
		return;

	bool sparring = Hub_IsLocalSparring();
	float targetBlend = sparring ? 1.0f : 0.0f;
	float dt = (clframetime > 0.0f) ? clframetime : ((frametime > 0.0f) ? frametime : 0.016f);
	float step = min(1.0f, dt * 5.5f);
	g_hubCamBlend = g_hubCamBlend + (targetBlend - g_hubCamBlend) * step;

	/* Smooth ease-out curve for the Deadlock-style Hideout transition */
	float t = g_hubCamBlend * g_hubCamBlend * (3.0f - 2.0f * g_hubCamBlend);

	vector plOrg = pSeat->m_vecPredictedOrigin;
	vector fpsEye = plOrg + [0, 0, 22];
	vector fpsAng = view_angles;

	makevectors([0, g_hubCamYaw, 0]);
	vector topOrg = plOrg - v_forward * HUB_CAM_DIST + [0, 0, HUB_CAM_HEIGHT];
	vector topAng = [HUB_CAM_PITCH, g_hubCamYaw, 0];

	float baseFov = cvar("fov");
	if (baseFov < 60.0f)
		baseFov = 90.0f;
	float topFov = 62.0f;

	if (t < 0.98f) {
		vector blendedOrg = topOrg + (fpsEye - topOrg) * t;
		vector blendedAng = [
			topAng[0] + (fpsAng[0] - topAng[0]) * t,
			Hub_LerpAngle(topAng[1], fpsAng[1], t),
			0
		];
		g_view.SetAFOV(topFov + (baseFov - topFov) * t);
		g_view.SetCameraOrigin(blendedOrg);
		g_view.SetCameraAngle(blendedAng);
		g_view.SetDrawLocalPlayer(t < 0.75f);
	} else {
		g_view.SetDrawLocalPlayer(false);
	}
}
