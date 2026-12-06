/* Browser HTML owns these menus. Keep the native command contract for CSQC. */
#include "quakedef.h"
static cvar_t web_menu = CVAR("web_menu", "title");
static cvar_t web_selector = CVAR("web_selector", "waiting");
static menu_t browser_menu;

static void BrowserMenu_Release(menu_t *menu, qboolean forced)
{
    Cvar_Set(&web_menu, "");
}
static void BrowserMenu_Close(void)
{
    Cvar_Set(&web_menu, "");
    Menu_Unlink(&browser_menu, false);
}
static qboolean BrowserMenu_Key(menu_t *menu, qboolean down, unsigned int device, int key, int unicode)
{
    if (down && key == K_ESCAPE) BrowserMenu_Close();
    return true;
}
static void BrowserMenu_Open(void)
{
    const char *kind = Cmd_Argv(1);
    Menu_Unlink(&browser_menu, false);
    Cvar_Set(&web_menu, !strcmp(kind, "arena") ? "arena" : cls.state == ca_active ? "pause" : "title");
    Cvar_Set(&web_selector, Cmd_Argc() > 2 ? Cmd_Argv(2) : "waiting");
    memset(&browser_menu, 0, sizeof(browser_menu));
    browser_menu.keyevent = BrowserMenu_Key;
    browser_menu.release = BrowserMenu_Release;
    Menu_Push(&browser_menu, false);
}
qboolean WebcoreMenu_IsBackgroundMap(void) { return false; }
void WebcoreMenu_Frame(void) { }
void WebcoreMenu_RegisterCommands(void)
{
    Cvar_Register(&web_menu, "Browser UI");
    Cvar_Register(&web_selector, "Browser UI");
    Cmd_AddCommand("menu_webcore", BrowserMenu_Open);
    Cmd_AddCommand("menu_webcore_title", BrowserMenu_Open);
    Cmd_AddCommand("webcore_closemenu", BrowserMenu_Close);
}
