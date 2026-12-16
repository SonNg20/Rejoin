#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
================================================================================
  SONNG REJOIN v4.9 - Ultra-Lightweight Multi-Account Roblox Auto-Rejoin
  Platform   : Android / Redfinger Cloud Phone (Termux + Root)
  Default    : Pet Simulator 99 (Place ID: 8737899170)
  Telemetry  : 100% Local File Bridge Only (Zero External Server Uploads)
================================================================================
"""

import os
import re
import sys
import time
import json
import glob
import shutil
import signal
import random
import sqlite3
import zipfile
import threading
import subprocess
import traceback
import urllib.error
import urllib.request

try:
    import ssl as _ssl_mod
    HAS_WORKING_SSL = True
except Exception:
    _ssl_mod = None
    HAS_WORKING_SSL = False

try:
    import termios
except Exception:
    termios = None

# ==============================================================================
# CONSTANTS & DEFAULT CONFIGURATION (PET SIMULATOR 99 PRE-SET)
# ==============================================================================
APP_TITLE = "SONNG"
PS99_PLACE_ID = "8737899170"
PS99_UNIVERSE_ID = 3317771874

GITHUB_LUA_BASE_DEFAULT = "https://raw.githubusercontent.com/SonNg20/Rejoin/refs/heads/main"
GITHUB_LUA_FILES = (
    "sonng_tabname.lua",
    "sonng_headless_ram.lua",
    "sonng_console_bridge.lua",
)
HEADLESS_LUA_FILE = "sonng_headless_ram.lua"
LEGACY_ONECLICK_LUA_FILES = (
    "oneclick_tabname.lua",
    "oneclick_headless_ram.lua",
    "oneclick_console_bridge.lua",
)

BASE_DIR = "/storage/emulated/0/Download/sonng_rejoin"
if not os.path.exists("/storage/emulated/0/Download"):
    BASE_DIR = os.path.expanduser("~/sonng_rejoin")

LUA_CACHE_DIR = os.path.join(BASE_DIR, "lua_cache")
CONFIG_PATH = os.path.join(BASE_DIR, "config.json")
PACKAGES_PATH = os.path.join(BASE_DIR, "packages.json")
COOKIES_POOL_PATH = "/storage/emulated/0/Download/cookies.txt"
CUSTOM_POOL_PATH = os.path.join(BASE_DIR, "custom_accounts.txt")

DEFAULT_CONFIG = {
    "default_place_id": PS99_PLACE_ID,
    "active_launch_uri": f"roblox://placeId={PS99_PLACE_ID}",
    "active_label": f"Pet Sim 99 ({PS99_PLACE_ID})",
    "low_pop_server": False,
    "low_pop_cache_sec": 20,
    "github_lua_base_url": GITHUB_LUA_BASE_DEFAULT,
    "github_lua_cache_sec": 300,
    "check_executor_method": "auto",
    "change_accounts": False,
    "change_accounts_custom": False,
    "change_acc_face_id": False,
    "change_acc_captcha_lock": True,
    "check_ui_time": 180,
    "boot_grace_sec": 130,
    "boot_settle_sec": 50,
    "boot_confirm_sec": 14,
    "crash_verify_sec": 3,
    "strict_joined_gate": True,
    "post_join_delay_sec": 15,
    "joined_wait_timeout_sec": 180,
    "crash_cooldown_sec": 18,
    "auto_clear_cache_on_crash": True,
    "auto_block": False,
    "hold_delta_mode": "auto",
    "stagger_delay_sec": 35,
    "loop_interval_sec": 5,
    "sync_interval_sec": 15,
    "autoexec_audit_sec": 12,
    "auto_sync_packages": True,
    "ram_pause_threshold": 90.0,
    "ram_kill_threshold": 96.0,
    "heartbeat_timeout_sec": 180,
    "auto_deploy_lua": True,
    "mask_usernames": True,
    "blocked_accounts": [],
    "used_cookies": [],
}

# ANSI Color Palette
C_RESET = "\033[0m"
C_BOLD = "\033[1m"
C_DIM = "\033[2m"
C_CYAN = "\033[96m"
C_BLUE = "\033[94m"
C_GREEN = "\033[92m"
C_YELLOW = "\033[93m"
C_RED = "\033[91m"
C_WHITE = "\033[97m"
C_PURPLE = "\033[95m"

ASCII_BANNER = f"""{C_BOLD}{C_BLUE}
  ███████╗ ██████╗ ███╗   ██╗███╗   ██╗ ██████╗
  ██╔════╝██╔═══██╗████╗  ██║████╗  ██║██╔════╝
  ███████╗██║   ██║██╔██╗ ██║██╔██╗ ██║██║  ███╗
  ╚════██║██║   ██║██║╚██╗██║██║╚██╗██║██║   ██║
  ███████║╚██████╔╝██║ ╚████║██║ ╚████║╚██████╔╝
  ╚══════╝ ╚═════╝ ╚═╝  ╚═══╝╚═╝  ╚═══╝ ╚═════╝{C_RESET}"""

# ==============================================================================
# HTTP / GITHUB LUA FETCHER & LOW-POPULATION SERVER FINDER
# ==============================================================================
_LOW_POP_CACHE = {}
_LOW_POP_CACHE_LOCK = threading.Lock()
_GITHUB_LUA_CACHE = {}
_GITHUB_LUA_CACHE_LOCK = threading.Lock()


def _http_get_text(url, timeout=12):
    headers = {
        "Accept": "application/json, text/plain, */*",
        "User-Agent": (
            "Mozilla/5.0 (Windows NT 10.0; Win64; x64) "
            "AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0.0.0 Safari/537.36"
        ),
    }
    if not HAS_WORKING_SSL:
        curl_bin = None
        for cand in ("/data/data/com.termux/files/usr/bin/curl", "/system/bin/curl", "curl"):
            if cand == "curl" or os.path.isfile(cand):
                curl_bin = cand
                break
        if not curl_bin:
            return False, "", "curl not available"
        cmd = [curl_bin, "-sS", "-k", "-m", str(timeout), "-w", "\n%{http_code}"]
        for k, v in headers.items():
            cmd.extend(["-H", f"{k}: {v}"])
        cmd.append(url)
        rc, out, err = run_cmd(cmd, timeout=timeout + 3)
        if rc != 0 or "\n" not in out:
            return False, "", err or f"curl rc={rc}"
        raw_body, code_str = out.rsplit("\n", 1)
        try:
            code = int(code_str.strip())
        except Exception:
            code = 0
        if code != 200:
            return False, "", f"HTTP {code}"
        return True, raw_body, ""

    req = urllib.request.Request(url, headers=headers, method="GET")
    try:
        with urllib.request.urlopen(req, timeout=timeout) as resp:
            if resp.getcode() != 200:
                return False, "", f"HTTP {resp.getcode()}"
            return True, resp.read().decode("utf-8", errors="ignore"), ""
    except urllib.error.HTTPError as e:
        return False, "", f"HTTP {e.code}"
    except Exception as e:
        if "ssl" in str(e).lower() or "x509" in str(e).lower():
            return _http_get_text(url, timeout=timeout)
        return False, "", str(e)


def _normalize_github_raw_base(raw_url):
    u = (raw_url or "").strip().rstrip("/")
    if not u:
        return GITHUB_LUA_BASE_DEFAULT
    m = re.match(r"^https?://github\.com/([^/]+)/([^/]+)/blob/(.+)$", u)
    if m:
        return f"https://raw.githubusercontent.com/{m.group(1)}/{m.group(2)}/{m.group(3)}"
    return u


def _read_cached_lua(fname):
    cpath = os.path.join(LUA_CACHE_DIR, fname)
    if os.path.isfile(cpath):
        try:
            with open(cpath, "r", encoding="utf-8", errors="ignore") as f:
                data = f.read()
            if data and len(data.strip()) >= 5:
                return data
        except Exception:
            pass
    return ""


def _write_cached_lua(fname, content):
    try:
        os.makedirs(LUA_CACHE_DIR, exist_ok=True)
        cpath = os.path.join(LUA_CACHE_DIR, fname)
        tmp = cpath + ".tmp"
        with open(tmp, "w", encoding="utf-8") as f:
            f.write(content)
        os.replace(tmp, cpath)
    except Exception:
        pass


def fetch_lua_scripts_from_github(cfg=None, force_download=False):
    base_url = GITHUB_LUA_BASE_DEFAULT
    ttl = max(5.0, float((cfg or {}).get("github_lua_cache_sec", 300)))
    result = {}
    errors = []
    now = time.time()

    for fname in GITHUB_LUA_FILES:
        cache_key = f"{base_url}/{fname}"
        if not force_download:
            with _GITHUB_LUA_CACHE_LOCK:
                cached = _GITHUB_LUA_CACHE.get(cache_key)
                if cached and (now - cached[0]) < ttl:
                    result[fname] = cached[1]
                    continue

        ok, body, err = _http_get_text(f"{base_url}/{fname}", timeout=12)
        if ok and body and len(body.strip()) >= 5:
            with _GITHUB_LUA_CACHE_LOCK:
                _GITHUB_LUA_CACHE[cache_key] = (now, body)
            _write_cached_lua(fname, body)
            result[fname] = body
        else:
            disk_fallback = _read_cached_lua(fname)
            if disk_fallback:
                result[fname] = disk_fallback
                errors.append(f"{fname}: {err or 'fetch failed'} (using cached copy)")
            else:
                errors.append(f"{fname}: {err or 'fetch failed'}")

    return result, errors


def find_low_pop_server(place_id, cache_sec=20.0):
    pid_str = str(place_id or PS99_PLACE_ID).strip()
    if not pid_str.isdigit():
        return "", "Invalid Place ID"

    ttl = max(5.0, float(cache_sec))
    now = time.time()
    with _LOW_POP_CACHE_LOCK:
        cached = _LOW_POP_CACHE.get(pid_str)
        if cached and (now - cached[0]) < ttl:
            return cached[1], cached[2]

    url = f"https://games.roblox.com/v1/games/{pid_str}/servers/Public?sortOrder=Asc&limit=100"
    ok, raw, err = _http_get_text(url, timeout=10)
    if not ok:
        return "", f"API error ({err})"
    try:
        data = json.loads(raw)
    except Exception as e:
        return "", f"JSON error ({e})"
    if not isinstance(data, dict):
        return "", "Invalid payload"

    rows = data.get("data") or []
    candidates = []
    for item in rows:
        if not isinstance(item, dict):
            continue
        jid = str(item.get("id") or "").strip()
        if not jid:
            continue
        playing = int(item.get("playing") or 0)
        max_p = int(item.get("maxPlayers") or 0)
        if max_p > 0 and playing >= max_p:
            continue
        candidates.append((playing, max_p, jid))

    if not candidates:
        return "", "No open server found"

    candidates.sort(key=lambda x: (x[0], -x[1]))
    top_tier = [c for c in candidates if c[0] == candidates[0][0]]
    chosen_playing, chosen_max, chosen_jid = random.choice(top_tier)
    summary = f"{chosen_jid[:8]}.. ({chosen_playing}/{chosen_max or '?'})"

    with _LOW_POP_CACHE_LOCK:
        _LOW_POP_CACHE[pid_str] = (time.time(), chosen_jid, summary)
    return chosen_jid, summary


def build_effective_launch_uri(base_uri, place_id, low_pop=False, cache_sec=20.0):
    uri = (base_uri or "").strip()
    pid = str(place_id or PS99_PLACE_ID).strip()
    if not uri:
        uri = f"roblox://placeId={pid}"

    if not low_pop:
        return uri, ""

    low_u = uri.lower()
    if "linkcode=" in low_u or "privateserverlinkcode=" in low_u or "/share" in low_u:
        return uri, "kept VIP/share link"

    m_p = re.search(r"placeId=(\d+)", uri, re.I)
    target_pid = m_p.group(1) if m_p else pid
    jid, info = find_low_pop_server(target_pid, cache_sec=cache_sec)
    if not jid:
        return uri, f"fallback placeId ({info})"

    sep = "&" if "://" in uri and "=" in uri else "?"
    if "://" in uri and "?" not in uri and "&" not in uri:
        sep = "&"
    return f"{uri}{sep}gameInstanceId={jid}", f"low-pop {info}"


# ==============================================================================
# SYSTEM MONITOR (/proc DIRECT READ -> SYSTEM-WIDE CPU & RAM %)
# ==============================================================================
class SystemMonitor:
    def __init__(self):
        self._prev_idle_ticks = None
        self._prev_sys_ticks = None
        self._last_cpu = 0.0
        self._last_ram = 0.0
        self.sys_ram_pct = 0.0

    def get_cpu_ram(self):
        try:
            with open("/proc/stat", "r") as f:
                c_line = f.readline()
            if c_line.startswith("cpu "):
                parts = [float(x) for x in c_line.split()[1:8]]
                idle_all = parts[3] + parts[4]
                non_idle = parts[0] + parts[1] + parts[2] + parts[5] + parts[6]
                sys_ticks = idle_all + non_idle
                if self._prev_idle_ticks is not None and self._prev_sys_ticks is not None:
                    d_sys = sys_ticks - self._prev_sys_ticks
                    d_idle = idle_all - self._prev_idle_ticks
                    if d_sys > 0:
                        usage = max(0.0, min(100.0, ((d_sys - d_idle) / d_sys) * 100.0))
                        self._last_cpu = round(usage, 2)
                self._prev_idle_ticks = idle_all
                self._prev_sys_ticks = sys_ticks
        except Exception:
            pass

        try:
            mem_total = 0.0
            mem_avail = 0.0
            mem_free = 0.0
            buffers = 0.0
            cached = 0.0
            with open("/proc/meminfo", "r") as f:
                for line in f:
                    if line.startswith("MemTotal:"):
                        mem_total = float(line.split()[1])
                    elif line.startswith("MemAvailable:"):
                        mem_avail = float(line.split()[1])
                    elif line.startswith("MemFree:"):
                        mem_free = float(line.split()[1])
                    elif line.startswith("Buffers:"):
                        buffers = float(line.split()[1])
                    elif line.startswith("Cached:"):
                        cached = float(line.split()[1])
            if mem_total > 0:
                if mem_avail > 0:
                    used_kb = max(0.0, mem_total - mem_avail)
                else:
                    used_kb = max(0.0, mem_total - mem_free - buffers - cached)
                ram_pct = round(max(0.0, min(100.0, (used_kb / mem_total) * 100.0)), 1)
                self.sys_ram_pct = ram_pct
                self._last_ram = ram_pct
        except Exception:
            pass

        return self._last_cpu, self._last_ram


# ==============================================================================
# ATOMIC FILE, ROOT OOM SHIELD & SYSTEM HELPERS
# ==============================================================================
def ensure_dirs():
    try:
        os.makedirs(BASE_DIR, exist_ok=True)
        os.makedirs(LUA_CACHE_DIR, exist_ok=True)
    except Exception:
        pass


def atomic_write_json(path, data):
    ensure_dirs()
    tmp = path + ".tmp"
    try:
        with open(tmp, "w", encoding="utf-8") as f:
            json.dump(data, f, indent=2, ensure_ascii=False)
        os.replace(tmp, path)
    except Exception:
        try:
            with open(path, "w", encoding="utf-8") as f:
                json.dump(data, f, indent=2, ensure_ascii=False)
        except Exception:
            pass


def load_json(path, default):
    if not os.path.exists(path):
        return default
    try:
        with open(path, "r", encoding="utf-8") as f:
            data = json.load(f)
        if isinstance(default, dict) and isinstance(data, dict):
            merged = dict(default)
            merged.update(data)
            return merged
        return data
    except Exception:
        return default


class _CRLFStreamWrapper:
    def __init__(self, stream):
        self._stream = stream

    def write(self, data):
        if not data:
            return 0
        if isinstance(data, str) and "\n" in data:
            data = data.replace("\r\n", "\n").replace("\n", "\r\n")
        return self._stream.write(data)

    def flush(self):
        return self._stream.flush()

    def isatty(self):
        return getattr(self._stream, "isatty", lambda: False)()

    def fileno(self):
        return self._stream.fileno()

    def __getattr__(self, name):
        return getattr(self._stream, name)


def restore_tty_mode():
    if termios is None:
        return
    for stream in (sys.stdin, sys.stdout, sys.stderr):
        try:
            if not getattr(stream, "isatty", lambda: False)():
                continue
            fd = stream.fileno()
            attrs = termios.tcgetattr(fd)
            attrs[1] |= (termios.OPOST | termios.ONLCR)
            attrs[3] |= (termios.ICANON | termios.ECHO | termios.ISIG)
            termios.tcsetattr(fd, termios.TCSANOW, attrs)
        except Exception:
            pass


def install_tty_guard():
    restore_tty_mode()
    try:
        if getattr(sys.stdout, "isatty", lambda: False)() and not isinstance(sys.stdout, _CRLFStreamWrapper):
            sys.stdout = _CRLFStreamWrapper(sys.stdout)
        if getattr(sys.stderr, "isatty", lambda: False)() and not isinstance(sys.stderr, _CRLFStreamWrapper):
            sys.stderr = _CRLFStreamWrapper(sys.stderr)
    except Exception:
        pass


def get_term_cols(default=56):
    try:
        cols = shutil.get_terminal_size((default, 24)).columns
        return max(44, cols)
    except Exception:
        return default


def run_cmd(cmd, timeout=10):
    try:
        res = subprocess.run(
            cmd,
            shell=isinstance(cmd, str),
            stdin=subprocess.DEVNULL,
            stdout=subprocess.PIPE,
            stderr=subprocess.PIPE,
            text=True,
            timeout=timeout,
        )
        return res.returncode, (res.stdout or "").strip(), (res.stderr or "").strip()
    except Exception as e:
        return -1, "", str(e)


def is_root():
    try:
        return os.geteuid() == 0
    except Exception:
        return False


def protect_termux_from_oom():
    if not is_root():
        return
    for pid_str in [str(os.getpid()), str(os.getppid())]:
        try:
            with open(f"/proc/{pid_str}/oom_score_adj", "w") as f:
                f.write("-1000")
        except Exception:
            pass
    try:
        for pid_str in os.listdir("/proc"):
            if not pid_str.isdigit():
                continue
            try:
                with open(f"/proc/{pid_str}/cmdline", "rb") as f:
                    raw = f.read().replace(b"\x00", b"").decode("utf-8", errors="ignore")
                if "com.termux" in raw:
                    with open(f"/proc/{pid_str}/oom_score_adj", "w") as f:
                        f.write("-1000")
            except Exception:
                continue
    except Exception:
        pass

    run_cmd(["settings", "put", "global", "settings_enable_monitor_phantom_procs", "false"], timeout=4)
    run_cmd(["device_config", "put", "activity_manager", "max_phantom_processes", "2147483647"], timeout=4)

    try:
        with open("/sys/power/wake_lock", "w") as f:
            f.write("sonng_rejoin_guard")
    except Exception:
        pass


def shield_running_roblox_pids(pids_dict):
    if not is_root() or not pids_dict:
        return
    for _, pid in pids_dict.items():
        try:
            with open(f"/proc/{pid}/oom_score_adj", "w") as f:
                f.write("-300")
        except Exception:
            pass


def relieve_system_memory():
    if not is_root():
        return
    try:
        os.sync()
        with open("/proc/sys/vm/drop_caches", "w") as f:
            f.write("1")
    except Exception:
        pass


def clear_package_transient_cache(pkg):
    data_dir = get_pkg_data_dir(pkg)
    for sub in [
        "cache",
        "code_cache",
        "app_webview/Default/GPUCache",
        "app_webview/Default/Code Cache",
        "app_webview/Default/DawnCache",
    ]:
        cpath = f"{data_dir}/{sub}"
        if os.path.isdir(cpath):
            try:
                shutil.rmtree(cpath, ignore_errors=True)
            except Exception:
                pass


def clear_screen():
    restore_tty_mode()
    sys.stdout.write("\033[2J\033[H")
    sys.stdout.flush()


def mask_name(name, enabled=True):
    if not name or name == "Unknown":
        return "Unknown"
    if not enabled:
        return name
    if len(name) <= 4:
        return "***" + name[-1:]
    return "***" + name[-4:]


# ==============================================================================
# AUTOEXECUTE SELF-HEALING AUDITOR & MULTI-PATH LUA DEPLOYER
# ==============================================================================
STORAGE_ROOTS = [
    "/storage/emulated/0",
    "/sdcard",
    "/data/media/0",
]

EXECUTOR_NAMES = [
    "Delta", "delta",
    "Codex", "codex", "Fluxus", "fluxus",
    "Arceus X", "ArceusX", "Hydrogen", "Krnl", "VegaX", "Ronix", "Cryptic",
]

AUTOEXEC_SUBNAMES = ["Autoexecute", "autoexec", "AutoExec"]

_CACHED_BRIDGE_ROOTS = []
_CACHED_BRIDGE_TS = 0.0


def _discover_autoexecute_dirs(known_pkgs=None):
    found = []

    def _add(path):
        if path and path not in found:
            found.append(path)

    for sroot in STORAGE_ROOTS:
        if not os.path.isdir(sroot):
            continue
        for ex in EXECUTOR_NAMES:
            ex_dir = os.path.join(sroot, ex)
            if os.path.isdir(ex_dir):
                matched_sub = False
                for sub in AUTOEXEC_SUBNAMES:
                    cand = os.path.join(ex_dir, sub)
                    if os.path.isdir(cand):
                        _add(cand)
                        matched_sub = True
                if not matched_sub:
                    _add(os.path.join(ex_dir, "Autoexecute"))
        for pat in (
            f"{sroot}/*Delta*/Autoexecute",
            f"{sroot}/*delta*/autoexec",
            f"{sroot}/*Codex*/Autoexecute",
            f"{sroot}/*Fluxus*/Autoexecute",
            f"{sroot}/*Arceus*/Autoexecute",
        ):
            for hit in glob.glob(pat):
                _add(hit)

    for default_delta in ("/storage/emulated/0/Delta/Autoexecute", "/data/media/0/Delta/Autoexecute"):
        parent = os.path.dirname(os.path.dirname(default_delta))
        if os.path.isdir(parent):
            _add(default_delta)

    if known_pkgs:
        for p in known_pkgs:
            ddir = get_pkg_data_dir(p)
            for pat in (
                f"{ddir}/files/*/Autoexecute",
                f"{ddir}/files/*/autoexec",
                f"{ddir}/files/Delta/Autoexecute",
                f"{ddir}/app_delta/Autoexecute",
            ):
                for hit in glob.glob(pat):
                    _add(hit)
            if os.path.isdir(f"{ddir}/files/Delta"):
                _add(f"{ddir}/files/Delta/Autoexecute")
            for sroot in STORAGE_ROOTS:
                ext_pkg = f"{sroot}/Android/data/{p}/files"
                if os.path.isdir(ext_pkg):
                    for hit in glob.glob(f"{ext_pkg}/*/Autoexecute") + glob.glob(f"{ext_pkg}/*/autoexec"):
                        _add(hit)
                    if os.path.isdir(f"{ext_pkg}/Delta"):
                        _add(f"{ext_pkg}/Delta/Autoexecute")

    return found


def cleanup_headless_lua(known_pkgs=None):
    removed_count = 0
    for d in _discover_autoexecute_dirs(known_pkgs):
        if not os.path.isdir(d):
            continue
        for fname in os.listdir(d):
            if fname == HEADLESS_LUA_FILE or fname.startswith("sonng_headless"):
                fpath = os.path.join(d, fname)
                if os.path.isfile(fpath):
                    try:
                        os.remove(fpath)
                        removed_count += 1
                    except Exception:
                        pass
    return removed_count


def verify_and_repair_autoexecute(known_pkgs=None, force_rewrite=False, cfg=None, force_download=False):
    target_dirs = _discover_autoexecute_dirs(known_pkgs)
    scripts_map, fetch_errors = fetch_lua_scripts_from_github(cfg, force_download=force_download)
    dirs_checked = 0
    files_repaired = 0
    files_ok = 0

    if not scripts_map:
        return 0, 0, 0, fetch_errors

    media_uid, media_gid = None, None
    try:
        st = os.stat("/data/media/0")
        media_uid, media_gid = st.st_uid, st.st_gid
    except Exception:
        try:
            st = os.stat("/storage/emulated/0")
            media_uid, media_gid = st.st_uid, st.st_gid
        except Exception:
            pass

    for d in target_dirs:
        try:
            if not os.path.isdir(d):
                os.makedirs(d, exist_ok=True)
            if media_uid is not None and media_gid is not None:
                try:
                    os.chown(os.path.dirname(d), media_uid, media_gid)
                    os.chmod(os.path.dirname(d), 0o777)
                    os.chown(d, media_uid, media_gid)
                    os.chmod(d, 0o777)
                except Exception:
                    pass
        except Exception:
            continue

        if not os.path.isdir(d):
            continue
        dirs_checked += 1

        for old_name in LEGACY_ONECLICK_LUA_FILES:
            old_path = os.path.join(d, old_name)
            if os.path.isfile(old_path):
                try:
                    os.remove(old_path)
                except Exception:
                    pass

        for fname, content in scripts_map.items():
            fpath = os.path.join(d, fname)
            need_write = force_rewrite
            if not need_write:
                if not os.path.isfile(fpath):
                    need_write = True
                else:
                    try:
                        with open(fpath, "r", encoding="utf-8", errors="ignore") as rf:
                            existing = rf.read()
                        if existing != content:
                            need_write = True
                    except Exception:
                        need_write = True

            if need_write:
                try:
                    tmp_f = fpath + ".tmp"
                    with open(tmp_f, "w", encoding="utf-8") as wf:
                        wf.write(content)
                    os.replace(tmp_f, fpath)
                    if media_uid is not None and media_gid is not None:
                        try:
                            os.chown(fpath, media_uid, media_gid)
                            os.chmod(fpath, 0o666)
                        except Exception:
                            pass
                    files_repaired += 1
                except Exception:
                    try:
                        with open(fpath, "w", encoding="utf-8") as wf:
                            wf.write(content)
                        files_repaired += 1
                    except Exception:
                        pass
            else:
                files_ok += 1

    return dirs_checked, files_repaired, files_ok, fetch_errors


def read_all_heartbeats(known_pkgs=None):
    global _CACHED_BRIDGE_ROOTS, _CACHED_BRIDGE_TS
    now = time.time()

    if not _CACHED_BRIDGE_ROOTS or (now - _CACHED_BRIDGE_TS) > 25.0:
        roots = []
        for sroot in STORAGE_ROOTS:
            for ex in EXECUTOR_NAMES:
                cand = os.path.join(sroot, ex, "Workspace", "oc_bridge")
                if cand not in roots:
                    roots.append(cand)
            for extra in glob.glob(f"{sroot}/*/Workspace/oc_bridge") + glob.glob(f"{sroot}/*/workspace/oc_bridge"):
                if extra not in roots:
                    roots.append(extra)
        if known_pkgs:
            for p in known_pkgs:
                ddir = get_pkg_data_dir(p)
                for pkg_ws in glob.glob(f"{ddir}/files/*/Workspace/oc_bridge") + glob.glob(f"{ddir}/files/*/workspace/oc_bridge"):
                    if pkg_ws not in roots:
                        roots.append(pkg_ws)
                for sroot in STORAGE_ROOTS:
                    for ext_ws in glob.glob(f"{sroot}/Android/data/{p}/files/*/Workspace/oc_bridge"):
                        if ext_ws not in roots:
                            roots.append(ext_ws)
        _CACHED_BRIDGE_ROOTS = roots
        _CACHED_BRIDGE_TS = now

    hb_by_uid = {}
    hb_by_user = {}
    for root in _CACHED_BRIDGE_ROOTS:
        if not os.path.isdir(root):
            continue
        try:
            for sub in os.listdir(root):
                hb_file = os.path.join(root, sub, "heartbeat.json")
                if not os.path.isfile(hb_file):
                    continue
                try:
                    with open(hb_file, "r", encoding="utf-8") as f:
                        obj = json.load(f)
                    if isinstance(obj, dict):
                        uid = str(obj.get("user_id", ""))
                        uname = str(obj.get("username", "")).lower()
                        ts = int(obj.get("ts", 0))
                        if uid:
                            prev = hb_by_uid.get(uid)
                            if not prev or ts >= int(prev.get("ts", 0)):
                                hb_by_uid[uid] = obj
                        if uname:
                            prev_u = hb_by_user.get(uname)
                            if not prev_u or ts >= int(prev_u.get("ts", 0)):
                                hb_by_user[uname] = obj
                except Exception:
                    continue
        except Exception:
            continue
    return hb_by_uid, hb_by_user


# ==============================================================================
# ANDROID PACKAGE, PROCESS, COOKIE & ACCOUNT HELPERS
# ==============================================================================
KNOWN_EXECUTOR_CLONE_HINTS = (
    "roblox", "rblx", "robiox", "delta", "codex", "fluxus", "arceus",
    "krnl", "hydrogen", "vegax", "trigon", "evon", "cryptic", "ronix",
    "alysse", "appleware",
)

SYSTEM_PKG_PREFIXES = (
    "com.android.", "com.google.", "android", "com.redfinger.",
    "com.termux", "com.qualcomm.", "com.sec.", "com.miui.",
    "com.huawei.", "com.oppo.", "com.vivo.", "org.lineageos.",
    "com.mediatek.", "com.samsung.", "com.osp.", "com.wssyncmldm",
    "com.facebook.", "com.whatsapp", "com.instagram.", "org.chromium.",
    "com.opera.", "com.UCMobile", "com.vng.", "com.zing.", "com.garena.",
)

_ROBLOX_MANIFEST_SIGS = (
    b"com.roblox.client",
    b"ActivityProtocolLaunch",
    "com.roblox.client".encode("utf-16le"),
    "ActivityProtocolLaunch".encode("utf-16le"),
)

_ENGINE_SO_HINTS = (
    "libroblox.so",
    "libdelta",
    "libcodex",
    "libfluxus",
    "libarceus",
    "libhydrogen",
    "libronix",
    "libcryptic",
)


def ensure_system_path():
    cur_path = os.environ.get("PATH", "")
    extra_bins = ["/system/bin", "/system/xbin", "/vendor/bin", "/sbin", "/su/bin", "/magisk/.core/bin"]
    parts = [p for p in cur_path.split(":") if p]
    for b in extra_bins:
        if b not in parts and os.path.isdir(b):
            parts.append(b)
    os.environ["PATH"] = ":".join(parts)


def get_pkg_data_dir(pkg):
    p0 = f"/data/data/{pkg}"
    if os.path.isdir(p0):
        return p0
    for hit in sorted(glob.glob(f"/data/user/*/{pkg}")):
        if os.path.isdir(hit):
            return hit
    return p0


def get_pkg_user_id(pkg):
    if os.path.isdir(f"/data/data/{pkg}"):
        return "0"
    for hit in sorted(glob.glob(f"/data/user/*/{pkg}")):
        parts = hit.split("/")
        if len(parts) >= 4 and parts[3].isdigit():
            return parts[3]
    return "0"


def _read_packages_xml_codepaths():
    mapping = {}
    xml_path = "/data/system/packages.xml"
    if not os.path.isfile(xml_path):
        return mapping
    try:
        with open(xml_path, "rb") as f:
            head = f.read(16)
            if head.startswith(b"ABX"):
                return mapping
            f.seek(0)
            txt = f.read().decode("utf-8", errors="ignore")
        for m in re.finditer(r'<package\b([^>]+)>', txt):
            attrs = m.group(1)
            mn = re.search(r'\bname="([^"]+)"', attrs)
            mc = re.search(r'\bcodePath="([^"]+)"', attrs)
            if mn and mc:
                mapping[mn.group(1)] = mc.group(1)
    except Exception:
        pass
    return mapping


def _index_data_app_dirs():
    idx = {}
    for pattern in ("/data/app/*", "/data/app/*/*"):
        for d in glob.glob(pattern):
            if not os.path.isdir(d):
                continue
            bname = os.path.basename(d)
            if bname.startswith("~~") or bname.startswith("vmdl"):
                continue
            pkg_part = bname.split("-", 1)[0].strip()
            if "." in pkg_part and pkg_part not in idx:
                idx[pkg_part] = d
    return idx


_APK_ENGINE_CACHE = {}


def _apk_has_roblox_engine(apk_or_dir):
    if not apk_or_dir:
        return False
    check_dirs = []
    apk_files = []
    if os.path.isfile(apk_or_dir):
        apk_files.append(apk_or_dir)
        check_dirs.append(os.path.dirname(apk_or_dir))
    elif os.path.isdir(apk_or_dir):
        check_dirs.append(apk_or_dir)

    for d in check_dirs:
        for lib_hit in glob.glob(os.path.join(d, "lib", "*", "*.so")):
            low_so = os.path.basename(lib_hit).lower()
            if any(h in low_so for h in _ENGINE_SO_HINTS):
                return True
        for zf in sorted(glob.glob(os.path.join(d, "*.apk"))):
            if zf not in apk_files:
                apk_files.append(zf)

    for zpath in apk_files[:4]:
        try:
            st_m = os.path.getmtime(zpath)
            cached = _APK_ENGINE_CACHE.get(zpath)
            if cached and cached[0] == st_m:
                if cached[1]:
                    return True
                continue
        except Exception:
            st_m = None
        matched_zip = False
        try:
            with zipfile.ZipFile(zpath, "r") as zf:
                names = zf.namelist()
                for entry in names:
                    low_e = entry.lower()
                    if any(h in low_e for h in _ENGINE_SO_HINTS):
                        return True
                    if (
                        entry.startswith("assets/ExtraContent/")
                        or entry.startswith("assets/PlatformContent/")
                        or entry.startswith("assets/content/fonts/")
                    ):
                        return True
                if "AndroidManifest.xml" in names:
                    try:
                        with zf.open("AndroidManifest.xml") as mf:
                            manifest_bytes = mf.read(131072)
                        if any(sig in manifest_bytes for sig in _ROBLOX_MANIFEST_SIGS):
                            matched_zip = True
                    except Exception:
                        pass
        except Exception:
            continue
        if st_m is not None:
            _APK_ENGINE_CACHE[zpath] = (st_m, matched_zip)
        if matched_zip:
            return True
    return False


def _is_roblox_clone_pkg(pkg, apk_path="", app_dir_index=None):
    low = pkg.lower()
    if low.startswith(SYSTEM_PKG_PREFIXES):
        return False
    if any(k in low for k in KNOWN_EXECUTOR_CLONE_HINTS):
        return True

    data_dir = get_pkg_data_dir(pkg)
    for lib_hit in glob.glob(f"{data_dir}/lib/*/*.so"):
        if any(h in os.path.basename(lib_hit).lower() for h in _ENGINE_SO_HINTS):
            return True

    if os.path.isfile(f"{data_dir}/shared_prefs/com.roblox.client_preferences.xml") or os.path.isdir(f"{data_dir}/files/rbx"):
        return True

    if apk_path and _apk_has_roblox_engine(apk_path):
        return True

    if app_dir_index and pkg in app_dir_index:
        if _apk_has_roblox_engine(app_dir_index[pkg]):
            return True

    for app_hit in (
        glob.glob(f"/data/app/*{pkg}*")
        + glob.glob(f"/data/app/*/*{pkg}*")
    ):
        if _apk_has_roblox_engine(app_hit):
            return True
    return False


def is_package_actually_installed(pkg, live_installed_set=None):
    if live_installed_set is not None:
        return pkg in live_installed_set
    pkg_list_file = "/data/system/packages.list"
    if os.path.isfile(pkg_list_file):
        try:
            with open(pkg_list_file, "r", encoding="utf-8", errors="ignore") as f:
                for line in f:
                    if line.startswith(pkg + " "):
                        return True
            return False
        except Exception:
            pass
    for cmd in (
        ["/system/bin/pm", "path", pkg],
        ["su", "2000", "-c", f"pm path {pkg}"],
    ):
        rc, out, _ = run_cmd(cmd, timeout=5)
        if rc == 0 and "package:" in out:
            return True
    return False


def get_installed_roblox_packages():
    ensure_system_path()
    pkgs = set()
    pkg_apk_map = _read_packages_xml_codepaths()
    app_dir_index = _index_data_app_dirs()
    for k, v in app_dir_index.items():
        pkg_apk_map.setdefault(k, v)
    registered_pkgs = set()

    pkg_list_file = "/data/system/packages.list"
    has_pkg_list = os.path.isfile(pkg_list_file)
    if has_pkg_list:
        try:
            with open(pkg_list_file, "r", encoding="utf-8", errors="ignore") as f:
                for line in f:
                    parts = line.strip().split()
                    if len(parts) >= 4:
                        p_name = parts[0].strip()
                        d_path = parts[3].strip()
                        registered_pkgs.add(p_name)
                        apk_guess = pkg_apk_map.get(p_name, "")
                        for tok in parts[4:]:
                            if tok.startswith("/data/app/") or tok.endswith(".apk"):
                                apk_guess = tok
                                break
                        if p_name and apk_guess:
                            pkg_apk_map[p_name] = apk_guess
                        if d_path and os.path.isdir(d_path):
                            if _is_roblox_clone_pkg(p_name, apk_guess, app_dir_index):
                                pkgs.add(p_name)
        except Exception:
            has_pkg_list = False

    data_roots = ["/data/data"]
    if os.path.isdir("/data/user"):
        for u in os.listdir("/data/user"):
            upath = os.path.join("/data/user", u)
            if os.path.isdir(upath):
                data_roots.append(upath)

    for root in data_roots:
        try:
            if os.path.isdir(root):
                for entry in os.listdir(root):
                    if has_pkg_list and entry not in registered_pkgs:
                        continue
                    if entry not in pkgs and _is_roblox_clone_pkg(entry, pkg_apk_map.get(entry, ""), app_dir_index):
                        pkgs.add(entry)
        except Exception:
            pass

    if not pkgs:
        pm_cmds = [
            ["/system/bin/pm", "list", "packages", "-f"],
            ["su", "2000", "-c", "pm list packages -f"],
            ["pm", "list", "packages", "-f"],
            ["/system/bin/cmd", "package", "list", "packages", "-f"],
            ["/system/bin/pm", "list", "packages", "--user", "all", "-f"],
            ["su", "2000", "-c", "pm list packages --user all -f"],
        ]
        for cmd in pm_cmds:
            rc, out, _ = run_cmd(cmd, timeout=10)
            if rc == 0 and out:
                found_any_line = False
                for line in out.splitlines():
                    line = line.strip()
                    if not line.startswith("package:"):
                        continue
                    found_any_line = True
                    body = line[len("package:"):]
                    apk_path = ""
                    pkg_name = body
                    if "=" in body:
                        apk_path, pkg_name = body.rsplit("=", 1)
                    pkg_name = pkg_name.strip()
                    if pkg_name and pkg_name not in pkgs and _is_roblox_clone_pkg(pkg_name, apk_path, app_dir_index):
                        pkgs.add(pkg_name)
                if found_any_line and pkgs:
                    break

    return sorted(pkgs)


def sync_package_map(cfg, pkg_map, allow_auto_add=True):
    live_pkgs = get_installed_roblox_packages()
    live_set = set(live_pkgs)
    changed = False
    removed = []
    added = []

    for p in list(pkg_map.keys()):
        if p not in live_set:
            del pkg_map[p]
            removed.append(p)
            changed = True
        elif "enabled" not in pkg_map[p]:
            pkg_map[p]["enabled"] = True
            changed = True

    if (allow_auto_add and cfg.get("auto_sync_packages", True)) or (not pkg_map and live_pkgs):
        default_pid = cfg.get("default_place_id", PS99_PLACE_ID)
        active_uri = cfg.get("active_launch_uri") or f"roblox://placeId={default_pid}"
        active_label = cfg.get("active_label") or f"Pet Sim 99 ({default_pid})"
        for p in live_pkgs:
            if p not in pkg_map:
                uname, uid = extract_account_info(p)
                pkg_map[p] = {
                    "package": p,
                    "username": uname,
                    "user_id": uid,
                    "place_id": default_pid,
                    "launch_uri": active_uri,
                    "label": active_label,
                    "enabled": True,
                }
                added.append(p)
                changed = True

    if changed:
        atomic_write_json(PACKAGES_PATH, pkg_map)
    return pkg_map, removed, added


def is_tab_enabled(pkg_map, pkg):
    info = pkg_map.get(pkg)
    if not isinstance(info, dict):
        return True
    return bool(info.get("enabled", True))


def get_running_pids(known_pkgs=None):
    running = {}
    known_set = set(known_pkgs) if known_pkgs else set()
    try:
        for pid_str in os.listdir("/proc"):
            if not pid_str.isdigit():
                continue
            try:
                with open(f"/proc/{pid_str}/cmdline", "rb") as f:
                    raw = f.read().replace(b"\x00", b"").decode("utf-8", errors="ignore").strip()
                if not raw:
                    continue
                base_pkg = raw.split(":")[0]
                low = base_pkg.lower()
                if base_pkg in known_set or any(k in low for k in ("roblox", "rblx", "robiox")):
                    if ":" not in raw:
                        running[base_pkg] = int(pid_str)
                    elif base_pkg not in running:
                        running[base_pkg] = int(pid_str)
            except Exception:
                continue
    except Exception:
        pass
    return running


def _wait_for_pkg_pid(pkg, timeout_sec=8.0):
    deadline = time.time() + timeout_sec
    while time.time() < deadline:
        if pkg in get_running_pids([pkg]):
            return True
        time.sleep(0.5)
    return pkg in get_running_pids([pkg])


def extract_account_info(pkg):
    username = "Unknown"
    user_id = ""
    base = get_pkg_data_dir(pkg)
    if not os.path.isdir(base):
        return username, user_id

    candidates = glob.glob(f"{base}/shared_prefs/*.xml") + glob.glob(f"{base}/files/*.json")
    for path in candidates:
        try:
            with open(path, "r", encoding="utf-8", errors="ignore") as f:
                txt = f.read(65536)
            if not user_id:
                m_id = re.search(r'(?:UserId|userId|user_id)["\'>:=\s]+(\d{5,15})', txt)
                if m_id:
                    user_id = m_id.group(1)
            if username == "Unknown":
                m_un = re.search(r'(?:Username|username|user_name)["\'>:=\s]+([A-Za-z0-9_]{3,20})', txt)
                if m_un and m_un.group(1).lower() not in ("true", "false", "null", "roblox"):
                    username = m_un.group(1)
            if username != "Unknown" and user_id:
                break
        except Exception:
            continue
    return username, user_id


def get_pkg_uid_gid(pkg):
    try:
        st = os.stat(get_pkg_data_dir(pkg))
        return st.st_uid, st.st_gid
    except Exception:
        return None, None


def fix_pkg_permissions(pkg, target_path):
    uid, gid = get_pkg_uid_gid(pkg)
    if uid is not None and gid is not None:
        try:
            os.chown(target_path, uid, gid)
            os.chmod(target_path, 0o660)
        except Exception:
            pass
    run_cmd(["restorecon", "-R", target_path], timeout=5)


def parse_server_target(raw_input, default_place_id=PS99_PLACE_ID):
    s = (raw_input or "").strip()
    pid = str(default_place_id or PS99_PLACE_ID).strip()
    if not pid.isdigit():
        pid = PS99_PLACE_ID

    if not s:
        return pid, f"roblox://placeId={pid}", f"Pet Sim 99 ({pid})"

    if s.isdigit():
        return s, f"roblox://placeId={s}", f"PlaceID ({s})"

    m_place = (
        re.search(r"/games/(\d+)", s)
        or re.search(r"[?&]placeId=(\d+)", s, re.I)
        or re.search(r"placeId=(\d+)", s, re.I)
    )
    place_id = m_place.group(1) if m_place else pid

    m_code = re.search(r"(?:privateServerLinkCode|linkCode)=([^&\s#]+)", s, re.I)
    if m_code:
        code = m_code.group(1).strip()
        return place_id, f"roblox://placeId={place_id}&linkCode={code}", f"VIP ({place_id})"

    if "roblox.com/share" in s.lower():
        return place_id, s, f"Share VIP ({place_id})"

    if s.startswith(("roblox://", "robloxmobile://")):
        return place_id, s, s[:28]

    return place_id, f"roblox://placeId={place_id}", f"PlaceID ({place_id})"


_CACHED_HW_MODEL = None


def _read_build_prop_model():
    global _CACHED_HW_MODEL
    if _CACHED_HW_MODEL:
        return _CACHED_HW_MODEL
    brand, model = "", ""
    for bp in ("/system/build.prop", "/vendor/build.prop", "/product/build.prop"):
        if not os.path.isfile(bp):
            continue
        try:
            with open(bp, "r", encoding="utf-8", errors="ignore") as f:
                for line in f:
                    if not model and line.startswith("ro.product.model="):
                        model = line.split("=", 1)[1].strip()
                    elif not brand and line.startswith("ro.product.manufacturer="):
                        brand = line.split("=", 1)[1].strip()
                    elif not model and line.startswith("ro.product.vendor.model="):
                        model = line.split("=", 1)[1].strip()
                    elif not brand and line.startswith("ro.product.vendor.manufacturer="):
                        brand = line.split("=", 1)[1].strip()
            if brand and model:
                break
        except Exception:
            continue
    if not model:
        _, model, _ = run_cmd(["getprop", "ro.product.model"], timeout=2)
    if not brand:
        _, brand, _ = run_cmd(["getprop", "ro.product.manufacturer"], timeout=2)
    _CACHED_HW_MODEL = f"{brand} {model}".strip() if (brand or model) else "Android Device"
    return _CACHED_HW_MODEL


def get_device_hw_info():
    dev_name = _read_build_prop_model()
    aid = ""
    for xml_sec in ["/data/system/users/0/settings_secure.xml"] + sorted(glob.glob("/data/system/users/*/settings_secure.xml")):
        if not os.path.isfile(xml_sec):
            continue
        try:
            with open(xml_sec, "rb") as f:
                raw = f.read(131072)
            txt = raw.decode("utf-8", errors="ignore")
            m = re.search(r'name="android_id"[^>]*value="([0-9a-fA-F]{8,32})"', txt)
            if not m:
                m = re.search(r"android_id[^0-9a-fA-F]{1,24}([0-9a-fA-F]{16})", txt)
            if m:
                aid = m.group(1)
                break
        except Exception:
            continue
    if not aid:
        _, out_aid, _ = run_cmd(["settings", "get", "secure", "android_id"], timeout=2)
        if out_aid and out_aid != "null":
            aid = out_aid.strip()
    return dev_name, (aid or "Unknown").strip()


def _resolve_launcher_component(pkg, user_id="0"):
    cmd_bin = "/system/bin/cmd" if os.path.exists("/system/bin/cmd") else "cmd"
    rc, out, _ = run_cmd([cmd_bin, "package", "resolve-activity", "--brief", "--user", user_id, pkg], timeout=6)
    if rc == 0 and out:
        for line in reversed(out.splitlines()):
            line = line.strip()
            if "/" in line and not line.startswith("priority"):
                return line
    return ""


# ==============================================================================
# SINGLE-LAUNCH, STRICT JOINED GATE & POST-JOIN DELAY
# ==============================================================================
def get_pkg_pid_starttime(pkg):
    try:
        for pid_str in os.listdir("/proc"):
            if not pid_str.isdigit():
                continue
            try:
                with open(f"/proc/{pid_str}/cmdline", "rb") as f:
                    raw = f.read().replace(b"\x00", b"").decode("utf-8", errors="ignore").strip()
                if raw.split(":")[0] != pkg:
                    continue
                with open(f"/proc/{pid_str}/stat", "r") as f:
                    fields = f.read().rsplit(")", 1)[1].split()
                return int(pid_str), int(fields[19])
            except Exception:
                continue
    except Exception:
        pass
    return None, None


def wait_pkg_fully_dead(pkg, timeout_sec=6.0):
    deadline = time.time() + timeout_sec
    while time.time() < deadline:
        if get_pkg_pid_starttime(pkg)[0] is None:
            return True
        time.sleep(0.4)
    return get_pkg_pid_starttime(pkg)[0] is None


class LaunchCoordinator:
    def __init__(self, boot_confirm_sec=14.0, strict_joined_gate=True, post_join_delay_sec=15.0):
        self._lock = threading.Lock()
        self._active_pkg = None
        self.boot_confirm_sec = max(8.0, float(boot_confirm_sec))
        self.strict_joined_gate = bool(strict_joined_gate)
        self.post_join_delay_sec = max(0.0, float(post_join_delay_sec))

    def begin_launch(self, pkg):
        with self._lock:
            if self._active_pkg is not None:
                return False
            self._active_pkg = pkg
            return True

    def end_launch(self, pkg):
        with self._lock:
            if self._active_pkg == pkg:
                self._active_pkg = None

    def any_launch_in_flight(self):
        with self._lock:
            return self._active_pkg is not None

    def blocking_pkg(
        self,
        state,
        pids,
        now,
        boot_settle_sec,
        joined_wait_timeout_sec=180.0,
        pkg_map=None,
        exclude_pkg=None,
        pkg_order=None,
    ):
        gate_sec = max(float(boot_settle_sec), self.boot_confirm_sec)
        max_wait = max(float(gate_sec), float(joined_wait_timeout_sec))
        ordered_keys = pkg_order if pkg_order else list(state.keys())
        for p in ordered_keys:
            if exclude_pkg and p == exclude_pkg:
                break
            st = state.get(p)
            if not st:
                continue
            if pkg_map is not None and not is_tab_enabled(pkg_map, p):
                continue
            if not st.get("was_running"):
                if float(st.get("pid_missing_since", 0.0)) > 0.0:
                    return p
                continue
            launched_at = float(st.get("launched_at", 0.0))
            if launched_at <= 0.0:
                continue
            if st.get("session_world_ready"):
                joined_at = float(st.get("joined_at", 0.0))
                if joined_at > 0.0 and self.post_join_delay_sec > 0.0:
                    if (now - joined_at) < self.post_join_delay_sec:
                        return p
                if p not in pids:
                    return p
                continue
            elapsed = now - launched_at
            if self.strict_joined_gate:
                if p in pids and elapsed < max_wait:
                    return p
                if float(st.get("pid_missing_since", 0.0)) > 0.0:
                    return p
            else:
                if st.get("boot_confirmed") or elapsed >= gate_sec:
                    continue
                if p in pids or float(st.get("pid_missing_since", 0.0)) > 0.0:
                    return p
        return None


def launch_roblox_package(pkg, launch_uri, bypass=False, change_face_id=False):
    ensure_system_path()
    if not is_package_actually_installed(pkg):
        return False

    pre_pid, _pre_start = get_pkg_pid_starttime(pkg)
    if pre_pid is not None:
        return True

    user_id = get_pkg_user_id(pkg)

    if change_face_id:
        new_aid = "".join(random.choices("0123456789abcdef", k=16))
        run_cmd(["settings", "put", "secure", "android_id", new_aid], timeout=5)

    if bypass:
        clear_package_transient_cache(pkg)

    am_bin = "/system/bin/am" if os.path.exists("/system/bin/am") else "am"
    deeplink_cmd = [
        am_bin, "start",
        "--user", user_id,
        "-p", pkg,
        "-a", "android.intent.action.VIEW",
        "-d", launch_uri,
        "-f", "0x20000000",
    ]

    rc, out, err = run_cmd(deeplink_cmd, timeout=10)
    combined = (out + " " + err).lower()
    if rc == 0 and "error:" not in combined and "unable to resolve" not in combined:
        if _wait_for_pkg_pid(pkg, timeout_sec=8.0):
            return True

    comp = _resolve_launcher_component(pkg, user_id)
    if comp:
        rc_m, out_m, err_m = run_cmd(
            [
                am_bin, "start", "--user", user_id, "-n", comp,
                "-a", "android.intent.action.MAIN",
                "-c", "android.intent.category.LAUNCHER", "-f", "0x10000000",
            ],
            timeout=10,
        )
        comb_m = (out_m + " " + err_m).lower()
        if rc_m == 0 and "error:" not in comb_m and "does not exist" not in comb_m:
            if _wait_for_pkg_pid(pkg, timeout_sec=8.0):
                run_cmd(deeplink_cmd, timeout=10)
                return True

    if get_pkg_pid_starttime(pkg)[0] is None:
        monkey_bin = "/system/bin/monkey" if os.path.exists("/system/bin/monkey") else "monkey"
        run_cmd([monkey_bin, "-p", pkg, "-c", "android.intent.category.LAUNCHER", "1"], timeout=8)
        if _wait_for_pkg_pid(pkg, timeout_sec=6.0):
            run_cmd(deeplink_cmd, timeout=10)
            return True

    return get_pkg_pid_starttime(pkg)[0] is not None


def force_stop_package(pkg):
    ensure_system_path()
    am_bin = "/system/bin/am" if os.path.exists("/system/bin/am") else "am"
    user_id = get_pkg_user_id(pkg)
    run_cmd([am_bin, "force-stop", "--user", user_id, pkg], timeout=8)
    run_cmd([am_bin, "force-stop", pkg], timeout=8)


# ==============================================================================
# COOKIE INJECTION / EXPORT / FIX
# ==============================================================================
def _clean_roblosecurity(raw_val):
    s = (raw_val or "").strip().strip('"').strip("'")
    if not s:
        return ""
    if "|" in s and "_|WARNING:" in s:
        s = s[s.index("_|WARNING:"):]
    elif "|" in s and not s.startswith("_|WARNING:"):
        parts = [p.strip() for p in s.split("|") if p.strip()]
        for p in reversed(parts):
            if len(p) > 40:
                s = p
                break
    if "_|WARNING:" in s:
        s = s[s.index("_|WARNING:"):]
    return re.sub(r"\s+", "", s)


def _write_cookie_sqlite_file(pkg, db_path, cookie_val):
    db_dir = os.path.dirname(db_path)
    os.makedirs(db_dir, exist_ok=True)
    conn = sqlite3.connect(db_path)
    cur = conn.cursor()
    cur.execute("SELECT name FROM sqlite_master WHERE type='table' AND name='cookies'")
    if not cur.fetchone():
        cur.execute("""
            CREATE TABLE cookies(
                creation_utc INTEGER NOT NULL,
                host_key TEXT NOT NULL,
                top_frame_site_key TEXT NOT NULL,
                name TEXT NOT NULL,
                value TEXT NOT NULL,
                encrypted_value BLOB NOT NULL,
                path TEXT NOT NULL,
                expires_utc INTEGER NOT NULL,
                is_secure INTEGER NOT NULL,
                is_httponly INTEGER NOT NULL,
                last_access_utc INTEGER NOT NULL,
                has_expires INTEGER NOT NULL,
                is_persistent INTEGER NOT NULL,
                priority INTEGER NOT NULL,
                samesite INTEGER NOT NULL,
                source_scheme INTEGER NOT NULL,
                source_port INTEGER NOT NULL,
                last_update_utc INTEGER NOT NULL
            )
        """)
    cur.execute("DELETE FROM cookies WHERE name='.ROBLOSECURITY' AND host_key LIKE '%roblox.com%'")
    now_webkit = int((time.time() + 11644473600) * 1000000)
    exp_webkit = now_webkit + (365 * 24 * 3600 * 1000000)

    cur.execute("PRAGMA table_info(cookies)")
    cols = [row[1] for row in cur.fetchall()]
    row_data = {
        "creation_utc": now_webkit,
        "host_key": ".roblox.com",
        "top_frame_site_key": "",
        "name": ".ROBLOSECURITY",
        "value": cookie_val,
        "encrypted_value": b"",
        "path": "/",
        "expires_utc": exp_webkit,
        "is_secure": 1,
        "is_httponly": 1,
        "last_access_utc": now_webkit,
        "has_expires": 1,
        "is_persistent": 1,
        "priority": 1,
        "samesite": 0,
        "source_scheme": 2,
        "source_port": 443,
        "last_update_utc": now_webkit,
        "source_type": 0,
        "has_cross_site_ancestor": 0,
    }
    use_cols = [c for c in cols if c in row_data]
    placeholders = ",".join(["?"] * len(use_cols))
    sql = f"INSERT INTO cookies ({','.join(use_cols)}) VALUES ({placeholders})"
    cur.execute(sql, [row_data[c] for c in use_cols])
    conn.commit()
    conn.close()

    for suffix in ("", "-journal", "-wal", "-shm"):
        p_file = db_path + suffix
        if os.path.exists(p_file):
            fix_pkg_permissions(pkg, p_file)


def _cookie_db_candidates(pkg):
    base = get_pkg_data_dir(pkg)
    return [
        f"{base}/app_webview/Default/Cookies",
        f"{base}/app_webview/Default/Network/Cookies",
    ]


def inject_cookie_to_package(pkg, cookie_val):
    clean_ck = _clean_roblosecurity(cookie_val)
    if not clean_ck:
        return False, "Empty or invalid cookie"
    force_stop_package(pkg)
    wait_pkg_fully_dead(pkg, 5.0)

    targets = _cookie_db_candidates(pkg)
    write_paths = [targets[0]]
    if os.path.isdir(os.path.dirname(targets[1])):
        write_paths.append(targets[1])

    written = 0
    last_err = ""
    for db_path in write_paths:
        try:
            _write_cookie_sqlite_file(pkg, db_path, clean_ck)
            written += 1
        except Exception as e:
            last_err = str(e)

    if written > 0:
        return True, f"Injected successfully ({written} DB)"
    return False, last_err or "Failed to inject cookie"


def read_cookie_from_package(pkg):
    for db_path in _cookie_db_candidates(pkg):
        if not os.path.exists(db_path):
            continue
        tmp_db = os.path.join(BASE_DIR, f"tmp_{pkg}_{os.path.basename(os.path.dirname(db_path))}.db")
        try:
            shutil.copy2(db_path, tmp_db)
            conn = sqlite3.connect(tmp_db)
            cur = conn.cursor()
            cur.execute("SELECT value FROM cookies WHERE name='.ROBLOSECURITY' AND host_key LIKE '%roblox.com%' LIMIT 1")
            row = cur.fetchone()
            conn.close()
            if os.path.exists(tmp_db):
                os.remove(tmp_db)
            val = _clean_roblosecurity(row[0]) if row and row[0] else ""
            if val:
                return val
        except Exception:
            if os.path.exists(tmp_db):
                try:
                    os.remove(tmp_db)
                except Exception:
                    pass
    return ""


def pull_next_unused_cookie(cfg):
    pool_file = CUSTOM_POOL_PATH if cfg.get("change_accounts_custom") else COOKIES_POOL_PATH
    if not os.path.exists(pool_file):
        return ""
    used = set(cfg.get("used_cookies", []))
    try:
        with open(pool_file, "r", encoding="utf-8", errors="ignore") as f:
            for line in f:
                if line.strip().startswith("#"):
                    continue
                ck = _clean_roblosecurity(line)
                if ck and ck not in used:
                    used.add(ck)
                    cfg["used_cookies"] = list(used)
                    atomic_write_json(CONFIG_PATH, cfg)
                    return ck
    except Exception:
        pass
    return ""


def _ensure_cookie_input_file():
    ensure_dirs()
    input_file = os.path.join(BASE_DIR, "cookies_input.txt")
    if not os.path.exists(input_file):
        try:
            with open(input_file, "w", encoding="utf-8") as f:
                f.write("# Dan moi cookie .ROBLOSECURITY tren 1 dong, sau do luu file va chon [F] trong menu\n")
        except Exception:
            pass
    return input_file


# ==============================================================================
# TERMINAL UI RENDERING
# ==============================================================================
def print_header(cfg, cpu_pct=None, ram_pct=None):
    cols = get_term_cols()
    if cols >= 68:
        print(ASCII_BANNER)
    else:
        w_box = max(36, cols - 2)
        title = "⚡ SONNG REJOIN v4.9 ⚡"
        print(f"{C_BOLD}{C_BLUE}╔{'═'*w_box}╗{C_RESET}")
        print(f"{C_BOLD}{C_BLUE}║{C_CYAN}{title:^{w_box}}{C_BLUE}║{C_RESET}")
        print(f"{C_BOLD}{C_BLUE}╚{'═'*w_box}╝{C_RESET}")
    print(f"{C_GREEN}Check executor method{C_RESET}")
    print(f"{C_GREEN}Change accounts: {C_YELLOW if cfg.get('change_accounts') else C_RED}{'Enable' if cfg.get('change_accounts') else 'Disable'}{C_RESET}")
    print(f"{C_GREEN}Change accounts custom: {C_YELLOW if cfg.get('change_accounts_custom') else C_RED}{'Enable' if cfg.get('change_accounts_custom') else 'Disable'}{C_RESET}")
    print(f"{C_GREEN}Change acc face id: {C_YELLOW if cfg.get('change_acc_face_id') else C_RED}{'Enable' if cfg.get('change_acc_face_id') else 'Disable'}{C_RESET}")
    print(f"{C_GREEN}Change acc captcha lock: {C_YELLOW if cfg.get('change_acc_captcha_lock') else C_RED}{'Enable' if cfg.get('change_acc_captcha_lock') else 'Disable'}{C_RESET}")
    print(f"{C_GREEN}Check UI time: {C_WHITE}{cfg.get('check_ui_time', 180)}{C_RESET}")
    print(f"{C_GREEN}Auto block: {C_YELLOW if cfg.get('auto_block') else C_RED}{'Enable' if cfg.get('auto_block') else 'Disable'}{C_RESET}")
    low_pop_on = bool(cfg.get("low_pop_server", False))
    print(f"{C_GREEN}Low-Pop Server: {C_YELLOW if low_pop_on else C_RED}{'Enable' if low_pop_on else 'Disable'}{C_RESET}")
    dev_model, dev_aid = get_device_hw_info()
    hw_line = f"Device HWID: {dev_model} | ID: {dev_aid}"
    if len(hw_line) > cols - 1:
        print(f"{C_DIM}Device: {C_WHITE}{dev_model}{C_RESET}")
        print(f"{C_DIM}Android ID: {C_WHITE}{dev_aid}{C_RESET}")
    else:
        print(f"{C_DIM}Device HWID: {C_WHITE}{dev_model} | ID: {dev_aid}{C_RESET}")
    if cpu_pct is not None and ram_pct is not None:
        print(f"{C_DIM}CPU: {C_WHITE}{cpu_pct:.2f}%{C_DIM} | RAM: {C_WHITE}{ram_pct:.1f}%{C_RESET}")


def print_menu(cfg):
    clear_screen()
    print_header(cfg)
    cols = get_term_cols()
    W1 = 4
    W2 = max(36, min(48, cols - W1 - 3))
    print(f"{C_YELLOW}⚡ SonNg Rejoin Menu{C_RESET}")
    top = f"┌{'─'*W1}┬{'─'*W2}┐"
    mid = f"├{'─'*W1}┼{'─'*W2}┤"
    bot = f"└{'─'*W1}┴{'─'*W2}┘"

    def _fit(txt, width):
        return (txt[:width - 2] + "..") if len(txt) > width else txt

    def sec(title):
        t = _fit(title, W2 - 1)
        print(f"│{'':^{W1}}│ {C_DIM}{t:<{W2-1}}{C_RESET}│")

    def row(num, text, color=C_GREEN):
        t = _fit(text, W2 - 1)
        print(f"│ {C_PURPLE}{str(num):<{W1-1}}{C_RESET}│ {color}{t:<{W2-1}}{C_RESET}│")

    print(top)
    sec("— Auto Rejoin —")
    row(1, "Start auto rejoin")
    row(2, "Start auto rejoin with bypass")
    print(mid)
    sec("— Server Setup —")
    row(3, "Select packages & assign server link")
    row(4, "List selected packages")
    row(5, "Auto-select all Roblox packages with one link")
    print(mid)
    sec("— Tabs —")
    row(6, "Open all Roblox tabs")
    print(mid)
    sec("— Account / Cookie —")
    row(7, "Login via cookie")
    row(8, "Logout Roblox")
    row(9, "Fix login cookie (copy from existing package)")
    row(10, "Export cookies from packages")
    print(mid)
    sec("— System —")
    row(11, "Set Android ID")
    row(12, "Download APK from GoFile")
    print(mid)
    row(13, "⚙ Configuration", C_YELLOW)
    row(14, "Exit", C_RED)
    print(bot)
    pj_delay = int(cfg.get("post_join_delay_sec", 15))
    lp_tag = "LowPop" if cfg.get("low_pop_server", False) else "Std"
    footer = f"Game: PS99 ({cfg.get('default_place_id', PS99_PLACE_ID)}) | {lp_tag} | Joined+{pj_delay}s"
    print(f"{C_DIM}{_fit(footer, cols - 1)}{C_RESET}")


# ==============================================================================
# AUTO REJOIN ENGINE (STRICT 1-TAB-JOINED + POST-JOIN DELAY + LOW-POP + ON/OFF)
# ==============================================================================
def _make_initial_tab_state(now, idx, stagger, strict_joined_gate=True, enabled=True):
    if not enabled:
        init_status = "Disabled (OFF)"
        init_color = C_DIM
        init_next_at = now + 999999.0
    elif strict_joined_gate:
        init_status = "Initializing" if idx == 0 else "Queued (waiting prev Joined)..."
        init_color = C_YELLOW
        init_next_at = now if idx == 0 else now + 999999.0
    else:
        init_status = "Initializing" if idx == 0 else f"Waiting turn to launch ({idx * stagger}s)..."
        init_color = C_YELLOW
        init_next_at = now + (idx * stagger)

    return {
        "status": init_status,
        "color": init_color,
        "next_launch_at": init_next_at,
        "launched_at": 0.0,
        "joined_at": 0.0,
        "last_force_kill": now,
        "was_running": False,
        "session_hb_seen": False,
        "session_world_ready": False,
        "last_seen_hb_ts": 0,
        "timeout_strikes": 0,
        "launch_fail_count": 0,
        "crash_timestamps": [],
        "no_hb_warned": False,
        "pid_missing_since": 0.0,
        "launch_pid_starttime": 0,
        "boot_confirmed": False,
        "stuck_restarted": False,
    }


def _find_blocking_earlier_tab(pkg_list, current_pkg, state, pids, strict_joined_gate, now, post_join_delay_sec, pkg_map=None):
    if not strict_joined_gate:
        return None, ""
    for other_p in pkg_list:
        if other_p == current_pkg:
            break
        if pkg_map is not None and not is_tab_enabled(pkg_map, other_p):
            continue
        st_o = state.get(other_p)
        if not st_o:
            continue
        if st_o.get("status") == "Blocked":
            continue
        if not st_o.get("session_world_ready"):
            return other_p, "unjoined"
        if other_p not in pids:
            return other_p, "unjoined"
        joined_at = float(st_o.get("joined_at", 0.0))
        if joined_at > 0.0 and post_join_delay_sec > 0.0:
            rem = post_join_delay_sec - (now - joined_at)
            if rem > 0.0:
                return other_p, f"delay:{int(rem + 0.999)}s"
    return None, ""


def run_auto_rejoin(cfg, pkg_map, bypass=False):
    protect_termux_from_oom()

    pkg_map, removed_init, added_init = sync_package_map(cfg, pkg_map, allow_auto_add=True)
    if not pkg_map:
        print(f"{C_RED}[✗] No Roblox packages found on device!{C_RESET}")
        input("Press Enter to return...")
        return

    try:
        raw_min = input(f"{C_WHITE}Enter force rejoin/kill Roblox interval in minutes (0 = off): {C_RESET}").strip()
        force_kill_min = int(raw_min) if raw_min.isdigit() else 0
    except Exception:
        force_kill_min = 0

    enabled_pkgs = [p for p in sorted(pkg_map.keys()) if is_tab_enabled(pkg_map, p)]
    dirs_ok, rep_init, ok_init, dl_errs = 0, 0, 0, []
    removed_headless_init = 0
    if cfg.get("auto_deploy_lua", True) and enabled_pkgs:
        dirs_ok, rep_init, ok_init, dl_errs = verify_and_repair_autoexecute(
            enabled_pkgs, force_rewrite=True, cfg=cfg, force_download=True
        )
    else:
        removed_headless_init = cleanup_headless_lua(list(pkg_map.keys()))

    post_join_delay_sec = max(0.0, float(cfg.get("post_join_delay_sec", 15)))
    low_pop_enabled = bool(cfg.get("low_pop_server", False))
    low_pop_cache_sec = max(5.0, float(cfg.get("low_pop_cache_sec", 20)))
    print(
        f"{C_WHITE}Starting Joined-gated auto rejoin ({len(enabled_pkgs)}/{len(pkg_map)} tab ON, "
        f"post-join {int(post_join_delay_sec)}s, low-pop {'ON' if low_pop_enabled else 'OFF'})...{C_RESET}"
    )
    time.sleep(0.5)

    mon = SystemMonitor()
    mon.get_cpu_ram()

    pkg_list = sorted(pkg_map.keys())
    state = {}
    now = time.time()
    stagger = max(12, int(cfg.get("stagger_delay_sec", 35)))
    strict_joined_gate = bool(cfg.get("strict_joined_gate", True))
    joined_wait_timeout_sec = max(60.0, float(cfg.get("joined_wait_timeout_sec", 180)))

    enabled_order = 0
    for p in pkg_list:
        uname, uid = extract_account_info(p)
        if uname != "Unknown":
            pkg_map[p]["username"] = uname
        if uid:
            pkg_map[p]["user_id"] = uid
        tab_on = is_tab_enabled(pkg_map, p)
        state[p] = _make_initial_tab_state(
            now, enabled_order if tab_on else 99, stagger,
            strict_joined_gate=strict_joined_gate, enabled=tab_on
        )
        if tab_on:
            enabled_order += 1

    logs = [
        "Pre-checking captcha for all accounts...",
        "Starting captcha thread...",
        "[captcha] No valid solver URLs configured - third-party sending disabled.",
        f"Hold Delta Mode: {cfg.get('hold_delta_mode', 'auto')}",
        f"[Gate] Joined Gate: {'ON' if strict_joined_gate else 'OFF'} | Delay: {int(post_join_delay_sec)}s | LowPop: {'ON' if low_pop_enabled else 'OFF'}.",
    ]
    if cfg.get("auto_deploy_lua", True):
        logs.append(f"[Lua] Synced {rep_init + ok_init} file(s) -> {dirs_ok} Autoexecute dir(s).")
        for err_m in dl_errs[:3]:
            logs.append(f"[Lua Warn] {err_m}")
    elif removed_headless_init > 0:
        logs.append(f"[Lua] Removed {removed_headless_init} {HEADLESS_LUA_FILE} file(s) (Headless OFF).")
    if removed_init:
        logs.append(f"[Sync] Removed uninstalled package(s): {', '.join(removed_init)}")
    if added_init:
        logs.append(f"[Sync] Auto-detected package(s): {', '.join(added_init)}")

    log_lock = threading.Lock()

    def add_log(msg):
        with log_lock:
            logs.append(msg)
            if len(logs) > 12:
                logs.pop(0)

    running = True

    def _sig_handler(sig, frame):
        nonlocal running
        running = False

    old_sigint = signal.signal(signal.SIGINT, _sig_handler)
    old_sigterm = signal.signal(signal.SIGTERM, _sig_handler)

    check_ui_time = max(90, int(cfg.get("check_ui_time", 180)))
    boot_grace_sec = max(60, int(cfg.get("boot_grace_sec", 130)))
    boot_settle_sec = max(25, int(cfg.get("boot_settle_sec", 50)))
    crash_cooldown_sec = max(10, int(cfg.get("crash_cooldown_sec", 18)))
    hb_timeout = max(120, int(cfg.get("heartbeat_timeout_sec", 180)))
    loop_sleep = max(3, int(cfg.get("loop_interval_sec", 5)))
    sync_interval = max(10, int(cfg.get("sync_interval_sec", 15)))
    autoexec_audit_sec = max(8, int(cfg.get("autoexec_audit_sec", 12)))
    ram_pause = float(cfg.get("ram_pause_threshold", 90.0))
    ram_kill = float(cfg.get("ram_kill_threshold", 96.0))
    crash_verify_sec = max(2.0, float(cfg.get("crash_verify_sec", 3)))
    blocked_set = set(cfg.get("blocked_accounts", []))

    coordinator = LaunchCoordinator(
        boot_confirm_sec=float(cfg.get("boot_confirm_sec", 14)),
        strict_joined_gate=strict_joined_gate,
        post_join_delay_sec=post_join_delay_sec,
    )

    last_sync_at = now
    last_autoexec_audit_at = now
    last_cache_drop_at = 0.0
    last_global_restart_at = 0.0
    global_restart_gap_sec = 30.0

    def _gate_holder(pids_snapshot, exclude_pkg=None):
        return coordinator.blocking_pkg(
            state, pids_snapshot, time.time(), boot_settle_sec, joined_wait_timeout_sec,
            pkg_map=pkg_map, exclude_pkg=exclude_pkg, pkg_order=pkg_list
        )

    try:
        while running:
            now = time.time()
            post_join_delay_sec = max(0.0, float(cfg.get("post_join_delay_sec", 15)))
            coordinator.post_join_delay_sec = post_join_delay_sec
            low_pop_enabled = bool(cfg.get("low_pop_server", False))
            low_pop_cache_sec = max(5.0, float(cfg.get("low_pop_cache_sec", 20)))

            if (now - last_autoexec_audit_at) >= autoexec_audit_sec:
                last_autoexec_audit_at = now
                if cfg.get("auto_deploy_lua", True):
                    active_for_audit = [p for p in pkg_list if is_tab_enabled(pkg_map, p)]
                    if active_for_audit:
                        d_cnt, rep_cnt, _, _ = verify_and_repair_autoexecute(
                            active_for_audit, force_rewrite=False, cfg=cfg, force_download=False
                        )
                        if rep_cnt > 0:
                            add_log(f"[Autoexec] Restored {rep_cnt} Lua file(s) into {d_cnt} dir(s).")
                else:
                    rm_cnt = cleanup_headless_lua(pkg_list)
                    if rm_cnt > 0:
                        add_log(f"[Autoexec] Removed {rm_cnt} {HEADLESS_LUA_FILE} file(s).")

            if (now - last_sync_at) >= sync_interval:
                last_sync_at = now
                pkg_map, rem_pkgs, add_pkgs = sync_package_map(cfg, pkg_map, allow_auto_add=True)
                for rp in rem_pkgs:
                    state.pop(rp, None)
                    add_log(f"[Sync] Auto-removed uninstalled app: {rp}")
                for ap in add_pkgs:
                    uname, uid = extract_account_info(ap)
                    if uname != "Unknown":
                        pkg_map[ap]["username"] = uname
                    if uid:
                        pkg_map[ap]["user_id"] = uid
                    tab_on = is_tab_enabled(pkg_map, ap)
                    state[ap] = _make_initial_tab_state(
                        now, 99, stagger, strict_joined_gate=strict_joined_gate, enabled=tab_on
                    )
                    state[ap]["next_launch_at"] = time.time() + stagger
                    if tab_on and cfg.get("auto_deploy_lua", True):
                        verify_and_repair_autoexecute([ap], force_rewrite=True, cfg=cfg, force_download=False)
                    elif not cfg.get("auto_deploy_lua", True):
                        cleanup_headless_lua([ap])
                    add_log(f"[Sync] Auto-added new Roblox app: {ap}")
                pkg_list = sorted(pkg_map.keys())
                if not pkg_list:
                    add_log("[Sync] Waiting for Roblox packages to be installed...")

            cpu_pct, ram_pct = mon.get_cpu_ram()
            pids = get_running_pids(pkg_list)
            shield_running_roblox_pids(pids)
            hb_by_uid, hb_by_user = read_all_heartbeats(pkg_list)

            if mon.sys_ram_pct >= ram_kill and (now - last_cache_drop_at) > 35:
                relieve_system_memory()
                last_cache_drop_at = now

            tick_gate_block = None

            for p in pkg_list:
                if p not in state:
                    continue
                info = pkg_map[p]
                st = state[p]
                uname = info.get("username", "Unknown")
                uid = str(info.get("user_id", ""))

                if not is_tab_enabled(pkg_map, p):
                    st["was_running"] = False
                    st["session_hb_seen"] = False
                    st["session_world_ready"] = False
                    st["joined_at"] = 0.0
                    st["boot_confirmed"] = False
                    st["pid_missing_since"] = 0.0
                    st["status"] = "Disabled (OFF)"
                    st["color"] = C_DIM
                    continue

                if cfg.get("auto_block") and (uname in blocked_set or uid in blocked_set or p in blocked_set):
                    st["status"] = "Blocked"
                    st["color"] = C_RED
                    continue

                hb = None
                if uid and uid in hb_by_uid:
                    hb = hb_by_uid[uid]
                elif uname != "Unknown" and uname.lower() in hb_by_user:
                    hb = hb_by_user[uname.lower()]

                if hb:
                    if hb.get("username"):
                        uname = hb["username"]
                        info["username"] = uname
                    if hb.get("user_id"):
                        uid = str(hb["user_id"])
                        info["user_id"] = uid

                pid = pids.get(p)
                cur_start = None
                if pid:
                    _pp, cur_start = get_pkg_pid_starttime(p)

                if (
                    force_kill_min > 0
                    and pid
                    and not _gate_holder(pids, exclude_pkg=p)
                    and (now - last_global_restart_at) >= global_restart_gap_sec
                    and (now - st["last_force_kill"]) >= (force_kill_min * 60)
                ):
                    last_global_restart_at = now
                    force_stop_package(p)
                    st["was_running"] = False
                    st["session_hb_seen"] = False
                    st["session_world_ready"] = False
                    st["joined_at"] = 0.0
                    st["boot_confirmed"] = False
                    st["launch_pid_starttime"] = 0
                    st["pid_missing_since"] = now
                    st["last_seen_hb_ts"] = 0
                    st["last_force_kill"] = now
                    st["launched_at"] = 0.0
                    st["no_hb_warned"] = False
                    st["next_launch_at"] = now + crash_cooldown_sec
                    st["status"] = f"Scheduled restart ({crash_cooldown_sec}s)..."
                    st["color"] = C_YELLOW
                    tick_gate_block = p
                    continue

                if not pid:
                    st["boot_confirmed"] = False
                    st["session_world_ready"] = False
                    st["joined_at"] = 0.0
                    if st["was_running"]:
                        if st["pid_missing_since"] == 0.0:
                            st["pid_missing_since"] = now
                            st["status"] = "Process exited - verifying..."
                            st["color"] = C_YELLOW
                            continue
                        if (now - st["pid_missing_since"]) < crash_verify_sec:
                            st["status"] = f"Verifying exit ({int(crash_verify_sec - (now - st['pid_missing_since']) + 1)}s)..."
                            st["color"] = C_YELLOW
                            continue

                        st["pid_missing_since"] = 0.0
                        st["was_running"] = False
                        st["session_hb_seen"] = False
                        st["session_world_ready"] = False
                        st["joined_at"] = 0.0
                        st["last_seen_hb_ts"] = 0
                        st["launched_at"] = 0.0
                        st["no_hb_warned"] = False
                        st["crash_timestamps"] = [t for t in st["crash_timestamps"] if (now - t) < 240]
                        st["crash_timestamps"].append(now)
                        crashes_recent = len(st["crash_timestamps"])
                        cooldown = crash_cooldown_sec if crashes_recent < 2 else min(75, crash_cooldown_sec * crashes_recent)
                        st["next_launch_at"] = now + cooldown
                        st["status"] = f"Crashed - Cooldown ({cooldown}s)..."
                        st["color"] = C_YELLOW
                        if cfg.get("auto_clear_cache_on_crash", True) and crashes_recent >= 2:
                            clear_package_transient_cache(p)
                            add_log(f"[Recover] {p} crashed x{crashes_recent} -> cleared cache, wait {cooldown}s.")
                        else:
                            add_log(f"[Recover] {p} crashed/exited -> waiting {cooldown}s before clean rejoin.")
                        continue

                    earlier_pkg, earlier_reason = _find_blocking_earlier_tab(
                        pkg_list, p, state, pids, strict_joined_gate, now, post_join_delay_sec, pkg_map=pkg_map
                    )
                    if earlier_pkg:
                        if earlier_reason.startswith("delay:"):
                            rem_s = earlier_reason.split(":", 1)[1]
                            st["status"] = f"After {earlier_pkg[:8]} join ({rem_s})..."
                        else:
                            st["status"] = f"Wait {earlier_pkg[:10]} Joined..."
                        st["color"] = C_YELLOW
                        continue

                    if not strict_joined_gate and now < st["next_launch_at"]:
                        rem = int(st["next_launch_at"] - now)
                        if st["launch_fail_count"] > 0:
                            st["status"] = f"Launch failed - Retry ({rem}s)..."
                        elif st["crash_timestamps"]:
                            st["status"] = f"Crashed - Cooldown ({rem}s)..."
                        else:
                            st["status"] = f"Waiting turn to launch ({rem}s)..."
                        st["color"] = C_YELLOW
                    elif strict_joined_gate and st["launch_fail_count"] > 0 and now < st["next_launch_at"]:
                        rem = int(st["next_launch_at"] - now)
                        st["status"] = f"Launch failed - Retry ({rem}s)..."
                        st["color"] = C_YELLOW
                    else:
                        holder = (tick_gate_block if tick_gate_block != p else None) or _gate_holder(pids, exclude_pkg=p)
                        if coordinator.any_launch_in_flight():
                            st["status"] = "Queue holding (launch in progress)..."
                            st["color"] = C_YELLOW
                        elif holder:
                            st["status"] = f"Wait {holder[:10]} Joined..."
                            st["color"] = C_YELLOW
                        elif mon.sys_ram_pct >= ram_pause:
                            if (now - last_cache_drop_at) > 25:
                                relieve_system_memory()
                                last_cache_drop_at = now
                            st["status"] = f"SysRAM {mon.sys_ram_pct:.1f}% - Waiting..."
                            st["color"] = C_YELLOW
                        else:
                            if not is_package_actually_installed(p):
                                last_sync_at = 0.0
                                st["status"] = "Uninstalled - Removing..."
                                st["color"] = C_RED
                                continue

                            if mon.sys_ram_pct >= 74.0 and (now - last_cache_drop_at) > 20:
                                relieve_system_memory()
                                last_cache_drop_at = now

                            if cfg.get("auto_deploy_lua", True):
                                verify_and_repair_autoexecute([p], force_rewrite=False, cfg=cfg, force_download=False)
                            else:
                                cleanup_headless_lua([p])

                            st["status"] = "Initializing"
                            st["color"] = C_YELLOW

                            if not coordinator.begin_launch(p):
                                st["status"] = "Queue holding (launch lock busy)..."
                                st["color"] = C_YELLOW
                                continue

                            try:
                                wait_pkg_fully_dead(p, 5.0)
                                base_uri = info.get("launch_uri") or cfg.get("active_launch_uri") or f"roblox://placeId={cfg.get('default_place_id', PS99_PLACE_ID)}"
                                target_pid = info.get("place_id") or cfg.get("default_place_id", PS99_PLACE_ID)
                                eff_uri, srv_note = build_effective_launch_uri(
                                    base_uri, target_pid, low_pop=low_pop_enabled, cache_sec=low_pop_cache_sec
                                )
                                if srv_note:
                                    add_log(f"[Server] {p}: {srv_note}")
                                launched_ok = launch_roblox_package(
                                    p,
                                    eff_uri,
                                    bypass=bypass,
                                    change_face_id=cfg.get("change_acc_face_id", False),
                                )
                                now_after = time.time()
                                _post_pid, _post_start = get_pkg_pid_starttime(p)
                            finally:
                                coordinator.end_launch(p)

                            if launched_ok and _post_pid is not None:
                                st["was_running"] = True
                                st["session_hb_seen"] = False
                                st["session_world_ready"] = False
                                st["joined_at"] = 0.0
                                st["last_seen_hb_ts"] = 0
                                st["launched_at"] = now_after
                                st["last_force_kill"] = now_after
                                st["launch_fail_count"] = 0
                                st["no_hb_warned"] = False
                                st["pid_missing_since"] = 0.0
                                st["boot_confirmed"] = False
                                st["stuck_restarted"] = False
                                st["launch_pid_starttime"] = int(_post_start or 0)
                                add_log(f"[Gate] Launched {p} -> waiting 'Joined' before next tab.")
                                if not strict_joined_gate:
                                    for other_p in pkg_list:
                                        if other_p != p and other_p not in pids:
                                            state[other_p]["next_launch_at"] = max(
                                                state[other_p]["next_launch_at"], now_after + stagger
                                            )
                            else:
                                st["launch_fail_count"] += 1
                                backoff = min(60, 15 * st["launch_fail_count"])
                                st["next_launch_at"] = now_after + backoff
                                st["status"] = f"Launch failed - Retry ({backoff}s)..."
                                st["color"] = C_RED
                                last_sync_at = 0.0
                                add_log(f"[Warn] {p} failed to open (retry in {backoff}s).")
                    continue

                # ================= RUNNING =================
                st["pid_missing_since"] = 0.0
                st["was_running"] = True
                if st["launched_at"] == 0.0:
                    st["launched_at"] = now

                if cur_start and st["launch_pid_starttime"] and cur_start != st["launch_pid_starttime"]:
                    st["launch_pid_starttime"] = cur_start
                    st["launched_at"] = now
                    st["joined_at"] = 0.0
                    st["boot_confirmed"] = False
                    st["session_hb_seen"] = False
                    st["session_world_ready"] = False
                    st["stuck_restarted"] = False

                uptime = now - st["launched_at"]
                if not st["boot_confirmed"] and uptime >= coordinator.boot_confirm_sec:
                    st["boot_confirmed"] = True

                hb_ts = int(hb.get("ts", 0)) if hb else 0
                is_fresh_session_hb = bool(hb and hb_ts >= int(st["launched_at"] - 3))
                hb_age = (now - hb_ts) if is_fresh_session_hb else 999999

                if is_fresh_session_hb and hb_age <= hb_timeout:
                    st["session_hb_seen"] = True
                    st["last_seen_hb_ts"] = hb_ts
                    st["timeout_strikes"] = 0
                    st["no_hb_warned"] = False

                    if hb.get("error_prompt") or hb.get("error_code"):
                        ecode = str(hb.get("error_code") or "Disconnect")
                        st["session_world_ready"] = False
                        st["joined_at"] = 0.0
                        if (now - last_global_restart_at) < global_restart_gap_sec:
                            st["status"] = f"Disc ({ecode}) - Holding..."
                            st["color"] = C_YELLOW
                            continue
                        last_global_restart_at = now
                        if ecode in ("267", "273") and cfg.get("change_accounts"):
                            new_ck = pull_next_unused_cookie(cfg)
                            if new_ck:
                                inject_cookie_to_package(p, new_ck)
                                add_log(f"Switched account cookie for {p} (Err {ecode}).")
                        force_stop_package(p)
                        st["was_running"] = False
                        st["session_hb_seen"] = False
                        st["boot_confirmed"] = False
                        st["launch_pid_starttime"] = 0
                        st["pid_missing_since"] = now
                        st["last_seen_hb_ts"] = 0
                        st["launched_at"] = 0.0
                        st["next_launch_at"] = now + crash_cooldown_sec
                        st["status"] = f"Disconnected ({ecode}) - Cooldown..."
                        st["color"] = C_YELLOW
                        tick_gate_block = p
                        continue

                    if hb.get("world_ready") or hb.get("game_loaded"):
                        if not st["session_world_ready"]:
                            st["session_world_ready"] = True
                            st["joined_at"] = now
                            st["boot_confirmed"] = True
                            if strict_joined_gate and post_join_delay_sec > 0.0:
                                add_log(f"[Joined ✓] {p} Joined -> waiting {int(post_join_delay_sec)}s before next tab.")
                            else:
                                add_log(f"[Joined ✓] {p} confirmed Joined -> next tab unlocked.")
                        rem_delay = max(0.0, post_join_delay_sec - (now - float(st["joined_at"] or now)))
                        if strict_joined_gate and post_join_delay_sec > 0.0 and rem_delay > 0.0:
                            st["status"] = f"Joined (+{int(rem_delay + 0.999)}s)"
                        else:
                            st["status"] = "Joined"
                        st["color"] = C_GREEN
                    else:
                        st["session_world_ready"] = False
                        st["joined_at"] = 0.0
                        st["status"] = f"Loading world ({int(uptime)}s)..."
                        st["color"] = C_YELLOW
                else:
                    st["session_world_ready"] = False
                    st["joined_at"] = 0.0
                    if st["session_hb_seen"] and hb_age > hb_timeout:
                        if (now - last_global_restart_at) < global_restart_gap_sec:
                            st["status"] = f"HB delayed ({int(hb_age)}s) - Holding..."
                            st["color"] = C_YELLOW
                            continue
                        last_global_restart_at = now
                        add_log(f"[Freeze] {p} heartbeat froze > {hb_timeout}s -> restarting cleanly.")
                        force_stop_package(p)
                        st["was_running"] = False
                        st["session_hb_seen"] = False
                        st["boot_confirmed"] = False
                        st["launch_pid_starttime"] = 0
                        st["pid_missing_since"] = now
                        st["last_seen_hb_ts"] = 0
                        st["launched_at"] = 0.0
                        st["next_launch_at"] = now + crash_cooldown_sec
                        st["status"] = f"Frozen - Cooldown ({crash_cooldown_sec}s)..."
                        st["color"] = C_YELLOW
                        tick_gate_block = p
                    elif strict_joined_gate and uptime >= joined_wait_timeout_sec and not st["stuck_restarted"]:
                        if (now - last_global_restart_at) < global_restart_gap_sec:
                            st["status"] = "Gate timeout - Holding..."
                            st["color"] = C_YELLOW
                            continue
                        last_global_restart_at = now
                        st["stuck_restarted"] = True
                        if cfg.get("auto_deploy_lua", True):
                            verify_and_repair_autoexecute([p], force_rewrite=True, cfg=cfg, force_download=True)
                        add_log(f"[Gate Timeout] {p} not Joined in {int(joined_wait_timeout_sec)}s -> restarting tab.")
                        force_stop_package(p)
                        st["was_running"] = False
                        st["session_hb_seen"] = False
                        st["boot_confirmed"] = False
                        st["launch_pid_starttime"] = 0
                        st["pid_missing_since"] = now
                        st["last_seen_hb_ts"] = 0
                        st["launched_at"] = 0.0
                        st["next_launch_at"] = now + crash_cooldown_sec
                        st["status"] = f"Stuck timeout - Retry ({crash_cooldown_sec}s)..."
                        st["color"] = C_YELLOW
                        tick_gate_block = p
                    elif uptime <= max(boot_grace_sec, check_ui_time):
                        st["status"] = f"Initializing ({int(uptime)}s)..."
                        st["color"] = C_YELLOW
                    else:
                        if cfg.get("auto_deploy_lua", True):
                            verify_and_repair_autoexecute([p], force_rewrite=True, cfg=cfg, force_download=True)

                        st["timeout_strikes"] += 1
                        if st["timeout_strikes"] == 1:
                            if (now - last_global_restart_at) < global_restart_gap_sec:
                                st["status"] = "UI timeout - Holding..."
                                st["color"] = C_YELLOW
                                continue
                            last_global_restart_at = now
                            ident = uid if uid else p
                            add_log(f"Executor did not load within {check_ui_time}s for {ident} -> re-imported Lua & restarting once.")
                            force_stop_package(p)
                            st["was_running"] = False
                            st["session_hb_seen"] = False
                            st["boot_confirmed"] = False
                            st["launch_pid_starttime"] = 0
                            st["pid_missing_since"] = now
                            st["last_seen_hb_ts"] = 0
                            st["launched_at"] = 0.0
                            st["next_launch_at"] = now + crash_cooldown_sec
                            st["status"] = f"Re-importing Lua ({crash_cooldown_sec}s)..."
                            st["color"] = C_YELLOW
                            tick_gate_block = p
                        else:
                            if not st["no_hb_warned"]:
                                st["no_hb_warned"] = True
                                add_log(f"[Guard] {p} running without bridge HB (keeping alive, no spam-rejoin).")
                            st["status"] = "Running (No Bridge HB)"
                            st["color"] = C_CYAN

            clear_screen()
            print_header(cfg, cpu_pct, ram_pct)

            t_cols = get_term_cols()
            if t_cols >= 71:
                c1, c2, c3 = 18, 15, 34
            else:
                avail = max(38, t_cols - 4)
                c1 = max(11, int(avail * 0.28))
                c2 = max(10, int(avail * 0.24))
                c3 = max(15, avail - c1 - c2)
            print(f"┌{'─'*c1}┬{'─'*c2}┬{'─'*c3}┐")
            print(f"│ {C_PURPLE}{'Package':<{c1-1}}{C_RESET}│ {C_PURPLE}{'Username':<{c2-1}}{C_RESET}│ {C_PURPLE}{'Status':<{c3-1}}{C_RESET}│")
            print(f"├{'─'*c1}┼{'─'*c2}┼{'─'*c3}┤")
            for p in pkg_list:
                if p not in state:
                    continue
                info = pkg_map[p]
                st = state[p]
                p_disp = (p[:10] + "...") if len(p) > 13 else p
                u_disp = mask_name(info.get("username", "Unknown"), cfg.get("mask_usernames", True))
                u_disp = (u_disp[:c2-3] + "..") if len(u_disp) > c2 - 2 else u_disp
                s_disp = (st["status"][:c3-3] + "..") if len(st["status"]) > c3 - 2 else st["status"]
                print(f"│ {C_CYAN}{p_disp:<{c1-1}}{C_RESET}│ {C_GREEN}{u_disp:<{c2-1}}{C_RESET}│ {st['color']}{s_disp:<{c3-1}}{C_RESET}│")
            print(f"└{'─'*c1}┴{'─'*c2}┴{'─'*c3}┘")

            with log_lock:
                recent_logs = list(logs[-10:])
            for line in recent_logs:
                color = C_YELLOW if ("did not load" in line or "captcha" in line or "[Warn]" in line or "Timeout" in line or "Lua Warn" in line) else C_CYAN
                print(f"{color}{line}{C_RESET}")

            for _ in range(loop_sleep * 2):
                if not running:
                    break
                time.sleep(0.5)

    finally:
        signal.signal(signal.SIGINT, old_sigint)
        signal.signal(signal.SIGTERM, old_sigterm)
        atomic_write_json(PACKAGES_PATH, pkg_map)
        print(f"\n{C_YELLOW}[!] Stopped Auto Rejoin cleanly.{C_RESET}")
        time.sleep(0.8)


# ==============================================================================
# INTERACTIVE MENU HANDLERS (OPTIONS 3 TO 14)
# ==============================================================================
def option_select_packages_and_link(cfg, pkg_map):
    clear_screen()
    print_header(cfg)
    pkgs = get_installed_roblox_packages()
    if not pkgs:
        print(f"{C_RED}[✗] No Roblox packages found!{C_RESET}")
        input("Press Enter to return...")
        return pkg_map

    print(f"\n{C_CYAN}Installed Roblox Packages:{C_RESET}")
    for i, p in enumerate(pkgs, 1):
        uname, _ = extract_account_info(p)
        print(f"  {C_PURPLE}[{i}]{C_RESET} {C_WHITE}{p}{C_RESET} ({C_GREEN}{uname}{C_RESET})")

    sel = input(f"\n{C_WHITE}Select package numbers (e.g. 1,2,3 or 'all'): {C_RESET}").strip().lower()
    chosen = pkgs if (sel == "all" or sel == "") else [
        pkgs[int(tok.strip()) - 1] for tok in sel.split(",")
        if tok.strip().isdigit() and 1 <= int(tok.strip()) <= len(pkgs)
    ]
    if not chosen:
        print(f"{C_RED}[✗] No valid packages selected.{C_RESET}")
        input("Press Enter to return...")
        return pkg_map

    default_pid = cfg.get("default_place_id", PS99_PLACE_ID)
    raw_link = input(
        f"{C_WHITE}Enter Private Server link or Place ID [Enter = Pet Sim 99 ({default_pid})]: {C_RESET}"
    ).strip()
    place_id, launch_uri, label = parse_server_target(raw_link, default_pid)
    cfg["active_launch_uri"] = launch_uri
    cfg["active_label"] = label
    atomic_write_json(CONFIG_PATH, cfg)

    live_set = set(pkgs)
    new_map = {p: info for p, info in pkg_map.items() if p in live_set}
    for p in chosen:
        uname, uid = extract_account_info(p)
        prev_enabled = new_map.get(p, {}).get("enabled", True)
        new_map[p] = {
            "package": p,
            "username": uname,
            "user_id": uid,
            "place_id": place_id,
            "launch_uri": launch_uri,
            "label": label,
            "enabled": bool(prev_enabled),
        }
    atomic_write_json(PACKAGES_PATH, new_map)
    print(f"{C_GREEN}[✓] Saved {len(chosen)} package(s) -> {label}{C_RESET}")
    input("Press Enter to return...")
    return new_map


def option_list_selected(cfg, pkg_map):
    clear_screen()
    print_header(cfg)
    pkg_map, removed, _ = sync_package_map(cfg, pkg_map, allow_auto_add=False)
    if removed:
        print(f"{C_YELLOW}[Sync] Auto-cleaned uninstalled package(s): {', '.join(removed)}{C_RESET}")
    print(f"\n{C_YELLOW}Selected Packages ({len(pkg_map)}):{C_RESET}")
    if not pkg_map:
        print(f"{C_DIM}  (None configured yet. Use Option 3 or 5){C_RESET}")
    else:
        for i, (p, info) in enumerate(sorted(pkg_map.items()), 1):
            ck = read_cookie_from_package(p)
            ck_stat = f"{C_GREEN}Cookie OK{C_RESET}" if ck else f"{C_RED}No Cookie{C_RESET}"
            en_stat = f"{C_GREEN}ON{C_RESET}" if info.get("enabled", True) else f"{C_RED}OFF{C_RESET}"
            print(f"  {C_PURPLE}[{i}]{C_RESET} [{en_stat}] {C_CYAN}{p}{C_RESET} | User: {C_GREEN}{info.get('username','Unknown')}{C_RESET} | {C_WHITE}{info.get('label','Pet Sim 99')}{C_RESET} | {ck_stat}")
    input("\nPress Enter to return...")


def option_auto_select_all(cfg):
    clear_screen()
    print_header(cfg)
    pkgs = get_installed_roblox_packages()
    if not pkgs:
        print(f"{C_RED}[✗] No Roblox packages found!{C_RESET}")
        input("Press Enter to return...")
        return {}

    default_pid = cfg.get("default_place_id", PS99_PLACE_ID)
    raw_link = input(
        f"\n{C_WHITE}Enter Server Link / Place ID for ALL {len(pkgs)} tabs [Enter = Pet Sim 99 ({default_pid})]: {C_RESET}"
    ).strip()
    place_id, launch_uri, label = parse_server_target(raw_link, default_pid)
    cfg["active_launch_uri"] = launch_uri
    cfg["active_label"] = label
    atomic_write_json(CONFIG_PATH, cfg)

    old_map = load_json(PACKAGES_PATH, {})
    new_map = {}
    for p in pkgs:
        uname, uid = extract_account_info(p)
        prev_enabled = old_map.get(p, {}).get("enabled", True) if isinstance(old_map, dict) else True
        new_map[p] = {
            "package": p,
            "username": uname,
            "user_id": uid,
            "place_id": place_id,
            "launch_uri": launch_uri,
            "label": label,
            "enabled": bool(prev_enabled),
        }
    atomic_write_json(PACKAGES_PATH, new_map)
    print(f"{C_GREEN}[✓] Auto-selected all {len(new_map)} Roblox package(s) -> {label}{C_RESET}")
    input("Press Enter to return...")
    return new_map


def option_open_all_tabs(cfg, pkg_map):
    clear_screen()
    print_header(cfg)
    pkg_map, _, _ = sync_package_map(cfg, pkg_map, allow_auto_add=True)
    all_pkgs = sorted(pkg_map.keys()) if pkg_map else get_installed_roblox_packages()
    pkgs = [p for p in all_pkgs if is_tab_enabled(pkg_map, p)]
    if not pkgs:
        print(f"{C_RED}[✗] No enabled Roblox packages found! (Check Option 13 -> Toggle tabs){C_RESET}")
        input("Press Enter to return...")
        return

    if cfg.get("auto_deploy_lua", True):
        d_cnt, rep, ok, errs = verify_and_repair_autoexecute(pkgs, force_rewrite=True, cfg=cfg, force_download=True)
        print(f"{C_CYAN}[Lua] Synced {rep + ok} file(s) into {d_cnt} Autoexecute folder(s).{C_RESET}")
        for e in errs:
            print(f"{C_YELLOW}  [!] {e}{C_RESET}")
    else:
        rm_cnt = cleanup_headless_lua(all_pkgs)
        if rm_cnt > 0:
            print(f"{C_CYAN}[Lua] Removed {rm_cnt} {HEADLESS_LUA_FILE} file(s) (Headless OFF).{C_RESET}")

    delay = max(5, int(cfg.get("stagger_delay_sec", 35)))
    default_pid = cfg.get("default_place_id", PS99_PLACE_ID)
    low_pop_on = bool(cfg.get("low_pop_server", False))
    low_pop_ttl = max(5.0, float(cfg.get("low_pop_cache_sec", 20)))
    print(f"\n{C_CYAN}Opening {len(pkgs)} enabled tab(s) with {delay}s stagger delay...{C_RESET}")
    for i, p in enumerate(pkgs, 1):
        relieve_system_memory()
        p_info = pkg_map.get(p, {})
        base_uri = p_info.get("launch_uri", f"roblox://placeId={default_pid}")
        p_pid = p_info.get("place_id", default_pid)
        uri, srv_note = build_effective_launch_uri(base_uri, p_pid, low_pop=low_pop_on, cache_sec=low_pop_ttl)
        extra_info = f" ({srv_note})" if srv_note else ""
        print(f"  [{i}/{len(pkgs)}] Opening {C_GREEN}{p}{C_RESET} -> {uri}{extra_info}")
        ok = launch_roblox_package(
            p,
            uri,
            bypass=False,
            change_face_id=cfg.get("change_acc_face_id", False),
        )
        if not ok:
            print(f"  {C_RED}[!] {p} failed to open - skipping without delay.{C_RESET}")
            continue
        shield_running_roblox_pids(get_running_pids(pkgs))
        if i < len(pkgs):
            time.sleep(delay)
    print(f"{C_GREEN}[✓] All enabled Roblox tabs opened.{C_RESET}")
    input("Press Enter to return...")


def option_login_cookie(cfg):
    clear_screen()
    print_header(cfg)
    pkgs = get_installed_roblox_packages()
    if not pkgs:
        print(f"{C_RED}[✗] No Roblox packages found!{C_RESET}")
        input("Press Enter to return...")
        return

    cookie_file = _ensure_cookie_input_file()
    print(f"\n{C_YELLOW}[i] File dan cookie da san sang: {C_WHITE}{cookie_file}{C_RESET}")
    print(f"{C_DIM}    Mo file tren de dan cookie (moi dong 1 cookie), luu lai roi chon [F].{C_RESET}")

    print(f"\n{C_CYAN}Available Packages:{C_RESET}")
    for i, p in enumerate(pkgs, 1):
        print(f"  {C_PURPLE}[{i}]{C_RESET} {p}")
    print(f"  {C_PURPLE}[F]{C_RESET} Import from {cookie_file} (1 cookie per tab)")
    if os.path.exists(COOKIES_POOL_PATH):
        print(f"  {C_PURPLE}[B]{C_RESET} Bulk import from {COOKIES_POOL_PATH}")

    choice = input(f"\n{C_WHITE}Choose package number, 'F', or 'B': {C_RESET}").strip().upper()
    if choice in ("F", "B"):
        src_pool = cookie_file if choice == "F" else COOKIES_POOL_PATH
        if not os.path.exists(src_pool):
            print(f"{C_RED}[✗] File not found: {src_pool}{C_RESET}")
            input("Press Enter to return...")
            return
        with open(src_pool, "r", encoding="utf-8", errors="ignore") as f:
            lines = [
                ln.strip() for ln in f
                if ln.strip() and not ln.strip().startswith("#")
            ]
        if not lines:
            print(f"{C_YELLOW}[!] Chua co cookie nao trong {src_pool}. Hay dan cookie vao file roi thu lai.{C_RESET}")
            input("Press Enter to return...")
            return
        for p, ck in zip(pkgs, lines):
            ok, msg = inject_cookie_to_package(p, ck)
            print(f"  {p}: {C_GREEN if ok else C_RED}{msg}{C_RESET}")
    elif choice.isdigit() and 1 <= int(choice) <= len(pkgs):
        target_pkg = pkgs[int(choice) - 1]
        ck = input(f"{C_WHITE}Paste .ROBLOSECURITY cookie (or Enter to read line 1 of cookies_input.txt): {C_RESET}").strip()
        if not ck and os.path.exists(cookie_file):
            with open(cookie_file, "r", encoding="utf-8", errors="ignore") as f:
                file_lines = [
                    ln.strip() for ln in f
                    if ln.strip() and not ln.strip().startswith("#")
                ]
            ck = file_lines[0] if file_lines else ""
        ok, msg = inject_cookie_to_package(target_pkg, ck)
        print(f"  {target_pkg}: {C_GREEN if ok else C_RED}{msg}{C_RESET}")
    else:
        print(f"{C_RED}[✗] Invalid choice.{C_RESET}")
    input("Press Enter to return...")


def option_logout_roblox(cfg):
    clear_screen()
    print_header(cfg)
    pkgs = get_installed_roblox_packages()
    for i, p in enumerate(pkgs, 1):
        print(f"  {C_PURPLE}[{i}]{C_RESET} {p}")
    sel = input(f"\n{C_WHITE}Select package numbers to logout (e.g. 1,2 or 'all'): {C_RESET}").strip().lower()
    targets = pkgs if sel == "all" else [
        pkgs[int(x) - 1] for x in sel.split(",") if x.strip().isdigit() and 1 <= int(x.strip()) <= len(pkgs)
    ]
    for p in targets:
        force_stop_package(p)
        for rel in [
            "app_webview/Default/Cookies",
            "app_webview/Default/Cookies-journal",
            "app_webview/Default/Network/Cookies",
            "app_webview/Default/Network/Cookies-journal",
            "app_webview/Default/Local Storage",
        ]:
            fp = f"{get_pkg_data_dir(p)}/{rel}"
            try:
                if os.path.isdir(fp):
                    shutil.rmtree(fp, ignore_errors=True)
                elif os.path.exists(fp):
                    os.remove(fp)
            except Exception:
                pass
        print(f"  {C_GREEN}[✓] Logged out {p}{C_RESET}")
    input("Press Enter to return...")


def option_fix_login_cookie(cfg):
    clear_screen()
    print_header(cfg)
    pkgs = get_installed_roblox_packages()
    if len(pkgs) < 2:
        print(f"{C_YELLOW}[!] Need at least 2 Roblox packages to copy login cookie.{C_RESET}")
        input("Press Enter to return...")
        return
    for i, p in enumerate(pkgs, 1):
        uname, _ = extract_account_info(p)
        print(f"  {C_PURPLE}[{i}]{C_RESET} {p} ({uname})")
    src_i = input(f"\n{C_WHITE}Source package number (existing logged-in package): {C_RESET}").strip()
    dst_s = input(f"{C_WHITE}Target package numbers (e.g. 2,3 or 'all'): {C_RESET}").strip().lower()
    if not (src_i.isdigit() and 1 <= int(src_i) <= len(pkgs)):
        print(f"{C_RED}[✗] Invalid source.{C_RESET}")
        input("Press Enter to return...")
        return
    src_pkg = pkgs[int(src_i) - 1]
    targets = [p for p in pkgs if p != src_pkg] if dst_s == "all" else [
        pkgs[int(x) - 1] for x in dst_s.split(",")
        if x.strip().isdigit() and 1 <= int(x.strip()) <= len(pkgs) and pkgs[int(x) - 1] != src_pkg
    ]
    src_db = ""
    for cand in _cookie_db_candidates(src_pkg):
        if os.path.exists(cand):
            src_db = cand
            break
    if not src_db:
        print(f"{C_RED}[✗] Source package has no Cookies file!{C_RESET}")
        input("Press Enter to return...")
        return

    for dst_pkg in targets:
        force_stop_package(dst_pkg)
        for dst_db in _cookie_db_candidates(dst_pkg):
            dst_dir = os.path.dirname(dst_db)
            if dst_db.endswith("Default/Cookies") or os.path.isdir(dst_dir):
                os.makedirs(dst_dir, exist_ok=True)
                shutil.copy2(src_db, dst_db)
                fix_pkg_permissions(dst_pkg, dst_db)
        print(f"  {C_GREEN}[✓] Copied login cookie & fixed UID permissions -> {dst_pkg}{C_RESET}")
    input("Press Enter to return...")


def option_export_cookies(cfg):
    clear_screen()
    print_header(cfg)
    pkgs = get_installed_roblox_packages()
    out_file = os.path.join(BASE_DIR, "exported_cookies.txt")
    exported = []
    for p in pkgs:
        ck = read_cookie_from_package(p)
        uname, _ = extract_account_info(p)
        if ck:
            exported.append(f"{p}|{uname}|{ck}")
            print(f"  {C_GREEN}[✓] {p} ({uname}){C_RESET}")
        else:
            print(f"  {C_DIM}[-] {p} (no cookie){C_RESET}")
    with open(out_file, "w", encoding="utf-8") as f:
        f.write("\n".join(exported))
    print(f"\n{C_CYAN}Saved {len(exported)} cookie(s) to: {out_file}{C_RESET}")
    input("Press Enter to return...")


def option_set_android_id(cfg):
    clear_screen()
    print_header(cfg)
    _, cur_id, _ = run_cmd(["settings", "get", "secure", "android_id"], timeout=5)
    print(f"\n{C_CYAN}Current Android ID: {C_WHITE}{cur_id}{C_RESET}")
    val = input(f"{C_WHITE}Enter new 16-char hex Android ID [Enter = Generate Random]: {C_RESET}").strip()
    if not val:
        val = "".join(random.choices("0123456789abcdef", k=16))
    rc, _, err = run_cmd(["settings", "put", "secure", "android_id", val], timeout=5)
    if rc == 0:
        print(f"{C_GREEN}[✓] Android ID updated to: {val}{C_RESET}")
    else:
        print(f"{C_RED}[✗] Failed: {err}{C_RESET}")
    input("Press Enter to return...")


def option_download_apk(cfg):
    clear_screen()
    print_header(cfg)
    print(f"\n{C_CYAN}Download / Install APK{C_RESET}")
    dl_dir = "/storage/emulated/0/Download"
    apks = glob.glob(os.path.join(dl_dir, "*.apk")) if os.path.isdir(dl_dir) else []
    if apks:
        print(f"{C_YELLOW}Local APKs in Download:{C_RESET}")
        for i, a in enumerate(apks, 1):
            print(f"  [{i}] {os.path.basename(a)}")
    choice = input(f"\n{C_WHITE}Enter APK number, 'all' to install all, or paste GoFile/direct URL: {C_RESET}").strip()
    if choice.lower() == "all" and apks:
        for a in apks:
            print(f"  Installing {os.path.basename(a)}...")
            rc, out, err = run_cmd(["pm", "install", "-r", a], timeout=120)
            print(f"  {C_GREEN if rc == 0 else C_RED}{out or err}{C_RESET}")
    elif choice.isdigit() and 1 <= int(choice) <= len(apks):
        a = apks[int(choice) - 1]
        print(f"  Installing {os.path.basename(a)}...")
        rc, out, err = run_cmd(["pm", "install", "-r", a], timeout=120)
        print(f"  {C_GREEN if rc == 0 else C_RED}{out or err}{C_RESET}")
    elif choice.startswith("http"):
        dest = os.path.join(BASE_DIR, "roblox_clone.apk")
        print(f"  Downloading to {dest}...")
        try:
            if HAS_WORKING_SSL:
                urllib.request.urlretrieve(choice, dest)
            else:
                curl_bin = "/data/data/com.termux/files/usr/bin/curl" if os.path.isfile("/data/data/com.termux/files/usr/bin/curl") else "curl"
                rc_d, _, err_d = run_cmd([curl_bin, "-fL", "-k", choice, "-o", dest], timeout=180)
                if rc_d != 0:
                    raise RuntimeError(err_d or "curl download failed")
            print(f"  {C_GREEN}[✓] Download complete. Installing...{C_RESET}")
            rc, out, err = run_cmd(["pm", "install", "-r", dest], timeout=120)
            print(f"  {C_GREEN if rc == 0 else C_RED}{out or err}{C_RESET}")
        except Exception as e:
            print(f"  {C_RED}[✗] Error: {e}{C_RESET}")
    input("Press Enter to return...")


def _submenu_toggle_tabs(cfg, pkg_map):
    pkg_map, _, _ = sync_package_map(cfg, pkg_map, allow_auto_add=True)
    while True:
        clear_screen()
        print_header(cfg)
        pkgs = sorted(pkg_map.keys())
        print(f"\n{C_YELLOW}⚙ Bat / Tat tung Tab (Enable / Disable Run & Rejoin){C_RESET}")
        if not pkgs:
            print(f"{C_RED}[✗] Khong tim thay package Roblox nao!{C_RESET}")
            input("Press Enter to return...")
            return pkg_map

        en_count = sum(1 for p in pkgs if is_tab_enabled(pkg_map, p))
        print(f"{C_DIM}Dang bat: {en_count}/{len(pkgs)} tab (Tab OFF se khong mo va khong rejoin){C_RESET}\n")
        for idx, p in enumerate(pkgs, 1):
            info = pkg_map[p]
            uname = info.get("username", "Unknown")
            if uname == "Unknown":
                uname, uid = extract_account_info(p)
                if uname != "Unknown":
                    info["username"] = uname
                if uid:
                    info["user_id"] = uid
            on = is_tab_enabled(pkg_map, p)
            badge = f"{C_GREEN}[ ON  ]{C_RESET}" if on else f"{C_RED}[ OFF ]{C_RESET}"
            u_disp = mask_name(uname, cfg.get("mask_usernames", True))
            print(f"  {C_PURPLE}[{idx:2d}]{C_RESET} {badge} {C_CYAN}{p:<18}{C_RESET} ({C_WHITE}{u_disp}{C_RESET})")

        print(f"\n  {C_PURPLE}[ A]{C_RESET} Bat TAT CA tab (Enable All)")
        print(f"  {C_PURPLE}[ D]{C_RESET} Tat TAT CA tab (Disable All)")
        print(f"  {C_PURPLE}[ 0]{C_RESET} Quay lai Configuration")

        sel = input(f"\n{C_WHITE}Nhap so tab de bat/tat (vd: 1 hoac 1,3,5): {C_RESET}").strip().lower()
        if sel in ("0", ""):
            break
        elif sel == "a":
            for p in pkgs:
                pkg_map[p]["enabled"] = True
            atomic_write_json(PACKAGES_PATH, pkg_map)
        elif sel == "d":
            for p in pkgs:
                pkg_map[p]["enabled"] = False
            atomic_write_json(PACKAGES_PATH, pkg_map)
        else:
            changed = False
            for tok in sel.split(","):
                tok = tok.strip()
                if tok.isdigit() and 1 <= int(tok) <= len(pkgs):
                    target_p = pkgs[int(tok) - 1]
                    pkg_map[target_p]["enabled"] = not is_tab_enabled(pkg_map, target_p)
                    changed = True
            if changed:
                atomic_write_json(PACKAGES_PATH, pkg_map)
    return pkg_map


def option_configuration(cfg, pkg_map):
    while True:
        clear_screen()
        print_header(cfg)
        print(f"\n{C_YELLOW}⚙ Configuration{C_RESET}")
        items = [
            ("default_place_id", "Default Place ID (Pet Sim 99)", str),
            ("low_pop_server", "Low-pop public server finder (sortOrder=Asc)", bool),
            ("low_pop_cache_sec", "Low-pop server scan cache TTL (sec)", int),
            ("strict_joined_gate", "Require prev tab Joined before next tab", bool),
            ("post_join_delay_sec", "Wait after prev tab Joined before next (sec)", int),
            ("joined_wait_timeout_sec", "Max wait for Joined before retry (sec)", int),
            ("check_ui_time", "Check UI time (sec)", int),
            ("boot_grace_sec", "Boot grace time before freeze check (sec)", int),
            ("boot_settle_sec", "10-Tab boot settle wait per tab (sec)", int),
            ("crash_cooldown_sec", "Post-crash cooldown (sec)", int),
            ("auto_clear_cache_on_crash", "Clear shader/WebView cache on crash", bool),
            ("stagger_delay_sec", "Stagger delay between tabs (sec)", int),
            ("sync_interval_sec", "Auto-rescan packages interval (sec)", int),
            ("autoexec_audit_sec", "Autoexec verify & re-import interval (sec)", int),
            ("auto_sync_packages", "Auto-sync installed/deleted packages", bool),
            ("ram_pause_threshold", "RAM pause NEW launch threshold (%)", float),
            ("ram_kill_threshold", "RAM cache-relief threshold (%)", float),
            ("hold_delta_mode", "Hold Delta Mode (auto/always/off)", str),
            ("change_accounts", "Change accounts", bool),
            ("change_accounts_custom", "Change accounts custom", bool),
            ("change_acc_face_id", "Change acc face id", bool),
            ("change_acc_captcha_lock", "Change acc captcha lock", bool),
            ("auto_block", "Auto block", bool),
            ("auto_deploy_lua", "Auto-deploy Headless RAM/CPU Lua", bool),
            ("mask_usernames", "Mask Usernames (***name)", bool),
        ]
        for idx, (k, label, _) in enumerate(items, 1):
            print(f"  {C_PURPLE}[{idx:2d}]{C_RESET} {label:<46}: {C_CYAN}{cfg.get(k)}{C_RESET}")

        toggle_idx = len(items) + 1
        en_cnt = sum(1 for p in pkg_map if is_tab_enabled(pkg_map, p))
        print(f"  {C_PURPLE}[{toggle_idx:2d}]{C_RESET} {'Bat / Tat tung Tab (Enable/Disable tab)':<46}: {C_GREEN}{en_cnt}/{len(pkg_map)} ON{C_RESET}")
        print(f"  {C_PURPLE}[ 0]{C_RESET} Back to Menu")

        sel = input(f"\n{C_WHITE}Select setting to edit: {C_RESET}").strip()
        if sel == "0" or sel == "":
            break
        if sel.isdigit() and int(sel) == toggle_idx:
            pkg_map = _submenu_toggle_tabs(cfg, pkg_map)
        elif sel.isdigit() and 1 <= int(sel) <= len(items):
            key, label, typ = items[int(sel) - 1]
            if typ is bool:
                cfg[key] = not bool(cfg.get(key))
                if key == "auto_deploy_lua" and not cfg[key]:
                    cleanup_headless_lua(list(pkg_map.keys()))
            else:
                val = input(f"Enter new value for {label}: ").strip()
                if val:
                    try:
                        cfg[key] = typ(val)
                    except Exception:
                        pass
            atomic_write_json(CONFIG_PATH, cfg)
    return cfg, pkg_map


# ==============================================================================
# MAIN LOOP
# ==============================================================================
def _background_boot_tasks(cfg, initial_pkgs):
    try:
        if is_root():
            protect_termux_from_oom()
        if cfg.get("auto_deploy_lua", True):
            verify_and_repair_autoexecute(initial_pkgs, force_rewrite=False, cfg=cfg, force_download=True)
        else:
            cleanup_headless_lua(initial_pkgs)
    except Exception:
        pass


def main():
    install_tty_guard()
    ensure_system_path()
    ensure_dirs()
    sys.stdout.write(f"{C_CYAN}[*] Loading SONNG REJOIN...{C_RESET}\n")
    sys.stdout.flush()

    if not is_root():
        print(f"{C_YELLOW}[!] Warning: Running without root (su). Please launch with 'su -c' for full access.{C_RESET}")
        time.sleep(0.6)

    cfg = load_json(CONFIG_PATH, DEFAULT_CONFIG)
    cfg["github_lua_base_url"] = GITHUB_LUA_BASE_DEFAULT
    atomic_write_json(CONFIG_PATH, cfg)
    pkg_map = load_json(PACKAGES_PATH, {})

    threading.Thread(
        target=_background_boot_tasks,
        args=(cfg, list(pkg_map.keys())),
        daemon=True,
    ).start()

    while True:
        try:
            print_menu(cfg)
            restore_tty_mode()
            choice = input(f"{C_WHITE}Enter choice: {C_RESET}").strip()
        except (EOFError, KeyboardInterrupt):
            restore_tty_mode()
            print(f"\n{C_GREEN}Exited SONNG REJOIN.{C_RESET}")
            break
        if choice == "1":
            run_auto_rejoin(cfg, pkg_map, bypass=False)
        elif choice == "2":
            run_auto_rejoin(cfg, pkg_map, bypass=True)
        elif choice == "3":
            pkg_map = option_select_packages_and_link(cfg, pkg_map)
        elif choice == "4":
            option_list_selected(cfg, pkg_map)
        elif choice == "5":
            pkg_map = option_auto_select_all(cfg)
        elif choice == "6":
            option_open_all_tabs(cfg, pkg_map)
        elif choice == "7":
            option_login_cookie(cfg)
        elif choice == "8":
            option_logout_roblox(cfg)
        elif choice == "9":
            option_fix_login_cookie(cfg)
        elif choice == "10":
            option_export_cookies(cfg)
        elif choice == "11":
            option_set_android_id(cfg)
        elif choice == "12":
            option_download_apk(cfg)
        elif choice == "13":
            cfg, pkg_map = option_configuration(cfg, pkg_map)
        elif choice == "14":
            print(f"{C_GREEN}Exited SONNG REJOIN.{C_RESET}")
            break


if __name__ == "__main__":
    try:
        main()
    except Exception:
        restore_tty_mode()
        traceback.print_exc()
