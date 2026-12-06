/*
 * Copyright (c) 2023 Vera Visions LLC.
 *
 * Permission to use, copy, modify, and distribute this software for any
 * purpose with or without fee is hereby granted, provided that the above
 * copyright notice and this permission notice appear in all copies.
 *
 * THE SOFTWARE IS PROVIDED "AS IS" AND THE AUTHOR DISCLAIMS ALL WARRANTIES
 * WITH REGARD TO THIS SOFTWARE INCLUDING ALL IMPLIED WARRANTIES OF
 * MERCHANTABILITY AND FITNESS. IN NO EVENT SHALL THE AUTHOR BE LIABLE FOR
 * ANY SPECIAL, DIRECT, INDIRECT, OR CONSEQUENTIAL DAMAGES OR ANY DAMAGES
 * WHATSOEVER RESULTING FROM LOSS OF MIND, USE, DATA OR PROFITS, WHETHER
 * IN AN ACTION OF CONTRACT, NEGLIGENCE OR OTHER TORTIOUS ACTION, ARISING
 * OUT OF OR IN CONNECTION WITH THE USE OR PERFORMANCE OF THIS SOFTWARE.
*/

bool
Bot_ExistsInServer(string botName)
{
	string noColor1 = strdecolorize(botName);

	for (entity e = world;(e = next.Player(e));) {
		if (clienttype(e) == CLIENTTYPE_BOT) {
			string noColor2 = strdecolorize(e.netname);

			if (noColor1 == noColor2) {
				return (true);
			}
		}
	}

	return (false);
}

/** True while Bot_InsertIntoGame runs its own ClientConnect and
PutClientInServer, so PutClientInServer leaves the team pick to it. */
bool g_botInserting;

/** Set on a bot the engine put back in after a map change; its next
SV_RunClientCommand picks it a team (Bot_CheckTeam), once the rules for
the new map are up. */
.bool botNeedsTeam;

/** In a team mode, pick the bot a team (and a class, when the team has
classes) the way a new bot does. */
void
Bot_AutoJoinTeam(ncPlayer targetBot)
{
	if (!targetBot) {
		return;
	}

	if (teams.TeamCount() > 1) {
		int wishTeam = teams.BestAutoJoinTeam();
		int totalClasses = teams.TotalClasses(wishTeam);

		ncRuleDelegate activeRules = ncRuleDelegate::ActiveInstance();
		activeRules.PlayerRequestTeam(targetBot, wishTeam);

		if (totalClasses > 0i) {
			string playerClass = teams.ClassForIndex(wishTeam, rint(random(0, totalClasses)));
			activeRules.ClientCommand(targetBot, strcat("join ", playerClass));
		}
	}
}

/** Called every SV_RunClientCommand for bots: finish a team pick that
PutClientInServer left for later. */
void
Bot_CheckTeam(ncPlayer targetBot)
{
	if (targetBot.botNeedsTeam == false) {
		return;
	}

	targetBot.botNeedsTeam = false;

	/* already on a team (the rules placed it): leave it there */
	if (teams.Valid((int)targetBot.team) == true) {
		return;
	}

	Bot_AutoJoinTeam(targetBot);
}

void
Bot_InsertIntoGame(entity targetBot)
{
	entity oldSelf = self;
	ncPlayer newBot = (ncPlayer)targetBot;

	if (!newBot) {
		return;
	}

	userinfo.SetString(newBot, "*bot", "1");

	self = targetBot;
	newBot.botNeedsTeam = false;
	g_botInserting = true;
	ClientConnect();
	PutClientInServer();
	g_botInserting = false;
	self = oldSelf;

	Bot_AutoJoinTeam(newBot);
}

bool
Bot_AddBot_f(string botName, float teamValue, float spawnDelay, string newName)
{
	int extraCount = 0i;
	int foundID = -1i;
	entity oldSelf;
	ncPlayer newBot;
	int i = 0i;

	if (!botName) {
		print("Usage: Addbot <botname> [skill 1-5] [team] [msec delay] [altname]\n");
		return (false);
	}

	/* Stiletto bots chase by line of sight and do not require waypoints. */
	if (Nodes_Available() == false) {
		ncWarning("Adding bot without waypoints; only line-of-sight navigation is available.");
	}

	/* grab the right profile id */
	for (i = 0i; i < g_botScriptCount; i++) {
		if (g_bots[i].m_strName == botName) {
			foundID = i;
			break;
		}
	}

	if (foundID == -1i) {
		ncError("Named profile %S not found.", botName);
		return (false);
	}

	oldSelf = self;
	self = spawnclient();

	if (!self) {
		ncError("Unable to add bot. Server is full.");
		self = oldSelf;
		return (false);
	}

	newBot = (ncPlayer)self;

	userinfo.SetString(newBot, "name", g_bots[foundID].m_strNetName);

	for (i = 0i; i < tokenize(g_bots[foundID].m_strExtra); i+=2) {
		userinfo.SetString(newBot, argv(i), argv(i+1));
	}

	Bot_InsertIntoGame(newBot);

	self = oldSelf;
	return (true);
}

bool
BotProfile_AddRandom(void)
{
	int startValue = (int)floor(random(0, g_botScriptCount));
	int spawnBot = -1i;

	/* sanity check */
	if (startValue >= BOTSCRIPT_MAX) {
		startValue = (int)floor(random(0, BOTSCRIPT_MAX));
	}

	/* start at a random index */
	for (int i = startValue; i < g_botScriptCount; i++) {
		if (Bot_ExistsInServer(g_bots[i].m_strNetName) == false) {
			spawnBot = i;
			break;
		}
	}

	/* still haven't found it. count down. */
	if (spawnBot == -1i) {
		for (int i = startValue - 1i; i > 0i; i--) {
			if (Bot_ExistsInServer(g_bots[i].m_strNetName) == false) {
				spawnBot = i;
				break;
			}
		}
	}

	/* every bot exists already */
	if (spawnBot == -1i) {
		ncError("Not enough profiles available.");
		return (false);
	}

	Bot_AddBot_f(g_bots[spawnBot].m_strName, 0, 0.0f, __NULL__);
	return (true);
}

void
BotProfile_Init(void)
{
	filestream botScript;
	string tempString;
	botScript_t currentDef;
	int braceDepth = 0i;

	InitStart();

	currentDef.m_strName = "";
	currentDef.m_strNetName = "";
	currentDef.m_strExtra = "";

	g_botScriptCount = 0i;

	if (autocvar_bot_enable == false) {
		InitEnd();
		return;
	}

	botScript = fopen("scripts/bots.txt", FILE_READ);

	if (botScript < 0) {
		ncError("Missing file scripts/bots.txt");
		InitEnd();
		return;
	}

	/* line by line */
	while ((tempString = fgets(botScript))) {
		int lineSegments = tokenize_console(tempString);

		/* word for word */
		for (int i = 0i; i < lineSegments; i++) {
			string word = argv(i);

			switch (word) {
			case "{":
				braceDepth++;
				break;
			case "}":
				braceDepth--;

				/* we've reached the end of a definition */
				if (braceDepth == 0) {
					/* we have something somewhat valid I guess */
					if (currentDef.m_strName != "") {
						g_bots[g_botScriptCount].m_strNetName = currentDef.m_strNetName;
						g_bots[g_botScriptCount].m_strExtra = currentDef.m_strExtra;

						if (g_bots[g_botScriptCount].m_strNetName == "") {
							g_bots[g_botScriptCount].m_strNetName = currentDef.m_strName;
						}

						g_bots[g_botScriptCount].m_strName = strtolower(currentDef.m_strName);

						/* increment the def count */
						if (g_botScriptCount < BOTSCRIPT_MAX)
							g_botScriptCount++;
					}
					currentDef.m_strName = "";
					currentDef.m_strNetName = "";
					currentDef.m_strExtra = "";
				}
				break;
			default:
				if (braceDepth == 1) {
					if (word == "name") {
						currentDef.m_strName = argv(i+1);
						i++;
					} else if (word == "funname") {
						currentDef.m_strNetName = argv(i+1);
						i++;
					} else { /* rest gets dumped into extra */
						currentDef.m_strExtra = strcat(currentDef.m_strExtra, "\"", word, "\"", " ");
					}
				}
			}
		}
	}

	fclose(botScript);
	ncLog("...%i bots parsed.", g_botScriptCount);
	InitEnd();
}

void
Bot_ListBotProfiles_f(void)
{
	if (!g_botScriptCount) {
		ncError("No bot profiles available.");
		return;
	}

	for (int i = 0; i < g_botScriptCount; i++) {
		print(sprintf("%i: %s\n", i, g_bots[i].m_strName));
		print(sprintf("\t%S\n", g_bots[i].m_strNetName));
		print(sprintf("\t%s\n", g_bots[i].m_strExtra));
	}
}
