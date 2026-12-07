"""Run a local verification command in a Windows AppContainer with zero capabilities."""

import ctypes as C
from ctypes import wintypes as W
import json
import msvcrt
import os
from pathlib import Path
import shutil
import subprocess
import sys
import time
import uuid


P = C.c_void_p
S = C.c_size_t


class StartupInfo(C.Structure):
    _fields_ = [('cb', W.DWORD), ('reserved', W.LPWSTR), ('desktop', W.LPWSTR), ('title', W.LPWSTR),
                *[(key, W.DWORD) for key in ('x', 'y', 'x_size', 'y_size', 'x_chars', 'y_chars', 'fill', 'flags')],
                ('show', W.WORD), ('reserved_size', W.WORD), ('reserved_data', P),
                ('stdin', W.HANDLE), ('stdout', W.HANDLE), ('stderr', W.HANDLE)]


class StartupInfoEx(C.Structure):
    _fields_ = [('startup', StartupInfo), ('attributes', P)]


class SecurityCapabilities(C.Structure):
    _fields_ = [('sid', P), ('capabilities', P), ('count', W.DWORD), ('reserved', W.DWORD)]


class ProcessInfo(C.Structure):
    _fields_ = [('process', W.HANDLE), ('thread', W.HANDLE), ('pid', W.DWORD), ('tid', W.DWORD)]


class Counters(C.Structure):
    _fields_ = [('size', W.DWORD), ('faults', W.DWORD), ('peak_working', S), ('working', S),
                ('peak_paged', S), ('paged', S), ('peak_nonpaged', S), ('nonpaged', S),
                ('pagefile', S), ('peak_pagefile', S), ('private', S)]


def api(dll, name, result, *arguments):
    func = getattr(dll, name)
    func.argtypes = list(arguments)
    func.restype = result
    return func


kernel = C.WinDLL('kernel32', use_last_error=True)
userenv = C.WinDLL('userenv', use_last_error=True)
advapi = C.WinDLL('advapi32', use_last_error=True)
psapi = C.WinDLL('psapi', use_last_error=True)
create_profile = api(userenv, 'CreateAppContainerProfile', C.c_long, W.LPCWSTR, W.LPCWSTR, W.LPCWSTR, P, W.DWORD, C.POINTER(P))
delete_profile = api(userenv, 'DeleteAppContainerProfile', C.c_long, W.LPCWSTR)
folder_path = api(userenv, 'GetAppContainerFolderPath', C.c_long, W.LPCWSTR, C.POINTER(W.LPWSTR))
convert_sid = api(advapi, 'ConvertSidToStringSidW', W.BOOL, P, C.POINTER(W.LPWSTR))
open_token = api(advapi, 'OpenProcessToken', W.BOOL, W.HANDLE, W.DWORD, C.POINTER(W.HANDLE))
token_info = api(advapi, 'GetTokenInformation', W.BOOL, W.HANDLE, W.DWORD, P, W.DWORD, C.POINTER(W.DWORD))
free_sid = api(advapi, 'FreeSid', P, P)
local_free = api(kernel, 'LocalFree', P, P)
init = api(kernel, 'InitializeProcThreadAttributeList', W.BOOL, P, W.DWORD, W.DWORD, C.POINTER(S))
update = api(kernel, 'UpdateProcThreadAttribute', W.BOOL, P, W.DWORD, S, P, S, P, P)
delete = api(kernel, 'DeleteProcThreadAttributeList', None, P)
create = api(kernel, 'CreateProcessW', W.BOOL, W.LPCWSTR, W.LPWSTR, P, P, W.BOOL, W.DWORD, P, W.LPCWSTR, P, C.POINTER(ProcessInfo))
wait = api(kernel, 'WaitForSingleObject', W.DWORD, W.HANDLE, W.DWORD)
exit_code = api(kernel, 'GetExitCodeProcess', W.BOOL, W.HANDLE, C.POINTER(W.DWORD))
terminate = api(kernel, 'TerminateProcess', W.BOOL, W.HANDLE, W.UINT)
close = api(kernel, 'CloseHandle', W.BOOL, W.HANDLE)
memory_info = api(psapi, 'GetProcessMemoryInfo', W.BOOL, W.HANDLE, C.POINTER(Counters), W.DWORD)


def checked(ok):
    if not ok:
        raise C.WinError(C.get_last_error())


def token_report(process):
    token = W.HANDLE()
    checked(open_token(process, 0x0008, C.byref(token)))
    try:
        length = W.DWORD()
        flag = W.DWORD()
        checked(token_info(token, 29, C.byref(flag), C.sizeof(flag), C.byref(length)))
        is_container = bool(flag.value)
        token_info(token, 30, None, 0, C.byref(length))
        buf = C.create_string_buffer(length.value)
        checked(token_info(token, 30, buf, length, C.byref(length)))
        caps = C.cast(buf, C.POINTER(W.DWORD))[0]
        if not is_container or caps:
            raise RuntimeError(f'Unexpected token: AppContainer={is_container}, capabilities={caps}')
        return {'appcontainer': is_container, 'capabilities': caps}
    finally:
        close(token)


def run_isolated(sid, args, log_path, cwd):
    length = S()
    init(None, 1, 0, C.byref(length))
    attributes = C.create_string_buffer(length.value)
    checked(init(attributes, 1, 0, C.byref(length)))
    try:
        capabilities = SecurityCapabilities(sid, None, 0, 0)
        checked(update(attributes, 0, 0x20009, C.byref(capabilities), C.sizeof(capabilities), None, None))
        with log_path.open('wb') as log, open(os.devnull, 'rb') as null:
            handles = [msvcrt.get_osfhandle(stream.fileno()) for stream in (null, log)]
            for handle in handles:
                os.set_handle_inheritable(handle, True)
            start = StartupInfoEx()
            start.startup.cb = C.sizeof(start)
            start.startup.flags = 0x100
            start.startup.stdin, start.startup.stdout = handles
            start.startup.stderr = handles[1]
            start.attributes = C.cast(attributes, P)
            proc = ProcessInfo()
            command = C.create_unicode_buffer(subprocess.list2cmdline(args))
            begin = time.monotonic()
            checked(create(args[0], command, None, None, True, 0x08080000, None, str(cwd), C.byref(start), C.byref(proc)))
            close(proc.thread)
            try:
                receipt = token_report(proc.process)
                memory = Counters()
                memory.size = C.sizeof(memory)
                peak = 0
                while wait(proc.process, 400) == 258:
                    if time.monotonic() - begin > 900:
                        raise TimeoutError('isolated process exceeded 15 minutes')
                    if memory_info(proc.process, C.byref(memory), memory.size):
                        peak = max(peak, memory.peak_working)
                ended = W.DWORD()
                checked(exit_code(proc.process, C.byref(ended)))
                return {**receipt, 'exit_code': ended.value, 'elapsed_s': round(time.monotonic() - begin, 2), 'peak_working_mib': round(peak / 1048576, 1)}
            except BaseException:
                terminate(proc.process, 1)
                raise
            finally:
                close(proc.process)
    finally:
        delete(attributes)


if __name__ == '__main__':
    if len(sys.argv) < 3 or not sys.argv[1].replace('-', '').isalnum():
        raise SystemExit('Usage: windows_offline_verification.py LABEL EXECUTABLE [ARGUMENTS]')
    box = Path(__file__).resolve().parents[1] / 'build' / 'offline-ai-validation'
    output = box / 'isolated'
    output.mkdir(parents=True, exist_ok=True)
    tag = 'SerrianPixelOffline' + uuid.uuid4().hex
    sid = P()
    status = create_profile(tag, tag, 'Pixel Art Studio offline verification', None, 0, C.byref(sid))
    if status != 0:
        raise OSError(f'AppContainer profile creation failed {status:#x}')
    converted = W.LPWSTR()
    checked(convert_sid(sid, C.byref(converted)))
    target = '*' + converted.value
    profile = W.LPWSTR()
    status = folder_path(converted.value, C.byref(profile))
    if status:
        raise OSError(f'AppContainer folder lookup failed {status:#x}')
    state = Path(profile.value) / 'AC' / 'Temp'
    state.mkdir(parents=True, exist_ok=True)
    C.windll.ole32.CoTaskMemFree(profile)
    local_free(converted)
    try:
        subprocess.run(['icacls', str(box), '/grant', f'{target}:(OI)(CI)(RX)'], check=True, capture_output=True)
        command = [arg.replace('@OUTPUT@', str(state)) for arg in sys.argv[2:]]
        command[0] = str(Path(command[0]).resolve())
        result = run_isolated(sid, command, output / (sys.argv[1] + '.log'), state)
        for image in state.glob('*.png'):
            shutil.copyfile(image, output / image.name)
        print(json.dumps(result))
        raise SystemExit(0 if result['exit_code'] == 0 else 1)
    finally:
        subprocess.run(['icacls', str(box), '/remove', target], check=False, capture_output=True)
        free_sid(sid)
        delete_profile(tag)
