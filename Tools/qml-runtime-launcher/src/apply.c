#include <windows.h>
#include <winhttp.h>
#include <bcrypt.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <wchar.h>

#include "apply_path.h"

#pragma comment(lib, "winhttp.lib")
#pragma comment(lib, "bcrypt.lib")

#ifndef WINHTTP_OPTION_ENABLE_HTTP_PROTOCOL
#define WINHTTP_OPTION_ENABLE_HTTP_PROTOCOL 133
#endif
#ifndef WINHTTP_PROTOCOL_FLAG_HTTP2
#define WINHTTP_PROTOCOL_FLAG_HTTP2 0x1
#endif

/* ponytail: 4 parallel GETs share one WinHTTP session. A single huge file still
   uses one connection; raise this or add range requests if that file dominates. */
#define DOWNLOAD_WORKERS 4
#define DOWNLOAD_BUFFER (1024 * 1024)
#define STATUS_INTERVAL_MS 250
#define DOWNLOAD_ATTEMPTS 3

enum {
    JOB_PENDING = 0,
    JOB_CHECKING = 1,
    JOB_DOWNLOADING = 2,
    JOB_DONE = 3,
    JOB_FAILED = 4
};

static int json_escape_string(const char *value, char *out, size_t capacity)
{
    size_t used = 0;
    const unsigned char *p = (const unsigned char *)(value ? value : "");
    while (*p) {
        size_t needed = *p < 0x20 ? 6 : (*p == '"' || *p == '\\' ? 2 : 1);
        if (used + needed >= capacity)
            return 0;
        if (*p < 0x20) {
            sprintf_s(out + used, capacity - used, "\\u%04x", (unsigned int)*p);
            used += 6;
        } else {
            if (*p == '"' || *p == '\\')
                out[used++] = '\\';
            out[used++] = (char)*p;
        }
        p++;
    }
    out[used] = '\0';
    return 1;
}

static void status_write(const wchar_t *path, const char *phase, double progress,
    const char *message, const char *version)
{
    char json[4096];
    char escaped_phase[128];
    char escaped_message[2048];
    char escaped_version[800];
    wchar_t tmp[MAX_PATH];
    HANDLE file;
    DWORD written;
    int n;

    if (!path || !path[0])
        return;
    if (!json_escape_string(phase, escaped_phase, sizeof(escaped_phase)) ||
        !json_escape_string(message, escaped_message, sizeof(escaped_message)) ||
        !json_escape_string(version, escaped_version, sizeof(escaped_version)))
        return;

    if (version && version[0]) {
        n = _snprintf_s(json, sizeof(json), _TRUNCATE,
            "{\"phase\":\"%s\",\"progress\":%.4f,\"message\":\"%s\",\"version\":\"%s\"}",
            escaped_phase, progress, escaped_message, escaped_version);
    } else {
        n = _snprintf_s(json, sizeof(json), _TRUNCATE,
            "{\"phase\":\"%s\",\"progress\":%.4f,\"message\":\"%s\"}",
            escaped_phase, progress, escaped_message);
    }
    if (n <= 0)
        return;

    _snwprintf_s(tmp, MAX_PATH, _TRUNCATE, L"%s.tmp", path);
    file = CreateFileW(tmp, GENERIC_WRITE, 0, NULL, CREATE_ALWAYS,
        FILE_ATTRIBUTE_NORMAL, NULL);
    if (file == INVALID_HANDLE_VALUE)
        return;
    WriteFile(file, json, (DWORD)strlen(json), &written, NULL);
    CloseHandle(file);
    MoveFileExW(tmp, path, MOVEFILE_REPLACE_EXISTING);
}

static wchar_t *utf8_to_wide(const char *utf8)
{
    int chars = MultiByteToWideChar(CP_UTF8, 0, utf8, -1, NULL, 0);
    wchar_t *out;
    if (chars <= 0)
        return NULL;
    out = (wchar_t *)malloc((size_t)chars * sizeof(wchar_t));
    if (!out)
        return NULL;
    MultiByteToWideChar(CP_UTF8, 0, utf8, -1, out, chars);
    return out;
}

static int json_string_after_key(const char *json, const char *key, char *out, size_t out_cap)
{
    char pattern[128];
    const char *p;
    const char *start;
    const char *end;
    size_t len;

    _snprintf_s(pattern, sizeof(pattern), _TRUNCATE, "\"%s\"", key);
    p = strstr(json, pattern);
    if (!p)
        return 0;
    p = strchr(p + strlen(pattern), ':');
    if (!p)
        return 0;
    p++;
    while (*p == ' ' || *p == '\t' || *p == '\r' || *p == '\n')
        p++;
    if (*p != '"')
        return 0;
    start = p + 1;
    end = start;
    while (*end && *end != '"') {
        if (*end == '\\' && end[1])
            end += 2;
        else
            end++;
    }
    if (*end != '"')
        return 0;
    len = (size_t)(end - start);
    if (len + 1 > out_cap)
        len = out_cap - 1;
    memcpy(out, start, len);
    out[len] = '\0';
    return 1;
}

static int json_u64_after_key(const char *json, const char *key, unsigned long long *out)
{
    char pattern[128];
    const char *p;
    char *end = NULL;
    unsigned long long value;

    _snprintf_s(pattern, sizeof(pattern), _TRUNCATE, "\"%s\"", key);
    p = strstr(json, pattern);
    if (!p)
        return 0;
    p = strchr(p + strlen(pattern), ':');
    if (!p)
        return 0;
    p++;
    while (*p == ' ' || *p == '\t' || *p == '\r' || *p == '\n')
        p++;
    if (*p < '0' || *p > '9')
        return 0;
    value = _strtoui64(p, &end, 10);
    if (end == p)
        return 0;
    *out = value;
    return 1;
}

static int read_file_utf8(const wchar_t *path, char **out_data)
{
    HANDLE file;
    DWORD size;
    DWORD read;
    char *data;
    DWORD tries;

    for (tries = 0; tries < 50; tries++) {
        file = CreateFileW(path, GENERIC_READ, FILE_SHARE_READ, NULL, OPEN_EXISTING,
            FILE_ATTRIBUTE_NORMAL, NULL);
        if (file != INVALID_HANDLE_VALUE)
            break;
        Sleep(100);
    }
    if (file == INVALID_HANDLE_VALUE)
        return 0;
    size = GetFileSize(file, NULL);
    data = (char *)malloc((size_t)size + 1);
    if (!data) {
        CloseHandle(file);
        return 0;
    }
    if (!ReadFile(file, data, size, &read, NULL)) {
        free(data);
        CloseHandle(file);
        return 0;
    }
    data[read] = '\0';
    CloseHandle(file);
    *out_data = data;
    return 1;
}

static int sha256_hex_file(const wchar_t *path, char out_hex[65])
{
    BCRYPT_ALG_HANDLE alg = NULL;
    BCRYPT_HASH_HANDLE hash = NULL;
    PUCHAR hash_obj = NULL;
    UCHAR digest[32];
    DWORD hash_obj_len = 0;
    DWORD data_len = 0;
    HANDLE file = INVALID_HANDLE_VALUE;
    UCHAR buffer[64 * 1024];
    DWORD read;
    DWORD i;
    DWORD tries;
    NTSTATUS st;

    for (tries = 0; tries < 50; tries++) {
        file = CreateFileW(path, GENERIC_READ,
            FILE_SHARE_READ | FILE_SHARE_WRITE | FILE_SHARE_DELETE,
            NULL, OPEN_EXISTING, FILE_ATTRIBUTE_NORMAL, NULL);
        if (file != INVALID_HANDLE_VALUE)
            break;
        Sleep(100);
    }
    if (file == INVALID_HANDLE_VALUE)
        return 0;

    st = BCryptOpenAlgorithmProvider(&alg, BCRYPT_SHA256_ALGORITHM, NULL, 0);
    if (st < 0)
        goto fail;
    st = BCryptGetProperty(alg, BCRYPT_OBJECT_LENGTH, (PUCHAR)&hash_obj_len,
        sizeof(hash_obj_len), &data_len, 0);
    if (st < 0 || hash_obj_len == 0)
        goto fail;
    hash_obj = (PUCHAR)malloc(hash_obj_len);
    if (!hash_obj)
        goto fail;
    st = BCryptCreateHash(alg, &hash, hash_obj, hash_obj_len, NULL, 0, 0);
    if (st < 0)
        goto fail;

    for (;;) {
        if (!ReadFile(file, buffer, sizeof(buffer), &read, NULL))
            goto fail;
        if (read == 0)
            break;
        st = BCryptHashData(hash, buffer, read, 0);
        if (st < 0)
            goto fail;
    }

    st = BCryptFinishHash(hash, digest, sizeof(digest), 0);
    if (st < 0)
        goto fail;

    for (i = 0; i < 32; i++)
        sprintf_s(out_hex + i * 2, 3, "%02x", digest[i]);
    out_hex[64] = '\0';

    BCryptDestroyHash(hash);
    BCryptCloseAlgorithmProvider(alg, 0);
    free(hash_obj);
    CloseHandle(file);
    return 1;

fail:
    if (hash)
        BCryptDestroyHash(hash);
    if (alg)
        BCryptCloseAlgorithmProvider(alg, 0);
    free(hash_obj);
    if (file != INVALID_HANDLE_VALUE)
        CloseHandle(file);
    return 0;
}

static HINTERNET open_session(void)
{
    HINTERNET session;
    DWORD protocols = WINHTTP_PROTOCOL_FLAG_HTTP2;

    session = WinHttpOpen(L"StilettoUpdater/1.0", WINHTTP_ACCESS_TYPE_DEFAULT_PROXY,
        WINHTTP_NO_PROXY_NAME, WINHTTP_NO_PROXY_BYPASS, 0);
    if (!session)
        return NULL;
    /* HTTP/2 when the server allows it; HTTP/1.1 remains the fallback. */
    WinHttpSetOption(session, WINHTTP_OPTION_ENABLE_HTTP_PROTOCOL,
        &protocols, sizeof(protocols));
    WinHttpSetTimeouts(session, 15000, 15000, 30000, 30000);
    return session;
}

/* 1 = saved, 0 = transport or disk failure, -1 = could not hash the bytes. */
static int download_url(HINTERNET session, const char *url_utf8, const wchar_t *dest_path,
    int want_hash, char out_sha[65], char error[160],
    void (*report)(void *, unsigned long long, unsigned long long, int), void *report_ctx)
{
    wchar_t *url_w = NULL;
    URL_COMPONENTS parts;
    wchar_t host[256];
    wchar_t url_path[2048];
    wchar_t extra[1024];
    wchar_t full_path[3072];
    wchar_t length_text[32];
    HINTERNET connect = NULL;
    HINTERNET request = NULL;
    BCRYPT_ALG_HANDLE alg = NULL;
    BCRYPT_HASH_HANDLE hash = NULL;
    PUCHAR hash_obj = NULL;
    DWORD hash_obj_len = 0;
    DWORD hash_data_len = 0;
    UCHAR digest[32];
    DWORD bytes;
    DWORD written;
    unsigned long long downloaded = 0;
    unsigned long long content_length = 0;
    DWORD len;
    DWORD status_code = 0;
    DWORD status_len;
    HANDLE out = INVALID_HANDLE_VALUE;
    BYTE *buffer = NULL;
    BOOL https;
    int result = 0;
    NTSTATUS st;
    int i;
    const char *stage = "Preparing download";
    DWORD failure;

    error[0] = '\0';

    buffer = (BYTE *)malloc(DOWNLOAD_BUFFER);
    if (!buffer) {
        strcpy_s(error, 160, "Out of memory");
        return 0;
    }
    url_w = utf8_to_wide(url_utf8);
    if (!url_w)
        goto done;

    memset(&parts, 0, sizeof(parts));
    parts.dwStructSize = sizeof(parts);
    parts.lpszHostName = host;
    parts.dwHostNameLength = 256;
    parts.lpszUrlPath = url_path;
    parts.dwUrlPathLength = 2048;
    parts.lpszExtraInfo = extra;
    parts.dwExtraInfoLength = 1024;

    if (!WinHttpCrackUrl(url_w, 0, 0, &parts))
        goto done;
    https = (parts.nScheme == INTERNET_SCHEME_HTTPS);

    connect = WinHttpConnect(session, host, parts.nPort, 0);
    if (!connect)
        goto done;

    _snwprintf_s(full_path, 3072, _TRUNCATE, L"%s%s", url_path, extra[0] ? extra : L"");
    request = WinHttpOpenRequest(connect, L"GET", full_path, NULL, WINHTTP_NO_REFERER,
        WINHTTP_DEFAULT_ACCEPT_TYPES, https ? WINHTTP_FLAG_SECURE : 0);
    if (!request)
        goto done;
    stage = "Sending request";
    if (!WinHttpSendRequest(request, WINHTTP_NO_ADDITIONAL_HEADERS, 0,
            WINHTTP_NO_REQUEST_DATA, 0, 0, 0))
        goto done;
    stage = "Receiving response";
    if (!WinHttpReceiveResponse(request, NULL))
        goto done;

    status_len = sizeof(status_code);
    if (!WinHttpQueryHeaders(request,
        WINHTTP_QUERY_STATUS_CODE | WINHTTP_QUERY_FLAG_NUMBER,
        WINHTTP_HEADER_NAME_BY_INDEX, &status_code, &status_len, WINHTTP_NO_HEADER_INDEX))
        goto done;
    if (status_code != 200) {
        _snprintf_s(error, 160, _TRUNCATE, "HTTP %lu", status_code);
        goto done;
    }

    len = sizeof(length_text);
    if (WinHttpQueryHeaders(request, WINHTTP_QUERY_CONTENT_LENGTH,
            WINHTTP_HEADER_NAME_BY_INDEX, length_text, &len, WINHTTP_NO_HEADER_INDEX))
        content_length = _wcstoui64(length_text, NULL, 10);
    if (report)
        report(report_ctx, 0, content_length, 1);

    stage = "Creating download file";
    out = CreateFileW(dest_path, GENERIC_WRITE, 0, NULL, CREATE_ALWAYS,
        FILE_FLAG_SEQUENTIAL_SCAN, NULL);
    if (out == INVALID_HANDLE_VALUE)
        goto done;

    if (want_hash) {
        st = BCryptOpenAlgorithmProvider(&alg, BCRYPT_SHA256_ALGORITHM, NULL, 0);
        if (st < 0)
            goto hash_fail;
        st = BCryptGetProperty(alg, BCRYPT_OBJECT_LENGTH, (PUCHAR)&hash_obj_len,
            sizeof(hash_obj_len), &hash_data_len, 0);
        if (st < 0 || hash_obj_len == 0)
            goto hash_fail;
        hash_obj = (PUCHAR)malloc(hash_obj_len);
        if (!hash_obj)
            goto hash_fail;
        st = BCryptCreateHash(alg, &hash, hash_obj, hash_obj_len, NULL, 0, 0);
        if (st < 0)
            goto hash_fail;
    }

    for (;;) {
        bytes = 0;
        stage = "Reading response";
        if (!WinHttpReadData(request, buffer, DOWNLOAD_BUFFER, &bytes))
            goto done;
        if (bytes == 0)
            break;
        written = 0;
        stage = "Writing download file";
        if (!WriteFile(out, buffer, bytes, &written, NULL) || written != bytes)
            goto done;
        if (want_hash) {
            st = BCryptHashData(hash, buffer, bytes, 0);
            if (st < 0)
                goto hash_fail;
        }
        downloaded += bytes;
        if (report)
            report(report_ctx, downloaded, content_length, 0);
    }

    if (content_length && downloaded != content_length) {
        strcpy_s(error, 160, "Incomplete response");
        goto done;
    }

    if (want_hash) {
        st = BCryptFinishHash(hash, digest, sizeof(digest), 0);
        if (st < 0)
            goto hash_fail;
        for (i = 0; i < 32; i++)
            sprintf_s(out_sha + i * 2, 3, "%02x", digest[i]);
        out_sha[64] = '\0';
    }

    result = 1;
    goto done;

hash_fail:
    result = -1;
    strcpy_s(error, 160, "Couldn't hash download");

done:
    failure = GetLastError();
    if (!result && !error[0])
        _snprintf_s(error, 160, _TRUNCATE, "%s (Windows error %lu)", stage, failure);
    if (hash)
        BCryptDestroyHash(hash);
    if (alg)
        BCryptCloseAlgorithmProvider(alg, 0);
    free(hash_obj);
    if (out != INVALID_HANDLE_VALUE)
        CloseHandle(out);
    if (request)
        WinHttpCloseHandle(request);
    if (connect)
        WinHttpCloseHandle(connect);
    free(url_w);
    free(buffer);
    return result;
}

/* Create every directory component in a wide path (backslash-separated). */
static int ensure_parent_dirs(const wchar_t *path)
{
    wchar_t tmp[MAX_PATH];
    wchar_t *p;
    wcscpy_s(tmp, MAX_PATH, path);
    p = tmp;
    /* skip \\server\share or drive letter root */
    if (tmp[0] == L'\\' && tmp[1] == L'\\') {
        p = wcschr(p + 2, L'\\');
        if (p) p = wcschr(p + 1, L'\\');
        if (!p) return 1;
        p++;
    } else if (tmp[1] == L':') {
        p = tmp + 2;
    }
    while (*p) {
        if (*p == L'\\') {
            *p = L'\0';
            CreateDirectoryW(tmp, NULL);
            *p = L'\\';
        }
        p++;
    }
    return 1;
}

typedef struct file_job {
    char path[260];
    char url[1024];
    char sha[80];
    unsigned long long size;
    int has_size;
    int is_launcher;
    wchar_t dest[MAX_PATH];
    wchar_t partial[MAX_PATH];
    LONG state;
    LONG attempt;
    LONG64 received;
    LONG64 total;
} file_job;

typedef struct download_pool {
    HINTERNET session;
    file_job *jobs;
    int job_count;
    LONG next_job;
    LONG failed;
    int error_code;
    char error_msg[512];
    BOOL verify;
    const wchar_t *status_path;
    ULONGLONG last_status_ms;
    CRITICAL_SECTION lock;
} download_pool;

typedef struct chunk_ctx {
    download_pool *pool;
    int index;
} chunk_ctx;

static int apply_finish(HINTERNET session, char *manifest, file_job *jobs,
    CRITICAL_SECTION *lock, int lock_ready, int code)
{
    if (lock_ready && lock)
        DeleteCriticalSection(lock);
    if (session)
        WinHttpCloseHandle(session);
    free(jobs);
    free(manifest);
    return code;
}

static void pool_set_error(download_pool *pool, int code, const char *message)
{
    EnterCriticalSection(&pool->lock);
    if (!pool->failed) {
        pool->error_code = code;
        _snprintf_s(pool->error_msg, sizeof(pool->error_msg), _TRUNCATE, "%s", message);
    }
    InterlockedIncrement(&pool->failed);
    LeaveCriticalSection(&pool->lock);
}

static void pool_report(download_pool *pool, int force)
{
    ULONGLONG now;
    double sum = 0;
    int i;
    int done = 0;
    int shown;
    const char *verb = "Checking";
    const char *shown_path = "";
    LONG attempt = 0;
    char message[320];

    EnterCriticalSection(&pool->lock);
    now = GetTickCount64();
    if (!force && pool->last_status_ms != 0 && now - pool->last_status_ms < STATUS_INTERVAL_MS) {
        LeaveCriticalSection(&pool->lock);
        return;
    }
    for (i = 0; i < pool->job_count; i++) {
        file_job *job = &pool->jobs[i];
        LONG state = InterlockedCompareExchange(&job->state, 0, 0);
        LONG64 total;
        LONG64 got;
        if (state == JOB_DONE) {
            sum += 1.0;
            done++;
            continue;
        }
        if (state == JOB_CHECKING && verb[0] == 'C')
            shown_path = job->path;
        if (state != JOB_DOWNLOADING)
            continue;
        total = InterlockedCompareExchange64(&job->total, 0, 0);
        got = InterlockedCompareExchange64(&job->received, 0, 0);
        verb = "Downloading";
        shown_path = job->path;
        attempt = InterlockedCompareExchange(&job->attempt, 0, 0);
        if (total > 0) {
            double portion = (double)got / (double)total;
            if (portion > 1.0)
                portion = 1.0;
            sum += portion;
        }
    }
    shown = done + 1;
    if (shown > pool->job_count)
        shown = pool->job_count;
    _snprintf_s(message, sizeof(message), _TRUNCATE, "%s %d/%d: %s...",
        verb, shown, pool->job_count, shown_path);
    if (attempt > 1)
        _snprintf_s(message, sizeof(message), _TRUNCATE, "Retry %ld/%d: %s...",
            attempt, DOWNLOAD_ATTEMPTS, shown_path);
    pool->last_status_ms = GetTickCount64();
    status_write(pool->status_path, "download",
        pool->job_count ? 0.95 * sum / (double)pool->job_count : 0, message, NULL);
    LeaveCriticalSection(&pool->lock);
}

static void job_on_chunk(void *ctx, unsigned long long got, unsigned long long total, int force)
{
    chunk_ctx *chunk = (chunk_ctx *)ctx;
    file_job *job = &chunk->pool->jobs[chunk->index];
    InterlockedExchange64(&job->received, (LONG64)got);
    InterlockedExchange64(&job->total, (LONG64)total);
    pool_report(chunk->pool, force);
}

static int file_already_matches(const file_job *job, const wchar_t *path)
{
    HANDLE file;
    LARGE_INTEGER size;
    char actual[65];

    if (!job->sha[0])
        return 0;
    file = CreateFileW(path, GENERIC_READ, FILE_SHARE_READ | FILE_SHARE_WRITE | FILE_SHARE_DELETE,
        NULL, OPEN_EXISTING, FILE_ATTRIBUTE_NORMAL, NULL);
    if (file == INVALID_HANDLE_VALUE)
        return 0;
    if (!GetFileSizeEx(file, &size)) {
        CloseHandle(file);
        return 0;
    }
    CloseHandle(file);
    if (job->has_size && (unsigned long long)size.QuadPart != job->size)
        return 0;
    if (!sha256_hex_file(path, actual))
        return 0;
    return _stricmp(actual, job->sha) == 0;
}

static DWORD WINAPI download_worker(LPVOID param)
{
    download_pool *pool = (download_pool *)param;

    for (;;) {
        int idx;
        file_job *job;
        chunk_ctx ctx;
        char actual[65];
        int rc;
        int attempt;
        int error_code = 8;
        char detail[160];
        char message[512];

        idx = (int)InterlockedIncrement(&pool->next_job) - 1;
        if (idx >= pool->job_count)
            break;
        job = &pool->jobs[idx];

        InterlockedExchange(&job->state, JOB_CHECKING);
        pool_report(pool, 1);
        if (file_already_matches(job, job->dest)) {
            DeleteFileW(job->partial);
            InterlockedExchange(&job->state, JOB_DONE);
            pool_report(pool, 1);
            continue;
        }
        /* Reuse only complete, hash-verified downloads from an earlier run.
           Always verify cached bytes, even when fresh-download hashing is off. */
        if (file_already_matches(job, job->partial)) {
            InterlockedExchange(&job->state, JOB_DONE);
            pool_report(pool, 1);
            continue;
        }

        ctx.pool = pool;
        ctx.index = idx;
        for (attempt = 1; attempt <= DOWNLOAD_ATTEMPTS; attempt++) {
            InterlockedExchange(&job->attempt, attempt);
            InterlockedExchange(&job->state, JOB_DOWNLOADING);
            InterlockedExchange64(&job->received, 0);
            InterlockedExchange64(&job->total, 0);
            pool_report(pool, 1);
            if (attempt > 1)
                Sleep(1000 * (attempt - 1));
            rc = download_url(pool->session, job->url, job->partial,
                pool->verify && job->sha[0], actual, detail, job_on_chunk, &ctx);
            error_code = rc < 0 ? 9 : 8;
            if (rc > 0 && GetFileAttributesW(job->partial) == INVALID_FILE_ATTRIBUTES) {
                strcpy_s(detail, sizeof(detail), "Download missing after write");
                rc = 0;
            }
            if (rc > 0 && job->has_size &&
                (unsigned long long)InterlockedCompareExchange64(&job->received, 0, 0) != job->size) {
                strcpy_s(detail, sizeof(detail), "Downloaded size does not match manifest");
                rc = 0;
            }
            if (rc > 0 && pool->verify && job->sha[0] && _stricmp(actual, job->sha) != 0) {
                strcpy_s(detail, sizeof(detail), "SHA256 mismatch");
                error_code = 9;
                rc = 0;
            }
            if (rc > 0)
                break;
            DeleteFileW(job->partial);
        }
        if (attempt > DOWNLOAD_ATTEMPTS) {
            _snprintf_s(message, sizeof(message), _TRUNCATE,
                "Download failed: %s (%s; %d attempts). Completed downloads saved; press Retry.",
                job->path, detail, DOWNLOAD_ATTEMPTS);
            pool_set_error(pool, error_code, message);
            InterlockedExchange(&job->state, JOB_FAILED);
        } else {
            InterlockedExchange(&job->state, JOB_DONE);
        }
        pool_report(pool, 1);
    }
    return 0;
}

static int relaunch_apply(const wchar_t *exe_path, BOOL verify, PROCESS_INFORMATION *process)
{
    wchar_t command[MAX_PATH * 2];
    wchar_t cwd[MAX_PATH];
    wchar_t *slash;
    STARTUPINFOW startup;

    memset(&startup, 0, sizeof(startup));
    startup.cb = sizeof(startup);
    memset(process, 0, sizeof(*process));
    if (_snwprintf_s(command, sizeof(command) / sizeof(command[0]), _TRUNCATE,
            L"\"%s\" --apply%s", exe_path, verify ? L"" : L" --skip-checksums") < 0)
        return 0;
    wcscpy_s(cwd, MAX_PATH, exe_path);
    slash = wcsrchr(cwd, L'\\');
    if (!slash)
        return 0;
    *slash = L'\0';
    if (!CreateProcessW(exe_path, command, NULL, NULL, FALSE, 0, NULL, cwd, &startup, process))
        return 0;
    return 1;
}

/* Download jobs, then rename every .partial into place. Sets *replaced_self when the running exe was swapped. */
static int apply_download_install(HINTERNET session, file_job *jobs, int job_n, BOOL verify,
    const wchar_t *status_path, const wchar_t *exe_path, int *replaced_self,
    double install_progress)
{
    download_pool pool;
    HANDLE threads[DOWNLOAD_WORKERS];
    int worker_count;
    int started = 0;
    int i;

    if (replaced_self)
        *replaced_self = 0;
    if (job_n <= 0)
        return 0;

    memset(&pool, 0, sizeof(pool));
    pool.session = session;
    pool.jobs = jobs;
    pool.job_count = job_n;
    pool.verify = verify;
    pool.status_path = status_path;
    InitializeCriticalSection(&pool.lock);

    worker_count = job_n < DOWNLOAD_WORKERS ? job_n : DOWNLOAD_WORKERS;
    for (i = 0; i < worker_count; i++) {
        threads[i] = CreateThread(NULL, 0, download_worker, &pool, 0, NULL);
        if (!threads[i])
            break;
        started++;
    }
    if (started == 0)
        download_worker(&pool);
    for (i = 0; i < started; i++) {
        WaitForSingleObject(threads[i], INFINITE);
        CloseHandle(threads[i]);
    }
    if (pool.failed) {
        status_write(status_path, "error", 0.0, pool.error_msg, NULL);
        DeleteCriticalSection(&pool.lock);
        return pool.error_code ? pool.error_code : 8;
    }

    status_write(status_path, "apply", install_progress, "Installing...", NULL);
    for (i = 0; i < job_n; i++) {
        if (GetFileAttributesW(jobs[i].partial) == INVALID_FILE_ATTRIBUTES)
            continue;
        if (!updater_replace_file(jobs[i].partial, jobs[i].dest, exe_path)) {
            char msg[200];
            _snprintf_s(msg, sizeof(msg), _TRUNCATE,
                "Couldn't replace %s (is the game running?)", jobs[i].path);
            status_write(status_path, "error", 0.0, msg, NULL);
            DeleteCriticalSection(&pool.lock);
            return 10;
        }
        if (replaced_self && _wcsicmp(jobs[i].dest, exe_path) == 0)
            *replaced_self = 1;
    }
    DeleteCriticalSection(&pool.lock);
    return 0;
}

int updater_run_apply(BOOL verify_checksums)
{
    wchar_t exe_path[MAX_PATH];
    wchar_t root[MAX_PATH];
    wchar_t config_path[MAX_PATH];
    wchar_t status_path[MAX_PATH];
    wchar_t version_path[MAX_PATH];
    wchar_t temp_file[MAX_PATH];
    wchar_t temp_dir[MAX_PATH];
    wchar_t game_dir[MAX_PATH];
    wchar_t *slash;
    char *config_utf8 = NULL;
    char *manifest = NULL;
    char manifest_url[1024];
    char version[128];
    char done_msg[200];
    char download_error[160];
    HINTERNET session = NULL;
    file_job *jobs = NULL;
    int file_count;
    int job_n = 0;
    int launcher_n = 0;
    int i;

    if (!GetModuleFileNameW(NULL, exe_path, MAX_PATH))
        return 1;
    wcscpy_s(root, MAX_PATH, exe_path);
    slash = wcsrchr(root, L'\\');
    if (!slash)
        return 1;
    *slash = L'\0';

    _snwprintf_s(config_path, MAX_PATH, _TRUNCATE, L"%s\\app\\config.json", root);
    _snwprintf_s(status_path, MAX_PATH, _TRUNCATE, L"%s\\apply-status.json", root);
    _snwprintf_s(game_dir, MAX_PATH, _TRUNCATE, L"%s\\game", root);
    _snwprintf_s(version_path, MAX_PATH, _TRUNCATE, L"%s\\game\\version.txt", root);

    status_write(status_path, "download", 0.0, "Reading config...", NULL);

    if (!read_file_utf8(config_path, &config_utf8)) {
        status_write(status_path, "error", 0.0, "Missing app/config.json", NULL);
        return 2;
    }
    if (!json_string_after_key(config_utf8, "manifestURL", manifest_url, sizeof(manifest_url))) {
        status_write(status_path, "error", 0.0, "config.json missing manifestURL", NULL);
        free(config_utf8);
        return 4;
    }
    free(config_utf8);

    session = open_session();
    if (!session) {
        status_write(status_path, "error", 0.0, "Couldn't open download session", NULL);
        return 5;
    }

    GetTempPathW(MAX_PATH, temp_dir);
    GetTempFileNameW(temp_dir, L"man", 0, temp_file);
    status_write(status_path, "download", 0.0, "Fetching manifest...", NULL);
    if (download_url(session, manifest_url, temp_file, 0, NULL, download_error, NULL, NULL) <= 0) {
        _snprintf_s(done_msg, sizeof(done_msg), _TRUNCATE, "Couldn't fetch manifest: %s", download_error);
        status_write(status_path, "error", 0.0, done_msg, NULL);
        DeleteFileW(temp_file);
        return apply_finish(session, NULL, NULL, NULL, 0, 5);
    }
    if (!read_file_utf8(temp_file, &manifest)) {
        DeleteFileW(temp_file);
        status_write(status_path, "error", 0.0, "Couldn't read manifest", NULL);
        return apply_finish(session, NULL, NULL, NULL, 0, 5);
    }
    DeleteFileW(temp_file);
    status_write(status_path, "apply", 0.0, "Reading manifest...", NULL);

    if (!json_string_after_key(manifest, "version", version, sizeof(version))) {
        status_write(status_path, "error", 0.0, "Manifest missing version", NULL);
        return apply_finish(session, manifest, NULL, NULL, 0, 6);
    }
    CreateDirectoryW(game_dir, NULL);

    /* Count file entries in the manifest files array. */
    {
        const char *fp = strstr(manifest, "\"files\"");
        int depth = 0;
        file_count = 0;
        if (fp) {
            fp = strchr(fp + 7, '[');
            if (fp) {
                fp++;
                while (*fp) {
                    if (*fp == '{') depth++;
                    else if (*fp == '}') { depth--; if (depth == 0) file_count++; }
                    else if (*fp == ']' && depth == 0) break;
                    fp++;
                }
            }
        }
    }

    if (file_count == 0) {
        status_write(status_path, "error", 0.0, "Manifest has no files", NULL);
        return apply_finish(session, manifest, NULL, NULL, 0, 6);
    }

    jobs = (file_job *)calloc((size_t)file_count, sizeof(file_job));
    if (!jobs) {
        status_write(status_path, "error", 0.0, "Out of memory", NULL);
        return apply_finish(session, manifest, NULL, NULL, 0, 6);
    }

    /* Build the file list, then download changed files on a shared session. */
    {
        const char *fp = strstr(manifest, "\"files\"");
        int entry_idx = 0;
        int depth;

        if (fp) fp = strchr(fp + 7, '[');
        if (fp) fp++;

        while (fp && *fp && entry_idx < file_count && job_n < file_count) {
            while (*fp && *fp != '{') fp++;
            if (!*fp) break;

            {
                const char *obj_start = fp;
                char obj_buf[4096];
                file_job *job;
                char file_path[260];
                int obj_len;
                depth = 0;
                while (*fp) {
                    if (*fp == '{') depth++;
                    else if (*fp == '}') { depth--; if (depth == 0) break; }
                    fp++;
                }
                if (!*fp) break;
                fp++;
                obj_len = (int)(fp - obj_start);
                entry_idx++;
                if (obj_len >= (int)sizeof(obj_buf))
                    continue;
                memcpy(obj_buf, obj_start, obj_len);
                obj_buf[obj_len] = '\0';

                job = &jobs[job_n];
                if (!json_string_after_key(obj_buf, "path", file_path, sizeof(file_path)) ||
                    !json_string_after_key(obj_buf, "url", job->url, sizeof(job->url)))
                    continue;
                if (!json_string_after_key(obj_buf, "sha256", job->sha, sizeof(job->sha)))
                    job->sha[0] = '\0';
                job->has_size = json_u64_after_key(obj_buf, "size", &job->size);

                if (!updater_validate_file_path(file_path, sizeof(file_path))) {
                    char msg[200];
                    _snprintf_s(msg, sizeof(msg), _TRUNCATE,
                        "Invalid file path in manifest: %s", file_path);
                    status_write(status_path, "error", 0.0, msg, NULL);
                    return apply_finish(session, manifest, jobs, NULL, 0, 7);
                }
                strcpy_s(job->path, sizeof(job->path), file_path);
                job->is_launcher = (_strnicmp(job->path, "launcher\\", 9) == 0);

                {
                    wchar_t file_path_w[MAX_PATH];
                    if (!MultiByteToWideChar(CP_UTF8, 0, file_path, -1, file_path_w, MAX_PATH)) {
                        status_write(status_path, "error", 0.0, "Bad file path encoding", NULL);
                        return apply_finish(session, manifest, jobs, NULL, 0, 7);
                    }
                    if (!updater_resolve_dest(root, game_dir, file_path_w, job->dest, MAX_PATH)) {
                        status_write(status_path, "error", 0.0, "Invalid launcher path in manifest", NULL);
                        return apply_finish(session, manifest, jobs, NULL, 0, 7);
                    }
                    _snwprintf_s(job->partial, MAX_PATH, _TRUNCATE, L"%s.partial", job->dest);
                }
                ensure_parent_dirs(job->dest);
                job_n++;
            }
        }
    }

    for (i = 0; i < job_n; i++) {
        file_job tmp;
        if (!jobs[i].is_launcher)
            continue;
        tmp = jobs[launcher_n];
        jobs[launcher_n] = jobs[i];
        jobs[i] = tmp;
        launcher_n++;
    }

    if (launcher_n > 0) {
        int replaced_self = 0;
        int rc = apply_download_install(session, jobs, launcher_n, verify_checksums,
            status_path, exe_path, &replaced_self, 0.0);
        if (rc != 0)
            return apply_finish(session, manifest, jobs, NULL, 0, rc);
        if (replaced_self) {
            PROCESS_INFORMATION child;
            DWORD child_code = 1;
            status_write(status_path, "apply", 0.0, "Restarting updater...", NULL);
            WinHttpCloseHandle(session);
            session = NULL;
            if (!relaunch_apply(exe_path, verify_checksums, &child)) {
                status_write(status_path, "error", 0.0, "Couldn't restart the updater", NULL);
                return apply_finish(NULL, manifest, jobs, NULL, 0, 11);
            }
            WaitForSingleObject(child.hProcess, INFINITE);
            if (!GetExitCodeProcess(child.hProcess, &child_code))
                child_code = 1;
            CloseHandle(child.hThread);
            CloseHandle(child.hProcess);
            return apply_finish(NULL, manifest, jobs, NULL, 0, (int)child_code);
        }
    }

    if (job_n > launcher_n) {
        int rc = apply_download_install(session, jobs + launcher_n, job_n - launcher_n,
            verify_checksums, status_path, exe_path, NULL, 0.95);
        if (rc != 0)
            return apply_finish(session, manifest, jobs, NULL, 0, rc);
    }

    /* Write version.txt last — if we get here, all files are updated. */
    {
        HANDLE vf = CreateFileW(version_path, GENERIC_WRITE, 0, NULL, CREATE_ALWAYS,
            FILE_ATTRIBUTE_NORMAL, NULL);
        if (vf != INVALID_HANDLE_VALUE) {
            DWORD written = 0;
            WriteFile(vf, version, (DWORD)strlen(version), &written, NULL);
            CloseHandle(vf);
        }
    }

    _snprintf_s(done_msg, sizeof(done_msg), _TRUNCATE, "Updated to %s", version);
    status_write(status_path, "done", 1.0, done_msg, version);
    return apply_finish(session, manifest, jobs, NULL, 0, 0);
}
