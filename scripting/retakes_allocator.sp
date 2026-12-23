#include <sourcemod>
#include <cstrike>
#include <clientprefs>
#include "include/retakes.inc"
#include "retakes/generic.sp"

#pragma semicolon 1
#pragma newdecls required

#define MENU_TIME_LENGTH 15

// The first three are the pistols a player starts a normal round with.
#define PISTOL_GLOCK 0
#define PISTOL_USP 1
#define PISTOL_P2000 2

char g_Pistols[][][] = {
    { "weapon_glock", "Glock" },
    { "weapon_usp_silencer", "USP" },
    { "weapon_hkp2000", "P2000" },
    { "weapon_p250", "P250" },
    { "weapon_tec9", "Tec-9" },
    { "weapon_fiveseven", "Five-Seven" },
    { "weapon_deagle", "Deagle" },
    // Random pistol, must be last entry in the array
    { "", "Random" },
};

ConVar g_WeaponsCvar;
ConVar g_PistolRoundsCvar;
ConVar g_AwpsCvar;
ConVar g_GrenadesCvar;
ConVar g_MolotovsCvar;

char g_CTRifleChoice[MAXPLAYERS+1][WEAPON_STRING_LENGTH];
char g_TRifleChoice[MAXPLAYERS+1][WEAPON_STRING_LENGTH];
bool g_AwpChoice[MAXPLAYERS+1];
int g_PistolChoice[MAXPLAYERS+1];

Handle g_hCTRifleChoiceCookie;
Handle g_hTRifleChoiceCookie;
Handle g_hAwpChoiceCookie;
Handle g_PistolChoiceCookie;

public Plugin myinfo = {
    name = "CS:GO Retakes: weapon allocator",
    author = "splewis, BatMen, Ejz",
    description = "Gives out rifles or pistols and lets players set weapon preferences",
    version = PLUGIN_VERSION,
    url = "https://github.com/splewis/csgo-retakes"
};

public void OnPluginStart() {
    g_WeaponsCvar = CreateConVar("sm_retakes_weapons", "rifles", "Weapons players get: rifles or pistols");
    g_PistolRoundsCvar = CreateConVar("sm_retakes_pistol_rounds", "0", "Pistol rounds at the start of each map, before the rifles", _, true, 0.0);
    g_AwpsCvar = CreateConVar("sm_retakes_awps", "1", "AWPs per team in a rifle round", _, true, 0.0);
    g_GrenadesCvar = CreateConVar("sm_retakes_grenades", "1", "Whether players can get a random grenade", _, true, 0.0, true, 1.0);
    g_MolotovsCvar = CreateConVar("sm_retakes_molotovs", "0", "Whether the random grenade can be a molotov", _, true, 0.0, true, 1.0);

    g_hCTRifleChoiceCookie = RegClientCookie("retakes_ctriflechoice", "", CookieAccess_Private);
    g_hTRifleChoiceCookie = RegClientCookie("retakes_triflechoice", "", CookieAccess_Private);
    g_hAwpChoiceCookie = RegClientCookie("retakes_awpchoice", "", CookieAccess_Private);
    g_PistolChoiceCookie = RegClientCookie("retakes_pistolchoice", "", CookieAccess_Private);

    // Players already here when the plugin is reloaded.
    for (int i = 1; i <= MaxClients; i++) {
        if (IsClientConnected(i)) {
            OnClientConnected(i);
            if (AreClientCookiesCached(i)) {
                OnClientCookiesCached(i);
            }
        }
    }
}

public void OnClientConnected(int client) {
    g_CTRifleChoice[client] = "m4a1";
    g_TRifleChoice[client] = "ak47";
    g_AwpChoice[client] = false;
    g_PistolChoice[client] = PISTOL_USP;
}

/**
 * Updates client weapon settings according to their cookies. A cookie is empty
 * until the player picks something.
 */
public void OnClientCookiesCached(int client) {
    if (IsFakeClient(client))
        return;

    char choice[WEAPON_STRING_LENGTH];
    GetClientCookie(client, g_hCTRifleChoiceCookie, choice, sizeof(choice));
    if (choice[0] != '\0')
        g_CTRifleChoice[client] = choice;

    GetClientCookie(client, g_hTRifleChoiceCookie, choice, sizeof(choice));
    if (choice[0] != '\0')
        g_TRifleChoice[client] = choice;

    GetClientCookie(client, g_PistolChoiceCookie, choice, sizeof(choice));
    int pistol = StringToInt(choice);
    if (choice[0] != '\0' && pistol >= 0 && pistol < sizeof(g_Pistols))
        g_PistolChoice[client] = pistol;

    g_AwpChoice[client] = GetCookieBool(client, g_hAwpChoiceCookie);
}

bool PistolsOnly() {
    char weapons[16];
    g_WeaponsCvar.GetString(weapons, sizeof(weapons));
    return StrEqual(weapons, "pistols", false);
}

bool IsPistolRound() {
    return PistolsOnly() || Retakes_GetRetakeRoundsPlayed() < g_PistolRoundsCvar.IntValue;
}

public void Retakes_OnWeaponsAllocated(ArrayList tPlayers, ArrayList ctPlayers, Bombsite bombsite) {
    if (IsPistolRound()) {
        GivePistols(tPlayers, CS_TEAM_T);
        GivePistols(ctPlayers, CS_TEAM_CT);
    } else {
        GiveRifles(tPlayers, CS_TEAM_T);
        GiveRifles(ctPlayers, CS_TEAM_CT);
    }
}

void SetNades(char nades[NADE_STRING_LENGTH], int team) {
    nades = "";
    if (!g_GrenadesCvar.BoolValue)
        return;

    switch (GetRandomInt(0, g_MolotovsCvar.BoolValue ? 4 : 3)) {
        case 1: nades = "s";
        case 2: nades = "f";
        case 3: nades = "h";
        case 4: nades = (team == CS_TEAM_T) ? "m" : "i";
    }
}

/**
 * Picks who gets an AWP at random from the players who want one.
 */
void PickAwps(ArrayList players, bool awp[MAXPLAYERS+1]) {
    ArrayList wanting = new ArrayList();
    for (int i = 0; i < players.Length; i++) {
        int client = players.Get(i);
        if (g_AwpChoice[client])
            wanting.Push(client);
    }

    for (int left = g_AwpsCvar.IntValue; left > 0 && wanting.Length > 0; left--) {
        int index = RandomIndex(wanting);
        awp[wanting.Get(index)] = true;
        wanting.Erase(index);
    }
    delete wanting;
}

void GiveRifles(ArrayList players, int team) {
    bool awp[MAXPLAYERS+1];
    PickAwps(players, awp);

    char primary[WEAPON_STRING_LENGTH];
    char secondary[WEAPON_STRING_LENGTH];
    char nades[NADE_STRING_LENGTH];
    strcopy(secondary, sizeof(secondary), team == CS_TEAM_T ? "weapon_glock" : "weapon_hkp2000");

    for (int i = 0; i < players.Length; i++) {
        int client = players.Get(i);
        if (awp[client]) {
            primary = "weapon_awp";
        } else if (team == CS_TEAM_T) {
            strcopy(primary, sizeof(primary), StrEqual(g_TRifleChoice[client], "sg556") ? "weapon_sg556" : "weapon_ak47");
        } else if (StrEqual(g_CTRifleChoice[client], "m4a1_silencer")) {
            primary = "weapon_m4a1_silencer";
        } else if (StrEqual(g_CTRifleChoice[client], "aug")) {
            primary = "weapon_aug";
        } else {
            primary = "weapon_m4a1";
        }

        SetNades(nades, team);
        Retakes_SetPlayerInfo(client, primary, secondary, nades, 100, 100, true, team == CS_TEAM_CT);
    }
}

void GivePistols(ArrayList players, int team) {
    char nades[NADE_STRING_LENGTH];

    for (int i = 0; i < players.Length; i++) {
        int client = players.Get(i);
        int choice = g_PistolChoice[client];
        if (choice == sizeof(g_Pistols) - 1)
            choice = GetRandomInt(0, sizeof(g_Pistols) - 2);

        bool standard = choice <= PISTOL_P2000;
        if (standard) {
            if (team == CS_TEAM_T)
                choice = PISTOL_GLOCK;
            else if (choice == PISTOL_GLOCK)
                choice = PISTOL_USP;
        }

        SetNades(nades, team);
        // A stronger pistol comes without armor.
        Retakes_SetPlayerInfo(client, "", g_Pistols[choice][0], nades, 100, standard ? 100 : 0, false, team == CS_TEAM_CT);
    }
}

public void Retakes_OnGunsCommand(int client) {
    if (!IsPlayer(client))
        return;

    if (PistolsOnly())
        PistolMenu(client);
    else
        CTRifleMenu(client);
}

void CTRifleMenu(int client) {
    Menu menu = new Menu(MenuHandler_CTRifle);
    menu.SetTitle("Select a CT rifle:");
    menu.AddItem("m4a1", "M4A4");
    menu.AddItem("m4a1_silencer", "M4A1-S");
    menu.AddItem("aug", "AUG");
    menu.Display(client, MENU_TIME_LENGTH);
}

public int MenuHandler_CTRifle(Menu menu, MenuAction action, int client, int item) {
    if (action == MenuAction_Select) {
        menu.GetItem(item, g_CTRifleChoice[client], sizeof(g_CTRifleChoice[]));
        SetClientCookie(client, g_hCTRifleChoiceCookie, g_CTRifleChoice[client]);
        TRifleMenu(client);
    } else if (action == MenuAction_End) {
        delete menu;
    }
    return 0;
}

void TRifleMenu(int client) {
    Menu menu = new Menu(MenuHandler_TRifle);
    menu.SetTitle("Select a T rifle:");
    menu.AddItem("ak47", "AK-47");
    menu.AddItem("sg556", "SG 553");
    menu.Display(client, MENU_TIME_LENGTH);
}

public int MenuHandler_TRifle(Menu menu, MenuAction action, int client, int item) {
    if (action == MenuAction_Select) {
        menu.GetItem(item, g_TRifleChoice[client], sizeof(g_TRifleChoice[]));
        SetClientCookie(client, g_hTRifleChoiceCookie, g_TRifleChoice[client]);
        if (g_AwpsCvar.IntValue > 0)
            AwpMenu(client);
        else if (g_PistolRoundsCvar.IntValue > 0)
            PistolMenu(client);
    } else if (action == MenuAction_End) {
        delete menu;
    }
    return 0;
}

void AwpMenu(int client) {
    Menu menu = new Menu(MenuHandler_AWP);
    menu.SetTitle("Allow yourself to receive AWPs?");
    AddMenuBool(menu, true, "Yes");
    AddMenuBool(menu, false, "No");
    menu.Display(client, MENU_TIME_LENGTH);
}

public int MenuHandler_AWP(Menu menu, MenuAction action, int client, int item) {
    if (action == MenuAction_Select) {
        g_AwpChoice[client] = GetMenuBool(menu, item);
        SetCookieBool(client, g_hAwpChoiceCookie, g_AwpChoice[client]);
        if (g_PistolRoundsCvar.IntValue > 0)
            PistolMenu(client);
    } else if (action == MenuAction_End) {
        delete menu;
    }
    return 0;
}

void PistolMenu(int client) {
    Menu menu = new Menu(MenuHandler_Pistol);
    menu.SetTitle("Select a pistol:");
    for (int i = 0; i < sizeof(g_Pistols); i++) {
        AddMenuInt(menu, i, g_Pistols[i][1]);
    }
    menu.Display(client, MENU_TIME_LENGTH);
}

public int MenuHandler_Pistol(Menu menu, MenuAction action, int client, int item) {
    if (action == MenuAction_Select) {
        g_PistolChoice[client] = GetMenuInt(menu, item);
        SetCookieInt(client, g_PistolChoiceCookie, g_PistolChoice[client]);
    } else if (action == MenuAction_End) {
        delete menu;
    }
    return 0;
}
