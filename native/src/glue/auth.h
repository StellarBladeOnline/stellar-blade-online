// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// The SBO login's Windows side, for glue/steam.cpp's worker (online/auth/ holds its logic). Each job's requests go
// through WinHTTP on a thread of its own, to online/auth/login.h's kEndpoint only: HTTPS to
// auth.stellarbladeonline.com, or plain HTTP to 127.0.0.1:8787 in the owner's test build. They never follow a redirect
// and read for login.h's kJobMs at most. CNG (bcrypt) checks the ES256 signature of a proof and makes the file check's
// SHA-256 hashes (online/auth/integrity.h): the DLL and the Lua files once per Lua load, the pak ranges and the nonce
// in the job. Windows only. Nothing here writes a file or a log line: the Web API ticket, the API token and the proof
// stay in memory.
// Every Windows fact is from xwin's SDK 10.0.26100 headers: sdk/include/shared/bcrypt.h and sdk/include/um/winhttp.h.
#pragma once

#include <windows.h>
#include <bcrypt.h>
#include <winhttp.h>
#pragma comment(lib, "winhttp.lib") // WinHttp*, for a build that does not link it already.
#pragma comment(lib, "bcrypt.lib")  // BCrypt*, the same.

#include <array>
#include <atomic>
#include <cstdint>
#include <string>
#include <string_view>

#include "online/auth/integrity.h" // Challenge, Gate, Hashes, kChallengePath, kFileList, the streams, login_body
#include "online/auth/json.h"      // kMaxJson
#include "online/auth/login.h"     // kEndpoint, kLoginPath, kJwksPath, kRedirectPolicy, kJobMs, request_headers
#include "online/auth/ticket.h"    // hex

#ifndef SBO_VERSION
#define SBO_VERSION "dev"
#endif

namespace sbo::net {

// One HTTPS answer. status 0: no answer (no connection, a timeout, a fault or a body over kMaxJson).
struct Http {
  int status = 0;
  std::string body;
};

// sbo::auth::Verify on CNG: the ES256 signature (64 bytes, R then S) of input under a P-256 BCRYPT_ECCPUBLIC_BLOB.
// True only when BCryptVerifySignature returns 0 (STATUS_SUCCESS). The two providers open once; the key each call.
inline bool es256_verify(const std::array<uint8_t, 72> &blob, std::string_view input, std::string_view signature) {
  const auto open = [](LPCWSTR id) {
    BCRYPT_ALG_HANDLE alg = nullptr;
    return BCryptOpenAlgorithmProvider(&alg, id, nullptr, 0) == 0 ? alg : nullptr;
  };
  static const BCRYPT_ALG_HANDLE ecdsa = open(BCRYPT_ECDSA_P256_ALGORITHM), // L"ECDSA_P256"
      sha256 = open(BCRYPT_SHA256_ALGORITHM);                              // L"SHA256"
  if (!ecdsa || !sha256 || signature.size() != 64 || input.size() > sbo::auth::kMaxJson)
    return false;
  uint8_t hash[32];
  if (BCryptHash(sha256, nullptr, 0, reinterpret_cast<PUCHAR>(const_cast<char *>(input.data())),
                 static_cast<ULONG>(input.size()), hash, sizeof hash) != 0)
    return false;
  BCRYPT_KEY_HANDLE key = nullptr;
  // BCRYPT_ECCPUBLIC_BLOB: L"ECCPUBLICBLOB", whose header holds BCRYPT_ECDSA_PUBLIC_P256_MAGIC 0x31534345.
  if (BCryptImportKeyPair(ecdsa, nullptr, BCRYPT_ECCPUBLIC_BLOB, &key, const_cast<PUCHAR>(blob.data()),
                          static_cast<ULONG>(blob.size()), 0) != 0)
    return false;
  const NTSTATUS status =
      BCryptVerifySignature(key, nullptr, hash, sizeof hash,
                            reinterpret_cast<PUCHAR>(const_cast<char *>(signature.data())), 64, 0);
  BCryptDestroyKey(key);
  return status == 0;
}

// CNG's SHA-256 provider, opened once; nullptr when it cannot open.
inline BCRYPT_ALG_HANDLE sha256_provider() {
  static const BCRYPT_ALG_HANDLE alg = [] {
    BCRYPT_ALG_HANDLE a = nullptr;
    return BCryptOpenAlgorithmProvider(&a, BCRYPT_SHA256_ALGORITHM, nullptr, 0) == 0 ? a : nullptr;
  }();
  return alg;
}

// The file check's hash states made at a Lua load: SHA-256 over the DLL's bytes and over the Lua stream of the files
// sbo-files.txt names, the nonce not added yet. nullptr: that state could not be made. files, missing and bytes say
// what the Lua stream read, for the log; listed: sbo-files.txt was read.
struct Prepared {
  BCRYPT_HASH_HANDLE dll = nullptr, lua = nullptr;
  size_t files = 0, missing = 0;
  uint64_t bytes = 0;
  bool listed = false;
};

// One login's HTTPS work. phase 0 idle, 1 running (the thread owns the strings), 2 done (the worker takes them).
// ticket_hex empty: the JWKS only. With a ticket the worker also sets gate, game_root (the game folder with its
// trailing separator, where the challenge's paths start) and dll and lua: duplicates of Prepared's states the job owns
// and destroys. note: what the file check did, for the worker's log line.
struct Job {
  std::string ticket_hex;
  sbo::auth::Gate gate;
  std::wstring game_root;
  BCRYPT_HASH_HANDLE dll = nullptr, lua = nullptr;
  Http jwks, login;
  std::string note;
  std::atomic<int> phase{0};
};

namespace auth_detail {

inline bool add(BCRYPT_HASH_HANDLE h, std::string_view bytes) {
  return BCryptHashData(h, reinterpret_cast<PUCHAR>(const_cast<char *>(bytes.data())), ULONG(bytes.size()), 0) == 0;
}
// A copy of a hash state, nullptr for none.
inline BCRYPT_HASH_HANDLE duplicate(BCRYPT_HASH_HANDLE h) {
  BCRYPT_HASH_HANDLE copy = nullptr;
  return h && BCryptDuplicateHash(h, &copy, nullptr, 0, 0) == 0 ? copy : nullptr;
}
// h with the nonce added, finished and destroyed: lower-case hex, "" when h is nullptr or a call failed.
inline std::string finish(BCRYPT_HASH_HANDLE h, std::string_view nonce) {
  if (!h)
    return std::string();
  uint8_t digest[32];
  const bool ok = add(h, nonce) && BCryptFinishHash(h, digest, sizeof digest, 0) == 0;
  BCryptDestroyHash(h);
  return ok ? sbo::auth::hex(digest, sizeof digest) : std::string();
}

// A UTF-8 path relative to base, '/' turned into '\'.
inline std::wstring under(const std::wstring &base, const std::string &rel) {
  std::wstring w(MultiByteToWideChar(CP_UTF8, 0, rel.data(), int(rel.size()), nullptr, 0), L'\0');
  MultiByteToWideChar(CP_UTF8, 0, rel.data(), int(rel.size()), w.data(), int(w.size()));
  for (wchar_t &c : w)
    if (c == L'/')
      c = L'\\';
  return base + w;
}
// A whole file (range false), or a challenge's range of it from offset (integrity.h's range_count() bytes). False when
// the file cannot be opened or read, or holds more than kMaxRead bytes.
constexpr uint64_t kMaxRead = 256ull << 20;
inline bool read(const std::wstring &path, uint64_t offset, bool range, std::string &out) {
  out.clear();
  HANDLE f = CreateFileW(path.c_str(), GENERIC_READ, FILE_SHARE_READ | FILE_SHARE_WRITE | FILE_SHARE_DELETE, nullptr,
                         OPEN_EXISTING, FILE_ATTRIBUTE_NORMAL, nullptr);
  if (f == INVALID_HANDLE_VALUE)
    return false;
  LARGE_INTEGER size{}, at{};
  at.QuadPart = LONGLONG(offset);
  bool ok = GetFileSizeEx(f, &size) && SetFilePointerEx(f, at, nullptr, FILE_BEGIN);
  const uint64_t total = ok ? uint64_t(size.QuadPart) : 0;
  const uint64_t want = range ? sbo::auth::range_count(total, offset) : total > offset ? total - offset : 0;
  ok = ok && want <= kMaxRead;
  if (ok)
    out.resize(size_t(want));
  for (size_t done = 0; ok && done < out.size();) {
    DWORD got = 0;
    ok = ReadFile(f, out.data() + done, DWORD(std::min<size_t>(out.size() - done, 1u << 20)), &got, nullptr) && got;
    done += got;
  }
  CloseHandle(f);
  if (!ok)
    out.clear();
  return ok;
}

} // namespace auth_detail

// A state destroyed and set to nullptr.
inline void hash_free(BCRYPT_HASH_HANDLE &h) {
  if (h)
    BCryptDestroyHash(h);
  h = nullptr;
}

// The DLL's and the Lua files' hash states, made at each sign-in on the worker (the files are read again each time, so
// a Lua file changed on disk after the game started still shows). folder: the mod folder with its trailing separator,
// where sbo-files.txt and Scripts\ are. dll_path: the loaded DLL's file. A state that cannot be made stays nullptr.
// shortcut: the reads (about 8 MB of DLL and 11 MB of Lua, cached after UE4SS read them) run on the worker, a pause of
// tens of ms at each sign-in and renewal; move them to a thread of their own if a Coop session ever stutters then.
inline Prepared hash_prepare(const std::wstring &folder, const std::wstring &dll_path) {
  Prepared p;
  const BCRYPT_ALG_HANDLE alg = sha256_provider();
  std::string bytes;
  if (alg && BCryptCreateHash(alg, &p.dll, nullptr, 0, nullptr, 0, 0) == 0 &&
      !(auth_detail::read(dll_path, 0, false, bytes) && auth_detail::add(p.dll, bytes)))
    hash_free(p.dll);
  if (!alg || BCryptCreateHash(alg, &p.lua, nullptr, 0, nullptr, 0, 0) != 0) {
    p.lua = nullptr;
    return p;
  }
  std::string list;
  p.listed = auth_detail::read(auth_detail::under(folder, sbo::auth::kFileList), 0, false, list);
  bool ok = true;
  sbo::auth::lua_stream(
      sbo::auth::listed_lua(list),
      [&](const std::string &rel, std::string &out) {
        const bool got = auth_detail::read(auth_detail::under(folder, rel), 0, false, out);
        got ? (++p.files, p.bytes += out.size()) : ++p.missing;
        return got;
      },
      [&](std::string_view piece) { ok = ok && auth_detail::add(p.lua, piece); });
  if (!ok)
    hash_free(p.lua);
  return p;
}
inline void hash_free(Prepared &p) {
  hash_free(p.dll);
  hash_free(p.lua);
}

// The three answers to a challenge, on the job's thread: copies of the job's DLL and Lua states with the nonce, then
// the ranges read under the game folder. All empty when a state is missing.
inline sbo::auth::Hashes hash_finish(const Job &job, const sbo::auth::Challenge &c) {
  sbo::auth::Hashes h;
  const std::string nonce = sbo::auth::nonce_bytes(c.nonce_hex);
  BCRYPT_HASH_HANDLE paks = nullptr;
  const BCRYPT_ALG_HANDLE alg = sha256_provider();
  if (!job.dll || !job.lua || nonce.empty() || !alg || BCryptCreateHash(alg, &paks, nullptr, 0, nullptr, 0, 0) != 0)
    return h;
  bool ok = true;
  sbo::auth::pak_stream(
      c,
      [&](const std::string &rel, uint64_t offset, std::string &out) {
        return auth_detail::read(auth_detail::under(job.game_root, rel), offset, true, out);
      },
      [&](std::string_view piece) { ok = ok && auth_detail::add(paks, piece); });
  h.paks = ok ? auth_detail::finish(paks, nonce) : (hash_free(paks), std::string());
  h.dll = auth_detail::finish(auth_detail::duplicate(job.dll), nonce);
  h.lua = auth_detail::finish(auth_detail::duplicate(job.lua), nonce);
  if (h.dll.empty() || h.lua.empty() || h.paks.empty())
    h = sbo::auth::Hashes();
  return h;
}

namespace auth_detail {

static_assert(sbo::auth::kRedirectPolicy == WINHTTP_OPTION_REDIRECT_POLICY_NEVER, "a job never follows a redirect");

inline std::wstring wide(const char *ascii) {
  return std::wstring(ascii, ascii + std::char_traits<char>::length(ascii));
}

// One request on connection: GET without a body, POST with a JSON body. Its body is read until end_ms (GetTickCount64
// time) at most: a read that starts later ends it with no answer. more: further header lines, each ending in CRLF (the
// realm join's Authorization, glue/realm.h).
inline Http request(HINTERNET connection, const wchar_t *verb, const char *path, const std::string &body,
                    uint64_t end_ms, const std::string &more = std::string()) {
  Http out;
  // WINHTTP_FLAG_SECURE 0x00800000: TLS, 0 plain HTTP; WINHTTP_NO_REFERER and WINHTTP_DEFAULT_ACCEPT_TYPES are NULL.
  HINTERNET r = WinHttpOpenRequest(connection, verb, wide(path).c_str(), nullptr, WINHTTP_NO_REFERER,
                                   WINHTTP_DEFAULT_ACCEPT_TYPES, sbo::auth::kEndpoint.tls ? WINHTTP_FLAG_SECURE : 0);
  if (!r)
    return out;
  // A headers length of -1: the text ends at its NUL.
  const std::string extra = sbo::auth::request_headers(sbo::auth::kEndpoint, !body.empty()) + more;
  const std::wstring headers = wide(extra.c_str());
  DWORD status = 0, size = sizeof status;
  bool ok = WinHttpSendRequest(r, extra.empty() ? WINHTTP_NO_ADDITIONAL_HEADERS : headers.c_str(),
                               extra.empty() ? 0 : DWORD(-1),
                               body.empty() ? WINHTTP_NO_REQUEST_DATA : const_cast<char *>(body.data()),
                               DWORD(body.size()), DWORD(body.size()), 0) &&
            WinHttpReceiveResponse(r, nullptr) &&
            // WINHTTP_QUERY_STATUS_CODE 19 with WINHTTP_QUERY_FLAG_NUMBER 0x20000000: the status as a DWORD.
            WinHttpQueryHeaders(r, WINHTTP_QUERY_STATUS_CODE | WINHTTP_QUERY_FLAG_NUMBER, WINHTTP_HEADER_NAME_BY_INDEX,
                                &status, &size, WINHTTP_NO_HEADER_INDEX);
  std::string text;
  while (ok) {
    if (GetTickCount64() >= end_ms) {
      ok = false; // Past the job's kJobMs counts as no answer.
      break;
    }
    DWORD n = 0;
    ok = WinHttpQueryDataAvailable(r, &n);
    if (!ok || !n) // n 0: the body ended.
      break;
    if (text.size() + n > sbo::auth::kMaxJson) {
      ok = false; // Over 64 KiB counts as no answer.
      break;
    }
    const size_t at = text.size();
    text.resize(at + n);
    DWORD got = 0;
    ok = WinHttpReadData(r, text.data() + at, n, &got);
    text.resize(at + got);
    if (!got)
      break;
  }
  WinHttpCloseHandle(r);
  if (ok)
    out.status = static_cast<int>(status), out.body = std::move(text);
  return out;
}

// The challenge, the three hashes, then POST kLoginPath with the gate's fields and the answer. A server with no
// challenge route (404) or a hash state that is missing sends the login without the check (the server then sees no
// nonce). Any other failed challenge (no answer, 429, 5xx, a body that is no challenge) posts no login: the job ends
// with no answer, so the retry wait applies (integrity.h's challenge_step). A 403 challenge_expired asks one new
// challenge and posts the login again.
inline void sign_in(HINTERNET connection, Job &job, uint64_t end_ms) {
  for (int round = 0; round < 2 && GetTickCount64() < end_ms; ++round) {
    const Http c = request(connection, L"POST", sbo::auth::kChallengePath, sbo::auth::challenge_body(job.gate), end_ms);
    sbo::auth::Challenge challenge;
    sbo::auth::Hashes hashes;
    std::string nonce;
    const sbo::auth::ChallengeStep step =
        sbo::auth::challenge_step(c.status, sbo::auth::parse_challenge(c.status, c.body, challenge));
    const std::string why = c.status ? "http " + std::to_string(c.status) : std::string("no answer");
    if (step == sbo::auth::ChallengeStep::stop) {
      job.note = "no challenge (" + why + "), no login posted";
      job.login = Http{}; // No answer (a 403 challenge_expired of round 1 goes too).
      return;
    }
    if (step == sbo::auth::ChallengeStep::plain)
      job.note = "no challenge (" + why + ")";
    else if (hashes = hash_finish(job, challenge); hashes.dll.empty())
      job.note = "no hashes (a file of SBO could not be read)";
    else
      nonce = challenge.nonce_hex, job.note = std::to_string(challenge.ranges.size()) + " pak ranges";
    if (GetTickCount64() >= end_ms)
      return;
    job.login = request(connection, L"POST", sbo::auth::kLoginPath,
                        sbo::auth::login_body(job.ticket_hex, job.gate, nonce, hashes), end_ms);
    if (sbo::auth::parse_answer(job.login.status, job.login.body).outcome != sbo::auth::Outcome::retry)
      return;
    job.note += ", challenge expired";
  }
}

// GET kJwksPath, then the sign-in when there is a ticket, on one connection to kEndpoint's host and port. No read
// of a body starts once kJobMs has passed, so the last one ends within the 15 s receive timeout. WinHTTP's own wait
// for the headers comes on top. The POST starts only before kJobMs.
inline void work(Job &job) {
  using sbo::auth::kEndpoint;
  const uint64_t end_ms = GetTickCount64() + sbo::auth::kJobMs;
  // WINHTTP_ACCESS_TYPE_AUTOMATIC_PROXY 4: Windows' proxy settings; WINHTTP_ACCESS_TYPE_NO_PROXY 1: a direct
  // connection. WINHTTP_NO_PROXY_NAME and _BYPASS are NULL.
  HINTERNET session = WinHttpOpen(L"SBO/" SBO_VERSION,
                                  kEndpoint.system_proxy ? WINHTTP_ACCESS_TYPE_AUTOMATIC_PROXY
                                                         : WINHTTP_ACCESS_TYPE_NO_PROXY,
                                  WINHTTP_NO_PROXY_NAME, WINHTTP_NO_PROXY_BYPASS, 0);
  if (!session)
    return;
  // WINHTTP_OPTION_REDIRECT_POLICY 88 set on the session holds for its requests: never follow a redirect. When it
  // cannot be set, no request starts. Resolve, connect, send and receive timeouts in ms; the port is an INTERNET_PORT
  // (WORD).
  DWORD redirects = sbo::auth::kRedirectPolicy;
  HINTERNET connection =
      WinHttpSetOption(session, WINHTTP_OPTION_REDIRECT_POLICY, &redirects, sizeof redirects) &&
              WinHttpSetTimeouts(session, 10000, 10000, 10000, 15000)
          ? WinHttpConnect(session, wide(kEndpoint.host).c_str(), kEndpoint.port, 0)
          : nullptr;
  if (connection) {
    job.jwks = request(connection, L"GET", sbo::auth::kJwksPath, std::string(), end_ms);
    if (!job.ticket_hex.empty())
      sign_in(connection, job, end_ms);
    WinHttpCloseHandle(connection);
  }
  WinHttpCloseHandle(session);
}

// Access violations are SEH, which catch(...) never sees under /EHsc: a fault inside WinHTTP ends the job with no
// answer instead of taking the game down. No C++ object lives in this function, as in glue/steam.cpp's guarded().
inline void guarded_work(Job *job) {
  __try {
    work(*job);
  } __except (EXCEPTION_EXECUTE_HANDLER) {
    job->jwks.status = 0;
    job->login.status = 0;
  }
  hash_free(job->dll); // The job's copies of the Lua load's states.
  hash_free(job->lua);
}

inline DWORD WINAPI thread(void *param) {
  Job *job = static_cast<Job *>(param);
  guarded_work(job);
  job->phase.store(2, std::memory_order_release);
  return 0;
}

} // namespace auth_detail

// Runs job on a new thread: phase 1 now, 2 once both answers are in. False when no thread could start (phase 0).
// job must outlive the thread (glue/steam.cpp's are globals).
inline bool start(Job &job) {
  job.jwks = Http{};
  job.login = Http{};
  job.phase.store(1, std::memory_order_relaxed);
  HANDLE t = CreateThread(nullptr, 0, auth_detail::thread, &job, 0, nullptr);
  if (!t) {
    job.phase.store(0, std::memory_order_relaxed);
    return false;
  }
  CloseHandle(t);
  return true;
}

} // namespace sbo::net
