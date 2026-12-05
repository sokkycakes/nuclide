/* Runs against the real server classes in an isolated test progs. */
class SelectionTestWeapon:ncWeapon {
	void SelectionTestWeapon(void);
	virtual void Draw(void);
	virtual void Holster(void);
	virtual void SwitchedFromWeapon(void);
};
int selectionDraws;
int selectionHolsters;
void SelectionTestWeapon::SelectionTestWeapon(void) {
	_isWeapon = true;
	_isItem = true;
	declclass = "selection_test_weapon";
}
void SelectionTestWeapon::Draw(void) { selectionDraws++; }
void SelectionTestWeapon::Holster(void) { selectionHolsters++; }
void SelectionTestWeapon::SwitchedFromWeapon(void) {}

static SelectionTestWeapon SelectionSpawnWeapon(void) {
	SelectionTestWeapon weapon = spawn(SelectionTestWeapon);
	/* Normal weapons acquire these tags in Spawned(), after constructors. */
	weapon._isWeapon = true;
	weapon._isItem = true;
	return weapon;
}

static void SelectionExpect(bool result, string label) {
	if (!result) {
		error(strcat("WEAPON_SELECTION_FAIL: ", label));
	}
}

static void SelectionReject(ncPlayer pl, entity candidate, ncWeapon current) {
	input_cursor_entitynumber = num_for_edict(candidate);
	pl.SharedInputFrame();
	SelectionExpect(pl.m_activeWeapon == current, "invalid selection changed active weapon");
	SelectionExpect(input_cursor_entitynumber == 0, "invalid selection was not consumed");
}

static void SelectionRun(void) {
	/* Five independent owners, repeatedly rebuilding inventory as rounds do. */
	for (int i = 0i; i < 5i; i++) {
		ncPlayer pl = spawn(ncPlayer);
		ncPlayer otherPlayer = spawn(ncPlayer);
		NSXRInput xr = spawn(NSXRInput);
		xr.owner = pl;
		for (int round = 0i; round < 8i; round++) {
			SelectionTestWeapon current = SelectionSpawnWeapon();
			SelectionTestWeapon nextWeapon = SelectionSpawnWeapon();
			current.owner = nextWeapon.owner = pl;
			pl.m_itemList = current;
			current.m_nextItem = nextWeapon;
			pl.m_activeWeapon = current;

			/* Exact crash: stale weapon number resolves to our own XR object. */
			SelectionReject(pl, xr, current);

			ncItem item = spawn(ncItem);
			item.owner = pl;
			SelectionReject(pl, item, current);
			item.Destroy();

			nextWeapon.owner = otherPlayer;
			SelectionReject(pl, nextWeapon, current);
			nextWeapon.owner = pl;
			current.m_nextItem = __NULL__;
			SelectionReject(pl, nextWeapon, current);
			current.m_nextItem = nextWeapon;

			/* A type flag alone is insufficient before class setup completes. */
			nextWeapon.IsWeapon = __NULL__;
			SelectionReject(pl, nextWeapon, current);
			nextWeapon.IsWeapon = ncWeapon::IsWeapon;

			int drawsBefore = selectionDraws;
			int holstersBefore = selectionHolsters;
			input_cursor_entitynumber = num_for_edict(nextWeapon);
			pl.SharedInputFrame();
			SelectionExpect(pl.m_activeWeapon == nextWeapon, "valid switch rejected");
			SelectionExpect(selectionDraws == drawsBefore + 1i, "new weapon did not draw");
			SelectionExpect(selectionHolsters == holstersBefore + 1i, "old weapon did not holster");
			input_cursor_entitynumber = num_for_edict(nextWeapon);
			pl.SharedInputFrame();
			SelectionExpect(selectionDraws == drawsBefore + 1i, "same selection drew twice");

			/* The old active reference may also have been recycled. */
			pl.m_activeWeapon = (ncWeapon)xr;
			input_cursor_entitynumber = num_for_edict(nextWeapon);
			pl.SharedInputFrame();
			SelectionExpect(pl.m_activeWeapon == nextWeapon, "valid switch with stale old weapon failed");
			SelectionExpect(selectionHolsters == holstersBefore + 1i, "recycled old weapon was called");

			/* The hero melee object is separate from the normal inventory. */
			SelectionTestWeapon melee = SelectionSpawnWeapon();
			melee.owner = pl;
			pl.m_heroMeleeWeapon = melee;
			HeroActions_ClearMeleeWeapon(pl);
			SelectionExpect(!pl.m_heroMeleeWeapon && wasfreed(melee), "hero melee teardown failed");
			SelectionReject(pl, melee, nextWeapon);
			HeroActions_ClearMeleeWeapon(pl);

			pl.m_activeWeapon = __NULL__;
			pl.m_itemList = __NULL__;
			current.Destroy();
			nextWeapon.Destroy();
		}
		xr.Destroy();
		pl.Destroy();
		otherPlayer.Destroy();
	}
	print("WEAPON_SELECTION_PASS: 5 owners, 40 inventory rebuilds, stale/foreign/uninitialized selections, valid switches, clean melee teardown\n");
	localcmd("quit\n");
}

bool selectionRan;
__wrap void StartFrame(void) {
	prior();
	if (!selectionRan && time > 2) {
		selectionRan = true;
		SelectionRun();
	}
}
