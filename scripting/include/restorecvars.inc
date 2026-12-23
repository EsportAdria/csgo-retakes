#if defined _restorecvars_included
  #endinput
#endif
#define _restorecvars_included

#define CVAR_NAME_MAX_LENGTH 255
#define CVAR_VALUE_MAX_LENGTH 255

static ArrayList s_Names;
static ArrayList s_Values;

/**
 * Remembers a cvar's value until RestoreSavedCvars. Saving it again before that
 * keeps the first value, since the later one is already our own.
 */
stock void SaveCvar(const char[] name) {
    if (s_Names == null) {
        s_Names = new ArrayList(ByteCountToCells(CVAR_NAME_MAX_LENGTH));
        s_Values = new ArrayList(ByteCountToCells(CVAR_VALUE_MAX_LENGTH));
    }

    ConVar cvar = FindConVar(name);
    if (cvar == null || s_Names.FindString(name) != -1) {
        return;
    }

    char value[CVAR_VALUE_MAX_LENGTH];
    cvar.GetString(value, sizeof(value));
    s_Names.PushString(name);
    s_Values.PushString(value);
}

/**
 * Gives every saved cvar its old value back.
 */
stock void RestoreSavedCvars() {
    if (s_Names == null) {
        return;
    }

    char name[CVAR_NAME_MAX_LENGTH];
    char value[CVAR_VALUE_MAX_LENGTH];
    for (int i = 0; i < s_Names.Length; i++) {
        s_Names.GetString(i, name, sizeof(name));
        s_Values.GetString(i, value, sizeof(value));

        ConVar cvar = FindConVar(name);
        if (cvar != null) {
            cvar.SetString(value);
        }
    }
    s_Names.Clear();
    s_Values.Clear();
}

/**
 * Saves every cvar a cfg file sets, then runs the file.
 */
stock void ExecuteAndSaveCvars(const char[] cfgFile) {
    char path[PLATFORM_MAX_PATH];
    Format(path, sizeof(path), "cfg/%s", cfgFile);

    File file = OpenFile(path, "r");
    if (file == null) {
        LogError("Failed to open file for reading: %s", path);
        return;
    }

    char line[CVAR_NAME_MAX_LENGTH + CVAR_VALUE_MAX_LENGTH];
    char name[CVAR_NAME_MAX_LENGTH];
    while (!file.EndOfFile() && file.ReadLine(line, sizeof(line))) {
        TrimString(line);
        if (BreakString(line, name, sizeof(name)) != -1) {
            SaveCvar(name);
        }
    }
    delete file;

    ServerCommand("exec %s", cfgFile);
    ServerExecute();
}
