class ncWeaponBaseMelee : ncWeapon
{
public:
	void ncWeaponBaseMelee(void);

#ifdef SERVER
	/* Precache sounds used by this weapon class. */
	virtual void Spawned(void);

	/* Override: play swing sound on every fire attempt */
	virtual void PrimaryAttack(void);

	/* Override: replaces projectile spawn with direct melee swing */
	virtual void FiredWeaponAttack(string);

	/* Swing trace. Line-first, then hull; optional cleave. */
	virtual void DoSwingTrace(void);

	/** Deferred hit after melee_hit_delay (think callback). */
	nonvirtual void _MeleeHitThink(void);
	/* Optional animation-socket sweeps, sampled across the active window. */
	nonvirtual void _MeleeSweepThink(void);
	nonvirtual void _MeleeSweepTrace(vector, vector, float);
	entity m_meleeSweepOwner;
	float m_meleeSweepModel;
	float m_meleeSweepAnim;
	float m_meleeSweepStart;
	float m_meleeSweepSample;
	float m_meleeSweepEnd;
	float m_meleeSweepRadius;
	float m_meleeSweepTagA;
	float m_meleeSweepTagB;
	bool m_meleeSweepHasPrevious;
	vector m_meleeSweepPreviousA;
	vector m_meleeSweepPreviousB;
	int m_meleeSweepHitCount;
	entity m_meleeSweepHits[64];
	/* Optional second swept segment (the shaft): same window, its own
	 * damage and push. Head segment traces first, so the sweet spot wins ties. */
	float m_meleeShaftTagA;
	float m_meleeShaftTagB;
	float m_meleeShaftRadius;
	bool m_meleeShaftHasPrevious;
	vector m_meleeShaftPreviousA;
	vector m_meleeShaftPreviousB;
	bool m_meleeSweepOnShaft;
	/* One weapon, several attack defs (Arch's charge moves). */
	string m_meleeAttackDef;
	float m_meleeRehit;
	float m_meleeRehitNext;
	nonvirtual string _AttackKey(string);
	nonvirtual float _AttackFloat(string);
	nonvirtual void _MeleeSpecialAttack(string, float);
	nonvirtual void _MeleeSweepBegin(entity, float, float, float);
	nonvirtual void _ApplyMeleeHit(entity, vector, vector, float, float);

	/* Apply damage + push to a single entity. */
	virtual void ApplyMeleeDamage(entity, vector, vector);

	/* Config queries */
	virtual float GetMeleeRange(void);
	virtual float GetMeleeDamage(void);
	virtual float GetMeleePush(void);
	virtual bool GetMeleeCleave(void);

	/* Deflect / cut support */
	float m_flCutStrength;
	bool m_bReflectBullets;
	float m_bulletWindowEnd;
	ncTimer m_bulletWindowTimer;
	nonvirtual bool _MeleeBulletEligible(entity);
	nonvirtual bool _MeleeBulletHit(entity);
	nonvirtual bool _MeleeBulletsInSwing(void);
	nonvirtual void _MeleeBulletsInSweep(vector, vector, vector, vector, float);
	nonvirtual void _MeleeBulletWindowThink(void);
	nonvirtual void _MeleeBulletLock(void);
	float m_flDeflectCooldown;
	float m_flDeflectCooldownEnd;

	/* Melee clashes (MeleeClash.qc): when this swing could hit */
	float m_meleeClashHitStart;
	float m_meleeClashHitEnd;
	bool m_meleeClashLanded;
	bool m_meleeClashCancelled;
	nonvirtual void _MeleeClashBegin(float, float);
	nonvirtual bool _MeleeClashLive(void);
	nonvirtual bool _MeleeClash(entity, vector);
#endif
};

#ifdef SERVER
/* The melee weapon whose swing a player has running, for clashes. */
.entity m_meleeClashSwing;
void MeleeClash_Lockout(entity player);
void MeleeClash_GuardPushback(entity victim, entity attacker, bool parried);
#endif
