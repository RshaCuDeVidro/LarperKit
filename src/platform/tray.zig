//! Ícone na bandeja do sistema (Linux e Windows via SDL3 `SDL_CreateTray`), com
//! menu configurável, troca de ícone em tempo real, filtro de "fechar para a bandeja"
//! e acesso ao protocolo puro de StatusNotifierItem (`proto`, de `core/bandeja.zig`).
//!
//!     var tray = lk.tray.Tray.create(.{
//!         .tooltip = "Meu App",
//!         .icon_png = @embedFile("icon.png"),
//!         .items = &.{
//!             .{ .label = "Abrir", .on_click = onOpen },
//!             .{ .separator = true },
//!             .{ .label = "Sair", .on_click = onQuit },
//!         },
//!     });
//!     defer if (tray) |*t| t.destroy();
//!
//! Origem: `larperRadmin/src/gui/main.zig` e `larperCord/src/platform/tray.zig`.
const std = @import("std");
const c = @import("c");

/// Protocolo puro e decisões da bandeja (sem SDL, testado em `zig build test`).
pub const proto = @import("../core/bandeja.zig");

pub const Callback = *const fn (user: ?*anyopaque, entry: ?*c.SDL_TrayEntry) callconv(.c) void;

pub const Item = struct {
    label: ?[:0]const u8 = null,
    separator: bool = false,
    checkbox: bool = false,
    checked: bool = false,
    disabled: bool = false,
    on_click: ?Callback = null,
    user: ?*anyopaque = null,
};

pub const Options = struct {
    tooltip: [:0]const u8 = "LarperKit",
    /// PNG em memória (decodificado via `SDL_LoadPNG_IO`). Opcional.
    icon_png: ?[]const u8 = null,
    /// Superfície SDL já pronta (usada se `icon_png` for null). Opcional.
    icon_surface: ?*c.SDL_Surface = null,
    items: []const Item = &.{},
};

pub const max_entries = 16;

pub const Tray = struct {
    raw: *c.SDL_Tray,
    menu: ?*c.SDL_TrayMenu = null,
    entries: [max_entries]?*c.SDL_TrayEntry = @splat(null),
    count: usize = 0,

    /// Cria o ícone na bandeja. Devolve `null` se não houver bandeja ou a SDL não conseguir criar.
    pub fn create(opts: Options) ?Tray {
        if (c.SDL_WasInit(c.SDL_INIT_VIDEO | c.SDL_INIT_EVENTS) == 0) return null;
        var owned_surf: ?*c.SDL_Surface = null;
        if (opts.icon_png) |png| {
            if (png.len > 0) {
                if (c.SDL_IOFromConstMem(png.ptr, png.len)) |io| {
                    owned_surf = c.SDL_LoadPNG_IO(io, true);
                }
            }
        }
        defer if (owned_surf) |s| c.SDL_DestroySurface(s);
        const surf = owned_surf orelse opts.icon_surface;

        const raw = c.SDL_CreateTray(surf, opts.tooltip.ptr) orelse return null;
        var t: Tray = .{ .raw = raw };
        if (opts.items.len > 0) {
            const menu = c.SDL_CreateTrayMenu(raw) orelse {
                c.SDL_DestroyTray(raw);
                return null;
            };
            t.menu = menu;
            for (opts.items) |it| {
                if (t.count == max_entries) break;
                const flags: c.SDL_TrayEntryFlags = if (it.separator)
                    0
                else blk: {
                    var f: c.SDL_TrayEntryFlags = if (it.checkbox) c.SDL_TRAYENTRY_CHECKBOX else c.SDL_TRAYENTRY_BUTTON;
                    if (it.checked) f |= c.SDL_TRAYENTRY_CHECKED;
                    if (it.disabled) f |= c.SDL_TRAYENTRY_DISABLED;
                    break :blk f;
                };
                const label_ptr: ?[*:0]const u8 = if (it.separator) null else if (it.label) |l| l.ptr else "";
                const ent = c.SDL_InsertTrayEntryAt(menu, -1, label_ptr, flags);
                if (ent) |e| {
                    if (it.on_click) |cb| c.SDL_SetTrayEntryCallback(e, cb, it.user);
                    t.entries[t.count] = e;
                    t.count += 1;
                }
            }
        }
        return t;
    }

    pub fn destroy(t: *Tray) void {
        c.SDL_DestroyTray(t.raw);
        t.menu = null;
        t.count = 0;
        t.entries = @splat(null);
    }

    pub fn setTooltip(t: *Tray, tooltip: [:0]const u8) void {
        c.SDL_SetTrayTooltip(t.raw, tooltip.ptr);
    }

    pub fn setIconPng(t: *Tray, png: []const u8) bool {
        if (png.len == 0) return false;
        const io = c.SDL_IOFromConstMem(png.ptr, png.len) orelse return false;
        const surf = c.SDL_LoadPNG_IO(io, true) orelse return false;
        defer c.SDL_DestroySurface(surf);
        c.SDL_SetTrayIcon(t.raw, surf);
        return true;
    }

    pub fn entry(t: *const Tray, index: usize) ?*c.SDL_TrayEntry {
        if (index >= t.count) return null;
        return t.entries[index];
    }

    pub fn setLabel(t: *const Tray, index: usize, label: [:0]const u8) void {
        if (t.entry(index)) |e| c.SDL_SetTrayEntryLabel(e, label.ptr);
    }

    pub fn setChecked(t: *const Tray, index: usize, checked: bool) void {
        if (t.entry(index)) |e| c.SDL_SetTrayEntryChecked(e, checked);
    }

    pub fn setEnabled(t: *const Tray, index: usize, enabled: bool) void {
        if (t.entry(index)) |e| c.SDL_SetTrayEntryEnabled(e, enabled);
    }
};

// --- Filtro de "fechar para a bandeja" -------------------------------------------------

/// Liga um filtro de eventos da SDL para esconder `window` em vez de fechar quando
/// `close_to_tray` está ativo (e `quitting` é falso).
pub const CloseGuard = struct {
    window: *c.SDL_Window,
    close_to_tray: std.atomic.Value(bool) = .init(true),
    quitting: std.atomic.Value(bool) = .init(false),
    installed: bool = false,

    pub fn install(g: *CloseGuard) void {
        if (g.installed) return;
        if (c.SDL_AddEventWatch(watch, g)) g.installed = true;
    }

    pub fn uninstall(g: *CloseGuard) void {
        if (!g.installed) return;
        c.SDL_RemoveEventWatch(watch, g);
        g.installed = false;
    }

    pub fn showWindow(g: *CloseGuard) void {
        _ = c.SDL_ShowWindow(g.window);
        _ = c.SDL_RestoreWindow(g.window);
        _ = c.SDL_RaiseWindow(g.window);
    }

    pub fn hideWindow(g: *CloseGuard) void {
        _ = c.SDL_HideWindow(g.window);
    }

    /// Libera o fechamento real e posta `SDL_EVENT_QUIT`.
    pub fn quit(g: *CloseGuard) void {
        g.quitting.store(true, .release);
        var ev: c.SDL_Event = std.mem.zeroes(c.SDL_Event);
        ev.type = c.SDL_EVENT_QUIT;
        _ = c.SDL_PushEvent(&ev);
    }

    fn watch(user: ?*anyopaque, ev: [*c]c.SDL_Event) callconv(.c) bool {
        const g: *CloseGuard = @ptrCast(@alignCast(user orelse return true));
        if (g.quitting.load(.acquire)) return true;
        if (ev.*.type == c.SDL_EVENT_WINDOW_CLOSE_REQUESTED and g.close_to_tray.load(.acquire)) {
            _ = c.SDL_HideWindow(g.window);
            return false;
        }
        return true;
    }
};
