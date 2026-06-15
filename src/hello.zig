const std = @import("std");
const windows = std.os.windows;

// 外部 Windows API 函数
// 修复：改用 LoadLibraryW 以确保 user32.dll 已加载，而非假设它已存在于进程中
extern "kernel32" fn LoadLibraryW(lpLibFileName: windows.LPCWSTR) callconv(.winapi) ?windows.HMODULE;
extern "kernel32" fn FreeLibrary(hLibModule: windows.HMODULE) callconv(.winapi) windows.BOOL;
extern "kernel32" fn GetProcAddress(hModule: windows.HMODULE, lpProcName: windows.LPCSTR) callconv(.winapi) ?windows.FARPROC;

// MessageBoxW 函数类型
const MessageBoxFn = *const fn (?windows.HWND, windows.LPCWSTR, windows.LPCWSTR, windows.UINT) callconv(.winapi) i32;

/// 显示一个消息框（阻塞调用）
pub fn showMessage() void {
    // 使用 LoadLibraryW 加载 user32.dll，确保其已加载
    const user32 = LoadLibraryW(std.unicode.utf8ToUtf16LeStringLiteral("user32.dll")) orelse return;
    defer _ = FreeLibrary(user32);

    // 获取 MessageBoxW 的函数地址
    const proc_address = GetProcAddress(user32, "MessageBoxW") orelse return;

    // 将地址转换为函数指针并调用
    const messageBox: MessageBoxFn = @ptrCast(proc_address);
    _ = messageBox(
        null,
        std.unicode.utf8ToUtf16LeStringLiteral("Hello from DLL Inject!"),
        std.unicode.utf8ToUtf16LeStringLiteral("Success"),
        0,
    );
}
