#if defined _panel_settings_included
  #endinput
#endif
#define _panel_settings_included

/**
 * Applies a KeyValues settings file: sections of "convar" "value" lines.
 * "yes" and "no" mean 1 and 0. Only names starting with an allowed prefix are set.
 *
 * @return          Number of convars set, or -1 if the file could not be read
 */
stock int PanelSettings_Apply(const char[] file, const char[][] allowed, int allowedCount) {
    char path[PLATFORM_MAX_PATH];
    BuildPath(Path_SM, path, sizeof(path), "configs/%s", file);

    KeyValues kv = new KeyValues("Settings");
    if (!FileExists(path) || !kv.ImportFromFile(path)) {
        LogError("Could not read %s, so the plugin's own defaults are used", path);
        delete kv;
        return -1;
    }

    int count = 0;
    if (kv.GotoFirstSubKey()) {
        do {
            if (!kv.GotoFirstSubKey(false)) {
                continue;
            }
            do {
                char name[64];
                char value[256];
                kv.GetSectionName(name, sizeof(name));
                kv.GetString(NULL_STRING, value, sizeof(value));
                if (PanelSettings_Set(name, value, allowed, allowedCount)) {
                    count++;
                }
            } while (kv.GotoNextKey(false));
            kv.GoBack();
        } while (kv.GotoNextKey());
    }

    delete kv;
    return count;
}

static stock bool PanelSettings_Set(const char[] name, char[] value, const char[][] allowed, int allowedCount) {
    bool known = false;
    for (int i = 0; i < allowedCount && !known; i++) {
        known = strncmp(name, allowed[i], strlen(allowed[i]), false) == 0;
    }

    ConVar convar = known ? FindConVar(name) : null;
    if (convar == null) {
        LogError("Unknown setting \"%s\"", name);
        return false;
    }

    if (StrEqual(value, "yes", false)) {
        convar.SetString("1");
    } else if (StrEqual(value, "no", false)) {
        convar.SetString("0");
    } else {
        convar.SetString(value);
    }
    return true;
}
