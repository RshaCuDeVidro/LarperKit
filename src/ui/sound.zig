//! Sons sutis da interface (desligados por padrão: ligue com `lk.sound.enabled = true`).
//! O áudio da SDL abre na primeira vez que algo toca (F32, mono, 48 kHz); cada som é
//! sintetizado uma vez por `core/synth.zig`, fica em cache e vai para até 3 streams
//! misturados pela SDL. No silêncio o dispositivo dorme de novo; em ambiente headless ou
//! sem servidor de áudio, fica mudo sem travar.
const std = @import("std");
const c = @import("c");
const synth = @import("../core/synth.zig");

pub const Sound = synth.Sound;

/// Desligado por padrão: o app liga conforme a configuração de quem usa.
pub var enabled: bool = false;

const rate: u32 = 48_000;
const gpa = std.heap.c_allocator;

var streams: [3]?*c.SDL_AudioStream = @splat(null);
var failed = false;
var cache = std.EnumArray(synth.Sound, ?[]f32).initFill(null);
var last_play_ms: std.atomic.Value(i64) = .init(0);

/// Toca `s` se `enabled` estiver ligado.
pub fn play(s: synth.Sound) void {
    if (!enabled) return;
    const buf = rendered(s) orelse return;
    const st = pick() orelse return;
    if (c.SDL_GetAudioStreamQueued(st) > 0) _ = c.SDL_ClearAudioStream(st);
    if (!c.SDL_PutAudioStreamData(st, buf.ptr, @intCast(buf.len * @sizeOf(f32)))) return;
    last_play_ms.store(@intCast(c.SDL_GetTicks()), .release);
    _ = c.SDL_ResumeAudioStreamDevice(st);
    _ = c.SDL_AddTimer(1500, napTimer, null);
}

/// Fecha os streams de áudio e solta as amostras cacheadas.
pub fn deinit() void {
    for (&streams) |*slot| {
        if (slot.*) |st| c.SDL_DestroyAudioStream(st);
        slot.* = null;
    }
    for (std.enums.values(synth.Sound)) |s| {
        if (cache.get(s)) |b| gpa.free(b);
        cache.set(s, null);
    }
    failed = false;
}

fn pick() ?*c.SDL_AudioStream {
    if (failed) return null;
    var best: ?*c.SDL_AudioStream = null;
    var best_q: c_int = std.math.maxInt(c_int);
    for (&streams) |*slot| {
        if (slot.*) |st| {
            const q = c.SDL_GetAudioStreamQueued(st);
            if (q <= 0) return st;
            if (q < best_q) {
                best_q = q;
                best = st;
            }
        } else {
            slot.* = openStream() orelse return best;
            return slot.*;
        }
    }
    return best;
}

fn openStream() ?*c.SDL_AudioStream {
    if (c.SDL_WasInit(c.SDL_INIT_AUDIO) == 0 and !c.SDL_InitSubSystem(c.SDL_INIT_AUDIO)) {
        failed = true;
        return null;
    }
    var spec: c.SDL_AudioSpec = .{ .format = c.SDL_AUDIO_F32, .channels = 1, .freq = rate };
    const st = c.SDL_OpenAudioDeviceStream(c.SDL_AUDIO_DEVICE_DEFAULT_PLAYBACK, &spec, null, null);
    if (st == null) failed = true;
    return st;
}

fn rendered(s: synth.Sound) ?[]const f32 {
    if (cache.get(s)) |b| return b;
    var list: std.ArrayList(f32) = .empty;
    synth.render(gpa, s, rate, &list) catch {
        list.deinit(gpa);
        return null;
    };
    const buf = list.toOwnedSlice(gpa) catch {
        list.deinit(gpa);
        return null;
    };
    cache.set(s, buf);
    return buf;
}

fn napTimer(_: ?*anyopaque, _: c.SDL_TimerID, _: u32) callconv(.c) u32 {
    const now: i64 = @intCast(c.SDL_GetTicks());
    if (now - last_play_ms.load(.acquire) < 1400) return 0;
    for (streams) |slot| if (slot) |st| {
        if (c.SDL_GetAudioStreamQueued(st) <= 0) _ = c.SDL_PauseAudioStreamDevice(st);
    };
    return 0;
}
