#include <sourcemod>
#include "include/retakes.inc"
#include "retakes/generic.sp"

#pragma semicolon 1
#pragma newdecls required

public Plugin myinfo = {
    name = "CS:GO Retakes: site picker",
    author = "splewis",
    description = "Adds admin commands to pick the bombsite being used",
    version = PLUGIN_VERSION,
    url = "https://github.com/splewis/csgo-retakes"
};

ConVar g_SiteCvar;

public void OnPluginStart() {
    g_SiteCvar = CreateConVar("sm_retakes_site", "any", "Bombsite to play: any, a or b");
    RegAdminCmd("sm_site", Command_Site, ADMFLAG_CHANGEMAP);
}

public Action Command_Site(int client, int args) {
    char arg[32];
    if (args >= 1 && GetCmdArg(1, arg, sizeof(arg))) {
        if (StrEqual(arg, "a", false)) {
            g_SiteCvar.SetString("a");
            Retakes_MessageToAll("Now only using bombsite A");
        } else  if (StrEqual(arg, "b", false)) {
            g_SiteCvar.SetString("b");
            Retakes_MessageToAll("Now only using bombsite B");
        } else {
            g_SiteCvar.SetString("any");
            Retakes_MessageToAll("Now using all bombsites");
        }
    } else {
        Retakes_Message(client, "Usage: sm_site [a|b|any]");
    }
    return Plugin_Handled;
}

public void Retakes_OnSitePicked(Bombsite& site) {
    char picked[8];
    g_SiteCvar.GetString(picked, sizeof(picked));
    if (StrEqual(picked, "a", false)) {
        site = BombsiteA;
    } else if (StrEqual(picked, "b", false)) {
        site = BombsiteB;
    }
}
