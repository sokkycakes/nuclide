#include <windows.h>
#include <string.h>
#include <wchar.h>

int updater_run_apply(BOOL verify_checksums);

static BOOL append_argument(wchar_t *command, size_t capacity,
    const wchar_t *argument)
{
    size_t length = wcslen(command);
    size_t argument_length = wcslen(argument);

    if (length + argument_length + 2 >= capacity) {
        return FALSE;
    }

    if (length != 0) {
        command[length++] = L' ';
        command[length] = L'\0';
    }

    memcpy(command + length, argument, (argument_length + 1) * sizeof(*argument));
    return TRUE;
}

static BOOL append_quoted_argument(wchar_t *command, size_t capacity,
    const wchar_t *argument)
{
    size_t length = wcslen(command);
    size_t argument_length = wcslen(argument);

    /* This launcher only supplies known, local paths. */
    if (length + argument_length + 4 >= capacity) {
        return FALSE;
    }

    if (length != 0) {
        command[length++] = L' ';
        command[length] = L'\0';
    }

    command[length++] = L'"';
    memcpy(command + length, argument, argument_length * sizeof(*argument));
    length += argument_length;
    command[length++] = L'"';
    command[length] = L'\0';
    return TRUE;
}

static BOOL wants_apply_mode(const wchar_t *command_line, const wchar_t *root,
    BOOL *verify_checksums, BOOL *play_requested)
{
    wchar_t request_path[MAX_PATH];

    *verify_checksums = TRUE;
    *play_requested = FALSE;
    if (command_line && wcsstr(command_line, L"--apply")) {
        /* A restarted apply passes this so the checkbox survives the handoff. */
        if (wcsstr(command_line, L"--skip-checksums"))
            *verify_checksums = FALSE;
        return TRUE;
    }

    swprintf_s(request_path, MAX_PATH, L"%ls\\apply.request", root);
    if (GetFileAttributesW(request_path) != INVALID_FILE_ATTRIBUTES) {
        char request[32] = { 0 };
        DWORD bytes = 0;
        HANDLE file = CreateFileW(request_path, GENERIC_READ, FILE_SHARE_READ,
            NULL, OPEN_EXISTING, FILE_ATTRIBUTE_NORMAL, NULL);
        if (file != INVALID_HANDLE_VALUE) {
            /* Legacy, unreadable and unknown requests keep verification on. */
            if (ReadFile(file, request, sizeof(request) - 1, &bytes, NULL)) {
                if (bytes == strlen("skip-checksums") &&
                    memcmp(request, "skip-checksums", bytes) == 0)
                    *verify_checksums = FALSE;
                else if (bytes == 4 && memcmp(request, "play", bytes) == 0)
                    *play_requested = TRUE;
            }
            CloseHandle(file);
        }
        DeleteFileW(request_path);
        return TRUE;
    }
    return FALSE;
}

static int launch_game(const wchar_t *root)
{
    wchar_t game_dir[MAX_PATH];
    wchar_t game_exe[MAX_PATH];
    wchar_t command[MAX_PATH + 4] = { 0 };
    STARTUPINFOW startup = { 0 };
    PROCESS_INFORMATION process = { 0 };
    DWORD attributes;

    startup.cb = sizeof(startup);
    swprintf_s(game_dir, MAX_PATH, L"%ls\\game", root);
    swprintf_s(game_exe, MAX_PATH, L"%ls\\stiletto.exe", game_dir);
    attributes = GetFileAttributesW(game_exe);
    if (attributes == INVALID_FILE_ATTRIBUTES || (attributes & FILE_ATTRIBUTE_DIRECTORY)) {
        swprintf_s(game_exe, MAX_PATH, L"%ls\\fteqw64.exe", game_dir);
        attributes = GetFileAttributesW(game_exe);
    }
    if (attributes == INVALID_FILE_ATTRIBUTES || (attributes & FILE_ATTRIBUTE_DIRECTORY)) {
        MessageBoxW(NULL, L"The game is not installed yet.\n\nInstall or update the game, then press Play.",
            L"Stiletto", MB_ICONERROR | MB_OK);
        return 1;
    }
    if (!append_quoted_argument(command, sizeof(command) / sizeof(*command), game_exe))
        return 1;
    if (!CreateProcessW(game_exe, command, NULL, NULL, FALSE, 0, NULL,
            game_dir, &startup, &process)) {
        wchar_t message[256];
        swprintf_s(message, 256, L"Could not start the game.\n\nWindows error %lu.", GetLastError());
        MessageBoxW(NULL, message, L"Stiletto", MB_ICONERROR | MB_OK);
        return 1;
    }
    CloseHandle(process.hThread);
    CloseHandle(process.hProcess);
    return 0;
}

int WINAPI wWinMain(HINSTANCE instance, HINSTANCE previous_instance,
    PWSTR command_line, int show_command)
{
    wchar_t executable_path[MAX_PATH];
    wchar_t application_root[MAX_PATH];
    wchar_t runtime_path[MAX_PATH];
    wchar_t qml_path[MAX_PATH];
    wchar_t command[MAX_PATH * 3];
    STARTUPINFOW startup_info = { 0 };
    PROCESS_INFORMATION process_info = { 0 };
    DWORD path_length;
    wchar_t *separator;
    BOOL verify_checksums;
    BOOL play_requested;

    (void)instance;
    (void)previous_instance;
    (void)show_command;

    startup_info.cb = sizeof(startup_info);

    path_length = GetModuleFileNameW(NULL, executable_path,
        (DWORD)(sizeof(executable_path) / sizeof(*executable_path)));
    if (path_length == 0 || path_length == (sizeof(executable_path) / sizeof(*executable_path))) {
        MessageBoxW(NULL, L"Could not determine the launcher location.",
            L"Nuclide Launcher", MB_ICONERROR | MB_OK);
        return 1;
    }

    wcscpy_s(application_root, sizeof(application_root) / sizeof(*application_root),
        executable_path);
    separator = wcsrchr(application_root, L'\\');
    if (separator == NULL) {
        MessageBoxW(NULL, L"Could not determine the launcher folder.",
            L"Nuclide Launcher", MB_ICONERROR | MB_OK);
        return 1;
    }
    *separator = L'\0';

    if (command_line && wcscmp(command_line, L"--play") == 0)
        return launch_game(application_root);

    /* Same exe, apply mode: download/verify/replace then exit (no UI). */
    if (wants_apply_mode(command_line, application_root, &verify_checksums, &play_requested))
        return play_requested ? launch_game(application_root) : updater_run_apply(verify_checksums);

    {
        wchar_t old_exe[MAX_PATH];
        _snwprintf_s(old_exe, MAX_PATH, _TRUNCATE, L"%s.old", executable_path);
        DeleteFileW(old_exe);
    }

    swprintf_s(runtime_path, sizeof(runtime_path) / sizeof(*runtime_path),
        L"%ls\\runtime\\qml.exe", application_root);
    swprintf_s(qml_path, sizeof(qml_path) / sizeof(*qml_path),
        L"%ls\\app\\main.qml", application_root);

    if (GetFileAttributesW(runtime_path) == INVALID_FILE_ATTRIBUTES ||
        GetFileAttributesW(qml_path) == INVALID_FILE_ATTRIBUTES) {
        MessageBoxW(NULL,
            L"The launcher runtime is incomplete.\n\nExpected runtime\\qml.exe and app\\main.qml next to NuclideLauncher.exe.",
            L"Nuclide Launcher", MB_ICONERROR | MB_OK);
        return 1;
    }

    command[0] = L'\0';
    if (!append_quoted_argument(command, sizeof(command) / sizeof(*command), runtime_path) ||
        !append_quoted_argument(command, sizeof(command) / sizeof(*command), qml_path) ||
        !append_argument(command, sizeof(command) / sizeof(*command), L"-style") ||
        !append_argument(command, sizeof(command) / sizeof(*command), L"Fusion")) {
        MessageBoxW(NULL, L"The launcher command line is too long.",
            L"Nuclide Launcher", MB_ICONERROR | MB_OK);
        return 1;
    }

    /* Match Qt Design Studio Fusion preview (default on Windows is native). */
    SetEnvironmentVariableW(L"QT_QUICK_CONTROLS_STYLE", L"Fusion");
    /* Allow XMLHttpRequest to read/write local status + config beside the app. */
    SetEnvironmentVariableW(L"QML_XHR_ALLOW_FILE_READ", L"1");
    SetEnvironmentVariableW(L"QML_XHR_ALLOW_FILE_WRITE", L"1");

    if (!CreateProcessW(NULL, command, NULL, NULL, FALSE, 0, NULL,
            application_root, &startup_info, &process_info)) {
        wchar_t message[512];
        swprintf_s(message, sizeof(message) / sizeof(*message),
            L"Could not start the QML runtime.\n\nWindows error %lu.", GetLastError());
        MessageBoxW(NULL, message, L"Nuclide Launcher", MB_ICONERROR | MB_OK);
        return 1;
    }

    CloseHandle(process_info.hThread);
    CloseHandle(process_info.hProcess);
    return 0;
}
