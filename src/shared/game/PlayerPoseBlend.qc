/* Fast initial response, exponential settling. Six half-lives across the
 * transition, normalized to reach the exact target at the existing deadline.
 * Inspired by PW's remaining-error decay (14040ce10), not its camera constants. */
float PlayerPose_TransitionWeight(float progress)
{
	if (progress <= 0) return 0;
	if (progress >= 1) return 1;
	return (1 - pow(2, -6 * progress)) * (64.0 / 63.0);
}

/* Client-only rigid bone interpolation. FTE's skel_build retain fraction blends
 * matrix elements, which shrinks large rotations. Interpolate rotation on the
 * quaternion sphere, and translation/scale separately, to preserve the rig. */
static vector PlayerPose_Quaternion(vector f, vector r, vector u, __inout float w)
{
	vector l = -r;
	vector q;
	float trace = f[0] + l[1] + u[2];
	float s;
	if (trace > 0) {
		s = 2 * sqrt(trace + 1);
		w = s * 0.25;
		q = [l[2]-u[1], u[0]-f[2], f[1]-l[0]] / s;
	} else if (f[0] > l[1] && f[0] > u[2]) {
		s = 2 * sqrt(max(0, 1 + f[0] - l[1] - u[2]));
		w = (l[2]-u[1]) / s;
		q = [s*0.25, (l[0]+f[1])/s, (u[0]+f[2])/s];
	} else if (l[1] > u[2]) {
		s = 2 * sqrt(max(0, 1 + l[1] - f[0] - u[2]));
		w = (u[0]-f[2]) / s;
		q = [(l[0]+f[1])/s, s*0.25, (u[1]+l[2])/s];
	} else {
		s = 2 * sqrt(max(0, 1 + u[2] - f[0] - l[1]));
		w = (f[1]-l[0]) / s;
		q = [(u[0]+f[2])/s, (u[1]+l[2])/s, s*0.25];
	}
	s = sqrt(dotproduct(q,q) + w*w);
	w /= s;
	return q / s;
}

void PlayerPose_Blend(float destination, float source, float weight)
{
	if (weight <= 0) {
		skel_copybones(destination, source, 0, 0);
		return;
	}
	for (float bone = 1; bone <= skel_get_numbones(destination); bone++) {
		vector a = skel_get_bonerel(source, bone);
		vector af = v_forward, ar = v_right, au = v_up;
		vector ascale = [vlen(af), vlen(ar), vlen(au)];
		vector b = skel_get_bonerel(destination, bone);
		vector bf = v_forward, br = v_right, bu = v_up;
		vector bscale = [vlen(bf), vlen(br), vlen(bu)];
		/* Degenerate/hidden bones have no recoverable rotation. */
		if (min(ascale[0], min(ascale[1], ascale[2])) < 0.00001
		    || min(bscale[0], min(bscale[1], bscale[2])) < 0.00001) {
			skel_set_bone(destination, bone, vectorLerp(a,b,weight),
				vectorLerp(af,bf,weight), vectorLerp(ar,br,weight), vectorLerp(au,bu,weight));
			continue;
		}
		float aw = 0, bw = 0;
		vector aq = PlayerPose_Quaternion(af/ascale[0], ar/ascale[1], au/ascale[2], aw);
		vector bq = PlayerPose_Quaternion(bf/bscale[0], br/bscale[1], bu/bscale[2], bw);
		float cosine = dotproduct(aq,bq) + aw*bw;
		/* q and -q encode the same rotation; take the shorter arc. */
		if (cosine < 0) {
			bq = -bq;
			bw = -bw;
			cosine = -cosine;
		}
		float wa = 1 - weight, wb = weight;
		if (cosine < 0.9995) {
			float angle = acos(bound(-1, cosine, 1));
			float divisor = sin(angle);
			wa = sin(wa * angle) / divisor;
			wb = sin(wb * angle) / divisor;
		}
		vector q = aq*wa + bq*wb;
		float qw = aw*wa + bw*wb;
		float length = sqrt(dotproduct(q,q) + qw*qw);
		q /= length;
		qw /= length;
		vector scale = vectorLerp(ascale,bscale,weight);
		vector f = [1-2*(q[1]*q[1]+q[2]*q[2]), 2*(q[0]*q[1]+qw*q[2]), 2*(q[0]*q[2]-qw*q[1])];
		vector r = -[2*(q[0]*q[1]-qw*q[2]), 1-2*(q[0]*q[0]+q[2]*q[2]), 2*(q[1]*q[2]+qw*q[0])];
		vector u = [2*(q[0]*q[2]+qw*q[1]), 2*(q[1]*q[2]-qw*q[0]), 1-2*(q[0]*q[0]+q[1]*q[1])];
		skel_set_bone(destination, bone, vectorLerp(a,b,weight),
			f*scale[0], r*scale[1], u*scale[2]);
	}
}
