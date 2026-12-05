/* Included only in the staged browser engine. Same-origin HTML UI bridge. */
EMSCRIPTEN_KEEPALIVE void Stiletto_Command(const char *command)
{
    if (host_initialized && command) {
        Cbuf_AddText(command, RESTRICT_LOCAL);
        Cbuf_AddText("\n", RESTRICT_LOCAL);
    }
}

EMSCRIPTEN_KEEPALIVE const char *Stiletto_Cvar(const char *name)
{
    return host_initialized ? Cvar_VariableString(name) : "";
}

EMSCRIPTEN_KEEPALIVE int Stiletto_Active(void)
{
    return host_initialized && cls.state == ca_active;
}

EMSCRIPTEN_KEEPALIVE int Stiletto_Console(void)
{
    return host_initialized && (Key_Dest_Has(kdm_console));
}
