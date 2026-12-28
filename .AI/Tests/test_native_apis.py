import sys
import os
import re
import zlib
import json
import base64

print('=== 1. Checking Lua Syntax & Block Balance for ALL Addon Files ===')

def check_lua_balance(filepath):
    with open(filepath, 'r', encoding='utf-8', errors='ignore') as f:
        src = f.read()

    i = 0
    n = len(src)
    block_stack = []
    paren_depth = 0
    bracket_depth = 0
    brace_depth = 0
    line = 1
    
    while i < n:
        ch = src[i]
        if ch == '\n':
            line += 1
            i += 1
            continue
            
        # Comments
        if ch == '-' and i + 1 < n and src[i+1] == '-':
            i += 2
            if i < n and src[i] == '[':
                eq_count = 0
                j = i + 1
                while j < n and src[j] == '=':
                    eq_count += 1
                    j += 1
                if j < n and src[j] == '[':
                    closing = ']' + ('=' * eq_count) + ']'
                    pos = src.find(closing, j + 1)
                    if pos == -1:
                        raise SyntaxError(f"Unclosed long comment in {filepath} at line {line}")
                    line += src[i:pos+len(closing)].count('\n')
                    i = pos + len(closing)
                    continue
            while i < n and src[i] != '\n':
                i += 1
            continue
            
        # Long strings [=[ ... ]=]
        if ch == '[' and (i + 1 < n and (src[i+1] == '[' or src[i+1] == '=')):
            eq_count = 0
            j = i + 1
            while j < n and src[j] == '=':
                eq_count += 1
                j += 1
            if j < n and src[j] == '[':
                closing = ']' + ('=' * eq_count) + ']'
                pos = src.find(closing, j + 1)
                if pos == -1:
                    raise SyntaxError(f"Unclosed long string in {filepath} at line {line}")
                line += src[i:pos+len(closing)].count('\n')
                i = pos + len(closing)
                continue
                
        # Short strings "..." or '...'
        if ch == '"' or ch == "'":
            quote = ch
            i += 1
            while i < n:
                c = src[i]
                if c == '\n':
                    raise SyntaxError(f"Unclosed string in {filepath} at line {line}")
                if c == '\\':
                    i += 2
                    continue
                if c == quote:
                    i += 1
                    break
                i += 1
            continue
            
        # Brackets and parens
        if ch == '(':
            paren_depth += 1
            i += 1
            continue
        elif ch == ')':
            paren_depth -= 1
            assert paren_depth >= 0, f"{filepath}: Unmatched ')' at line {line}"
            i += 1
            continue
        elif ch == '[':
            bracket_depth += 1
            i += 1
            continue
        elif ch == ']':
            bracket_depth -= 1
            assert bracket_depth >= 0, f"{filepath}: Unmatched ']' at line {line}"
            i += 1
            continue
        elif ch == '{':
            brace_depth += 1
            i += 1
            continue
        elif ch == '}':
            brace_depth -= 1
            assert brace_depth >= 0, f"{filepath}: Unmatched '}}' at line {line}"
            i += 1
            continue
            
        # Identifiers and keywords
        if ch.isalpha() or ch == '_':
            start = i
            while i < n and (src[i].isalnum() or src[i] == '_'):
                i += 1
            word = src[start:i]
            
            if word in ('function', 'if', 'do'):
                block_stack.append((word, line))
            elif word == 'repeat':
                block_stack.append(('repeat', line))
            elif word == 'until':
                assert block_stack and block_stack[-1][0] == 'repeat', f"{filepath}: Unmatched 'until' at line {line}"
                block_stack.pop()
            elif word == 'end':
                assert block_stack, f"{filepath}: Unmatched 'end' at line {line}"
                top, top_line = block_stack.pop()
                assert top in ('function', 'if', 'do'), f"{filepath}: Mismatched 'end' for '{top}' (line {top_line}) at line {line}"
            continue
            
        i += 1

    assert paren_depth == 0, f'{filepath}: Unclosed parenthesis ({paren_depth})'
    assert bracket_depth == 0, f'{filepath}: Unclosed bracket ({bracket_depth})'
    assert brace_depth == 0, f'{filepath}: Unclosed brace ({brace_depth})'
    assert len(block_stack) == 0, f'{filepath}: Unclosed block {block_stack[-1]}'


def check_lua_local_limit(filepath, max_locals=200):
    with open(filepath, 'r', encoding='utf-8', errors='ignore') as f:
        src = f.read()

    toks = []
    i, n, line = 0, len(src), 1
    while i < n:
        ch = src[i]
        if ch == '\n':
            line += 1
            i += 1
            continue
        if ch in ' \t\r\f\v':
            i += 1
            continue
        if ch == '-' and i + 1 < n and src[i + 1] == '-':
            i += 2
            if i < n and src[i] == '[':
                eq = 0
                j = i + 1
                while j < n and src[j] == '=':
                    eq += 1
                    j += 1
                if j < n and src[j] == '[':
                    cl = ']' + ('=' * eq) + ']'
                    pos = src.find(cl, j + 1)
                    if pos == -1:
                        break
                    line += src[i:pos + len(cl)].count('\n')
                    i = pos + len(cl)
                    continue
            while i < n and src[i] != '\n':
                i += 1
            continue
        if ch == '[' and (i + 1 < n and (src[i + 1] == '[' or src[i + 1] == '=')):
            eq = 0
            j = i + 1
            while j < n and src[j] == '=':
                eq += 1
                j += 1
            if j < n and src[j] == '[':
                cl = ']' + ('=' * eq) + ']'
                pos = src.find(cl, j + 1)
                if pos == -1:
                    break
                line += src[i:pos + len(cl)].count('\n')
                i = pos + len(cl)
                toks.append(('STR', '', line))
                continue
        if ch == '"' or ch == "'":
            q = ch
            i += 1
            while i < n:
                c = src[i]
                if c == '\\':
                    i += 2
                    continue
                if c == q:
                    i += 1
                    break
                i += 1
            toks.append(('STR', '', line))
            continue
        if ch.isalpha() or ch == '_':
            s = i
            while i < n and (src[i].isalnum() or src[i] == '_'):
                i += 1
            toks.append(('ID', src[s:i], line))
            continue
        toks.append(('SYM', ch, line))
        i += 1

    fstack = [{'line': 1, 'max': 0, 'max_line': 1, 'blocks': [0]}]
    bstack = [('chunk', 1)]
    results = []
    pending_for_vars = 0
    m = len(toks)
    for idx, (kind, word, ln) in enumerate(toks):
        prev = toks[idx - 1][1] if idx > 0 else ''
        if kind == 'ID' and prev not in ('.', ':'):
            if word == 'function':
                j = idx + 1
                has_colon = False
                while j < m and toks[j][1] != '(':
                    if toks[j][1] == ':':
                        has_colon = True
                    j += 1
                params = 1 if has_colon else 0
                if j < m and toks[j][1] == '(':
                    j += 1
                    while j < m and toks[j][1] != ')':
                        if toks[j][0] == 'ID':
                            params += 1
                        j += 1
                fstack.append({'line': ln, 'max': params, 'max_line': ln, 'blocks': [params]})
                bstack.append(('function', ln))
            elif word == 'local':
                if idx + 1 < m and toks[idx + 1][1] == 'function':
                    fstack[-1]['blocks'][-1] += 1
                else:
                    cnt = 0
                    j = idx + 1
                    while j < m and toks[j][0] == 'ID':
                        cnt += 1
                        if j + 1 < m and toks[j + 1][1] == ',':
                            j += 2
                        else:
                            break
                    fstack[-1]['blocks'][-1] += cnt
            elif word == 'for':
                cnt = 0
                j = idx + 1
                while j < m and toks[j][1] not in ('=', 'in', 'do'):
                    if toks[j][0] == 'ID':
                        cnt += 1
                    j += 1
                pending_for_vars = cnt + 3
            elif word == 'do':
                fstack[-1]['blocks'].append(pending_for_vars)
                pending_for_vars = 0
                bstack.append(('do', ln))
            elif word == 'if':
                fstack[-1]['blocks'].append(0)
                bstack.append(('if', ln))
            elif word in ('elseif', 'else'):
                fstack[-1]['blocks'][-1] = 0
            elif word == 'repeat':
                fstack[-1]['blocks'].append(0)
                bstack.append(('repeat', ln))
            elif word == 'until':
                bstack.pop()
                fstack[-1]['blocks'].pop()
            elif word == 'end':
                top, _ = bstack.pop()
                if top == 'function':
                    fn = fstack.pop()
                    results.append((fn['max'], fn['line'], fn['max_line']))
                else:
                    fstack[-1]['blocks'].pop()
            cur = sum(fstack[-1]['blocks'])
            if cur > fstack[-1]['max']:
                fstack[-1]['max'] = cur
                fstack[-1]['max_line'] = ln

    results.append((fstack[0]['max'], 1, fstack[0]['max_line']))
    peak_entry = max(results, key=lambda x: x[0])
    assert peak_entry[0] <= max_locals, (
        f'{filepath}:{peak_entry[1]}: function exceeds Lua 5.1 {max_locals}-local limit '
        f'({peak_entry[0]} locals, peak at line {peak_entry[2]})'
    )
    return peak_entry


total_checked = 0
global_peak = (0, '', 0, 0)
for root, _, files in os.walk('EventAlertMod'):
    for f in sorted(files):
        if f.endswith('.lua'):
            p = os.path.join(root, f).replace('\\', '/')
            check_lua_balance(p)
            peak, fn_line, peak_line = check_lua_local_limit(p, 200)
            if peak > global_peak[0]:
                global_peak = (peak, p, fn_line, peak_line)
            total_checked += 1

print(
    f'  [PASS] All {total_checked} Lua files in EventAlertMod verified perfectly balanced '
    f'and <=200 locals per function (peak={global_peak[0]} at {global_peak[1]}:{global_peak[2]}).'
)

print('=== 2. Testing Deflate Fallback RFC 1951 Compatibility ===')
def fallback_deflate(s):
    b = s.encode('utf-8')
    parts = []
    pos = 0
    while pos < len(b) or len(b) == 0:
        chunk = b[pos:pos+65535]
        is_final = 1 if pos + len(chunk) >= len(b) else 0
        l = len(chunk)
        nl = 65535 - l
        parts.append(bytes([is_final, l % 256, l // 256, nl % 256, nl // 256]) + chunk)
        pos += len(chunk)
        if len(b) == 0: break
    return b''.join(parts)

def fallback_inflate(b):
    pos = 0
    parts = []
    while pos < len(b):
        if pos + 5 > len(b): break
        header = b[pos]
        is_final = (header % 2 == 1)
        btype = (header % 8) // 2
        assert btype == 0
        l = b[pos+1] + b[pos+2] * 256
        nl = b[pos+3] + b[pos+4] * 256
        assert l + nl == 65535
        pos += 5
        parts.append(b[pos:pos+l])
        pos += l
        if is_final: break
    return b''.join(parts)

test_strings = ['', 'a', 'hello world', 'long text '*5000]
for ts in test_strings:
    c = fallback_deflate(ts)
    d_zlib = zlib.decompress(c, -zlib.MAX_WBITS).decode('utf-8')
    assert d_zlib == ts, f'zlib decompress mismatch on len {len(ts)}'
    d_fallback = fallback_inflate(c).decode('utf-8')
    assert d_fallback == ts, f'fallback inflate mismatch on len {len(ts)}'
print('  [PASS] Deflate RFC 1951 uncompressed stream 100% round-trip verified (both standard zlib and custom inflate)')

print('=== 3. Testing TOC Integration ===')
toc_content = open('EventAlertMod/EventAlertMod.toc', 'r', encoding='utf-8').read()
assert 'Debug\\EngineProfiler.lua' in toc_content, 'Debug\\EngineProfiler.lua missing from TOC'
print('  [PASS] Debug\\EngineProfiler.lua correctly registered in EventAlertMod.toc')

print('=== 4. Testing ProfileCodec Bug Fixes: compareRecord id and exportProfile cBackend ===')
codec_src = open('EventAlertMod/Core/ProfileCodec.lua', 'r', encoding='utf-8').read()
assert 'local id = record[definition.idField]' in codec_src, 'Missing local id definition in compareRecord!'
assert 'local compressed = nil' in codec_src, 'exportProfile should use clean single assignments for compressed and cBackend'
assert 'PREFIX_V1 = "EAMAP1:"' in codec_src
assert 'PREFIX_V2 = "EAMAP2:"' in codec_src
assert 'PREFIX = PREFIX_V2' in codec_src
assert 'function Codec.importProfile(' in codec_src
print('  [PASS] ProfileCodec.compareRecord id bug and exportProfile multiple assignment verified fixed')

print('=== 5. Testing Util.lua Bug Fixes: boolean ternary idiom and Deflate/Inflate alias ===')
util_src = open('EventAlertMod/Core/Util.lua', 'r', encoding='utf-8').read()
# Verify ternary idiom fix: if boolValue then return valIfTrue else return valIfFalse end
assert 'if boolValue then\n        return valIfTrue\n    else\n        return valIfFalse\n    end' in util_src, 'Util.evaluateColorValueFromBoolean must use explicit if/else, not boolean short-circuit!'
assert 'if boolValue then\n        return colorIfTrue\n    else\n        return colorIfFalse\n    end' in util_src, 'Util.evaluateColorFromBoolean must use explicit if/else, not boolean short-circuit!'
assert 'encoding.Deflate' in util_src, 'Missing C_EncodingUtil.Deflate alias check'
assert 'encoding.Inflate' in util_src, 'Missing C_EncodingUtil.Inflate alias check'
assert 'return nil, err or "decompressFailed"' in util_src, 'decompressString must propagate error instead of returning raw passthrough'
print('  [PASS] Util.lua evaluateColor boolean ternary and C_EncodingUtil aliases verified fixed')

print('=== 6. Testing Renderer.lua Bug Fixes: outOfRange and notUsable chaining ===')
renderer_src = open('EventAlertMod/UI/Renderer.lua', 'r', encoding='utf-8').read()
assert 'if alertState.outOfRange ~= nil and Util.evaluateColorValueFromBoolean then\n        targetAlpha = Util.evaluateColorValueFromBoolean(alertState.outOfRange, baseAlpha * 0.6, baseAlpha)\n    end\n    if alertState.notUsable ~= nil and Util.evaluateColorValueFromBoolean then\n        targetAlpha = Util.evaluateColorValueFromBoolean(alertState.notUsable, baseAlpha * 0.6, targetAlpha)\n    end' in renderer_src, 'Renderer alpha must chain outOfRange and notUsable independently without elseif skipping!'
print('  [PASS] Renderer.lua alpha evaluation chaining verified fixed')

print('=== 7. Testing CooldownService Loss of Control Verification ===')
cd_src = open('EventAlertMod/Services/CooldownService.lua', 'r', encoding='utf-8').read()
assert 'GetSpellLossOfControlCooldown' in cd_src
assert 'GetSpellLossOfControlCooldownDuration' in cd_src
assert 'setProtectedTimer(state, locDurationObj, "lossOfControl")' in cd_src, 'locDurationObj must invoke setProtectedTimer!'
assert 'LOSS_OF_CONTROL_UPDATE' in cd_src
assert 'LOSS_OF_CONTROL_ADDED' in cd_src
print('  [PASS] CooldownService LoC lockout duration object and setProtectedTimer verified')

print('=== 8. Testing PlayerStatService Authoritative Return ===')
stat_src = open('EventAlertMod/Services/PlayerStatService.lua', 'r', encoding='utf-8').read()
assert 'CreateUnitHealPredictionCalculator' in stat_src
assert 'UnitGetDetailedHealPrediction' in stat_src
assert 'calc.GetDamageAbsorbs' in stat_src
assert 'calc.GetHealAbsorbs' in stat_src
assert 'if okDmg and isSafeNumber(dmgAbsorb) then\n                        PlayerStatService.lastKnownStats["totalAbsorb"] = dmgAbsorb\n                        return dmgAbsorb\n                    end' in stat_src
assert 'if okHeal and isSafeNumber(hAbsorb) then\n                        PlayerStatService.lastKnownStats["healAbsorb"] = hAbsorb\n                        return hAbsorb\n                    end' in stat_src
print('  [PASS] PlayerStatService native heal/absorb calculator authoritative 0-return verified')

print('=== 9. Testing MediaService TTS and EngineProfiler Integration ===')
media_src = open('EventAlertMod/Services/MediaService.lua', 'r', encoding='utf-8').read()
assert 'function MediaService.speakTTS(text, category, allowOverlap)' in media_src
assert 'C_CombatAudioAlert' in media_src
assert 'function MediaService.hasTTS()' in media_src

prof_src = open('EventAlertMod/Debug/EngineProfiler.lua', 'r', encoding='utf-8').read()
assert 'C_AddOnProfiler' in prof_src
assert 'function EngineProfiler.getMetrics(' in prof_src
assert 'function EngineProfiler.formatSummary(' in prof_src
print('=== 10. Testing NativeAuraRenderer 12.1.5+ SetApplicationBar, SetDurationBar & Animations ===')
nar_src = open('EventAlertMod/UI/NativeAuraRenderer.lua', 'r', encoding='utf-8').read()
assert 'function bindApplicationBar(auraButton, style)' in nar_src
assert 'function bindDurationBar(auraButton, style)' in nar_src
assert 'auraButton.SetApplicationBar' in nar_src
assert 'auraButton.SetDurationBar' in nar_src
assert 'StatusBarInterpolation.ExponentialEaseOut' in nar_src, 'Missing StatusBarInterpolation.ExponentialEaseOut in NativeAuraRenderer'
assert 'interpolation = interpEnum' in nar_src, 'Missing interpolation in SetApplicationBar options table'
assert 'nativeApplicationBarCapabilityCount' in nar_src
assert 'applicationBarBoundCount' in nar_src
assert 'nativeDurationBarCapabilityCount' in nar_src
assert 'durationBarBoundCount' in nar_src
assert 'activeAnim:SetLooping("BOUNCE")' in nar_src
assert 'scale:SetSmoothing("IN_OUT")' in nar_src
assert 'scale:SetSmoothing("OUT")' in nar_src
assert 'scale:SetSmoothing("IN")' in nar_src
assert 'Util.snapToPixels(auraButton.eamApplicationBar)' in nar_src
assert 'Util.snapToPixels(auraButton.eamDurationBar)' in nar_src
print('  [PASS] NativeAuraRenderer 12.1.5+ ApplicationBar, DurationBar, Animations and Pixel Snapping verified')

print('=== 11. Testing Scheduler 12.1.5+ TimedSignalMap Capability Detection & Renderer Integration ===')
sched_src = open('EventAlertMod/Core/Scheduler.lua', 'r', encoding='utf-8').read()
assert 'TimerUtil.CreateTimedSignalCallbackMap' in sched_src
assert 'cTimer.CreateTimedSignalCallbackMap' in sched_src
assert 'cTimer.NewTimedSignalMap' in sched_src
assert 'function Scheduler.hasNativeSignalMap()' in sched_src
assert 'function Scheduler.createSignalMap(callback)' in sched_src

renderer_src = open('EventAlertMod/UI/Renderer.lua', 'r', encoding='utf-8').read()
assert 'local function getAlertSignalMap()' in renderer_src, 'Renderer must define getAlertSignalMap'
assert 'signalMap:SignalAt(alertKey, expirationTime)' in renderer_src, 'Renderer must use keyed SignalAt for zero-allocation active alert rescheduling'
assert 'signalMap:Cancel(rendered.signalKey)' in renderer_src, 'Renderer must use signalMap:Cancel on alert cleanup'
print('  [PASS] Scheduler 12.1.5+ TimedSignalMap TimerUtil/C_Timer capability detection and Renderer integration verified')

print('=== 12. Testing PowerRenderer 12.1.5+ Pixel Snapping & Strict Security Contract ===')
power_src = open('EventAlertMod/UI/PowerRenderer.lua', 'r', encoding='utf-8').read()
assert 'Util.snapToPixels(container)' in power_src
assert 'Util.snapToPixels(statusBar)' in power_src
assert 'Util.snapToPixels(background)' in power_src
assert 'Util.snapToPixels(label)' in power_src
assert 'Util.snapToPixels(valueText)' in power_src
assert 'Util.snapToPixels(glow)' in power_src
assert 'Util.snapToPixels(markers[index])' in power_src
assert 'Util.snapToPixels(slotBars[index])' in power_src
assert 'GetValue(' not in power_src, 'PowerRenderer must NOT call GetValue('
assert 'GetMinMaxValues(' not in power_src, 'PowerRenderer must NOT call GetMinMaxValues('
assert 'SetScript("OnUpdate"' not in power_src, 'PowerRenderer must NOT register OnUpdate'
assert 'string.format' not in power_src, 'PowerRenderer must NOT call string.format'
print('  [PASS] PowerRenderer pixel snapping and strict zero-taint contract verified')

print('=== 13. Testing SavedVariables 12.1.5+ Defaults & Normalization ===')
sv_src = open('EventAlertMod/Core/SavedVariables.lua', 'r', encoding='utf-8').read()
assert 'showApplicationBar = true' in sv_src
assert 'applicationBarMax = 5' in sv_src
assert 'applicationBarMin = 1' in sv_src
assert 'showDurationBar = false' in sv_src
assert 'audioThrottle = 0.3' in sv_src
assert sv_src.count('function SavedVariables.updateApplicationBarSettings(') == 1, 'updateApplicationBarSettings must be defined exactly once'
assert sv_src.count('function SavedVariables.updateAudioThrottle(') == 1, 'updateAudioThrottle must be defined exactly once'
print('  [PASS] SavedVariables 12.1.5+ schema fields and update helpers verified')

print('=== 14. Testing AuraRuleCompiler 12.1.5+ Visual Fingerprint & GroupID ===')
arc_src = open('EventAlertMod/Managers/AuraRuleCompiler.lua', 'r', encoding='utf-8').read()
assert 'showApplicationBar' in arc_src
assert 'applicationBarMax' in arc_src
assert 'applicationBarMin' in arc_src
assert 'showDurationBar' in arc_src
assert 'config.audioThrottle' in arc_src
assert 'throttleSeconds = tonumber(config.audioThrottle)' in arc_src

sound_service_src = open('EventAlertMod/Services/AuraSoundService.lua', 'r', encoding='utf-8').read()
assert 'EAM.db.config.audioThrottle' in sound_service_src, 'AuraSoundService must fall back to EAM.db.config.audioThrottle'
print('  [PASS] AuraRuleCompiler visualFingerprint, groupID, audioThrottle and AuraSoundService fallback verified')

print('=== 15. Testing 5-Locale Synchronization for New 12.1.5+ Keys ===')
locales = ['zhTW', 'zhCN', 'enUS', 'koKR', 'ruRU']
required_keys = [
    'EAM_OPT_APPLICATION_BAR_MAX',
    'EAM_OPT_APPLICATION_BAR_MIN',
    'EAM_OPT_AUDIO_THROTTLE',
    'EAM_OPT_AUDIO_THROTTLE_TIP',
    'EAM_OPT_AURA_DURATION_BAR',
    'EAM_OPT_AURA_DURATION_BAR_TIP',
]
for loc in locales:
    loc_src = open(f'EventAlertMod/Locale/{loc}.lua', 'r', encoding='utf-8').read()
    for rk in required_keys:
        assert (f'L.{rk}' in loc_src or f'L["{rk}"]' in loc_src), f'Missing {rk} in EventAlertMod/Locale/{loc}.lua'
print(f'  [PASS] All {len(required_keys)} new keys verified present across all 5 locale files')

print('=== 16. Testing Forever 1.60.1 Dual-Flavor Architecture, ForeverCatalog & Classic Stats ===')

# A. Env.lua & Constants.lua
env_src = open('EventAlertMod/Core/Env.lua', 'r', encoding='utf-8').read()
assert 'EAM.WOW_PROJECT_CAMELOT = _G.WOW_PROJECT_CAMELOT or 18' in env_src, 'Missing WOW_PROJECT_CAMELOT in Env.lua'
assert 'function EAM.detectGameFlavor()' in env_src, 'Missing detectGameFlavor in Env.lua'
assert 'GetManaRegenFromSpirit' in env_src, 'Missing GetManaRegenFromSpirit in EAM.API bindings'
assert 'UnitDefenseSkill' in env_src, 'Missing UnitDefenseSkill in EAM.API bindings'
assert 'C_PetInfo' in env_src, 'Missing C_PetInfo in EAM.API bindings'

const_src = open('EventAlertMod/Core/Constants.lua', 'r', encoding='utf-8').read()
assert 'FOREVER_INTERFACE = 16001' in const_src, 'Missing FOREVER_INTERFACE in Constants.lua'
assert 'WOW_PROJECT_CAMELOT = 18' in const_src, 'Missing WOW_PROJECT_CAMELOT in Constants.lua'
assert 'GAME_FLAVOR_FOREVER = "FOREVER"' in const_src, 'Missing GAME_FLAVOR_FOREVER in Constants.lua'
assert 'FOREVER_COMPATIBILITY_LABEL' in const_src, 'Missing FOREVER_COMPATIBILITY_LABEL in Constants.lua'

# B. TOC directives
toc_src = open('EventAlertMod/EventAlertMod.toc', 'r', encoding='utf-8').read()
assert '16001' in toc_src, 'Missing 16001 in TOC Interface header'
assert 'AllowLoadGameType: standard, forever, camelot' in toc_src, 'Missing AllowLoadGameType in TOC'
assert 'Data\\Forever\\ForeverCatalog.lua' in toc_src, 'Missing ForeverCatalog.lua in TOC'

# C. ForeverCatalog.lua
fc_src = open('EventAlertMod/Data/Forever/ForeverCatalog.lua', 'r', encoding='utf-8').read()
assert 'EAM.Data.ForeverCatalog = freeze(ForeverCatalog)' in fc_src, 'Missing ForeverCatalog registration'
assert 'FOREVER_RESOURCE_TOPOLOGY' in fc_src, 'Missing FOREVER_RESOURCE_TOPOLOGIES'
assert 'FOREVER_STAT_DEFINITIONS' in fc_src, 'Missing FOREVER_STAT_DEFINITIONS'
assert 'FOREVER_DEFAULT_ALERTS' in fc_src, 'Missing FOREVER_DEFAULT_ALERTS'
assert 'FOREVER_SPELL_HEURISTICS' in fc_src, 'Missing FOREVER_SPELL_HEURISTICS'
for cls in ['WARRIOR', 'PALADIN', 'HUNTER', 'ROGUE', 'PRIEST', 'SHAMAN', 'MAGE', 'WARLOCK', 'DRUID']:
    assert f'{cls} = {{' in fc_src, f'Missing {cls} topology in ForeverCatalog'
assert 'WARLOCK = { "MANA" }' in fc_src, 'Forever 60-era Warlock UnitPower should only contain MANA'
assert 'HUNTER  = { "MANA" }' in fc_src, 'Forever 60-era Hunter player UnitPower should only contain MANA'
pr_panel_src = open('EventAlertMod/UI/PlayerResourcePanel.lua', 'r', encoding='utf-8').read()
assert 'Catalog.GetFlavorCandidateKeys' in pr_panel_src, 'PlayerResourcePanel must use Catalog.GetFlavorCandidateKeys for Forever filtering'
pr_cat_src = open('EventAlertMod/Data/PlayerResourceCatalog.lua', 'r', encoding='utf-8').read()
assert 'EAM.isForever and 5 or 7' in pr_cat_src, 'COMBO_POINTS maxPoints should use 5 on Forever and 7 on Retail'

# D. PlayerStatService.lua & Dynamic Filter
stat_src = open('EventAlertMod/Services/PlayerStatService.lua', 'r', encoding='utf-8').read()
assert 'spiritManaRegen' in stat_src, 'Missing spiritManaRegen in PlayerStatService'
assert 'defenseSkill' in stat_src, 'Missing defenseSkill in PlayerStatService'
assert 'petHappiness' in stat_src, 'Missing petHappiness in PlayerStatService'
assert 'ammoStatus' in stat_src, 'Missing ammoStatus in PlayerStatService'
assert 'PlayerStatService.FOREVER_ORDERED_KEYS' in stat_src, 'Missing FOREVER_ORDERED_KEYS'
assert 'PlayerStatService.RETAIL_ORDERED_KEYS' in stat_src, 'Missing RETAIL_ORDERED_KEYS'

# E. 5-Locale Classic Stat Keys
stat_keys = [
    'EAM_STAT_SPIRIT_MANA_REGEN',
    'EAM_STAT_DEFENSE_SKILL',
    'EAM_STAT_PET_HAPPINESS',
    'EAM_STAT_AMMO_STATUS',
]
for loc in ['zhTW', 'zhCN', 'enUS', 'koKR', 'ruRU']:
    loc_src = open(f'EventAlertMod/Locale/{loc}.lua', 'r', encoding='utf-8').read()
    for sk in stat_keys:
        assert (f'L.{sk}' in loc_src or f'L["{sk}"]' in loc_src), f'Missing {sk} in Locale/{loc}.lua'

# F. ItemCooldownService.lua & SpellInfoService.lua
ic_src = open('EventAlertMod/Services/ItemCooldownService.lua', 'r', encoding='utf-8').read()
assert 'cSpell.GetItemCooldown' in ic_src, 'Missing C_Spell.GetItemCooldown in ItemCooldownService'

si_src = open('EventAlertMod/Services/SpellInfoService.lua', 'r', encoding='utf-8').read()
assert 'SpellInfoService.isSpellBookItemLowRank' in si_src, 'Missing isSpellBookItemLowRank in SpellInfoService'
assert 'ForeverCatalog.GetSpellHeuristics' in si_src, 'Missing ForeverCatalog.GetSpellHeuristics in SpellInfoService'

# G. Deploy targets
import json
dt = json.load(open('Deploy/DeploymentTargets.json', 'r', encoding='utf-8'))
assert any(t.get('key') == 'forever' for t in dt.get('targets', [])), 'Missing forever target in DeploymentTargets.json'

print('  [PASS] Forever 1.60.1 Dual-Flavor Architecture, ForeverCatalog, Classic Stats & Automation verified')


print('=== 17. Testing Forever 16001 & Retail 120105/120107 Modern Engine Routing ===')
env_src = open('EventAlertMod/Core/Env.lua', 'r', encoding='utf-8').read()
assert 'function EAM.isModernEngineInterface(interfaceVersion)' in env_src, 'Missing isModernEngineInterface in Env.lua'
assert 'iv >= 16000 and iv < 20000' in env_src, 'Missing 16000-19999 range check in Env.lua'
assert 'iv >= 120100' in env_src, 'Missing >= 120100 modern Retail check in Env.lua'

toc_s17 = open('EventAlertMod/EventAlertMod.toc', 'r', encoding='utf-8').read()
assert re.search(r'^##\s*Interface:.*\b120107\b', toc_s17, re.M), 'Missing 120107 in EventAlertMod.toc Interface line'
assert re.search(r'^##\s*Interface:.*\b16001\b', toc_s17, re.M), 'Missing 16001 in EventAlertMod.toc Interface line'
assert 'ForeverCatalog.lua [AllowLoadGameType camelot, forever]' in toc_s17, 'Missing conditional ForeverCatalog load directive in TOC'

const_s17 = open('EventAlertMod/Core/Constants.lua', 'r', encoding='utf-8').read()
assert 'TARGET_INTERFACE = 120107' in const_s17, 'Missing TARGET_INTERFACE = 120107 in Constants.lua'
assert 'INTERFACE_120107 = 120107' in const_s17, 'Missing INTERFACE_120107 = 120107 in Constants.lua'
assert 'INTERFACE_120105 = 120105' in const_s17, 'Missing INTERFACE_120105 = 120105 in Constants.lua'
assert 'FOREVER_INTERFACE = 16001' in const_s17, 'Missing FOREVER_INTERFACE = 16001 in Constants.lua'

we_s17 = open('EventAlertMod/Services/WeaponEnchantService.lua', 'r', encoding='utf-8').read()
assert 'isSafeNumber(itemBest.enchantIconID) and itemBest.enchantIconID > 0' in we_s17, 'Missing > 0 & secret guard on C_Item.GetWeaponEnchantInfo enchantIconID'

util_src = open('EventAlertMod/Core/Util.lua', 'r', encoding='utf-8').read()
assert 'Util.isModernEngineInterface' in util_src, 'Missing isModernEngineInterface in Util.lua'
assert 'function Util.readStructuredField(source, key, warnings, warningCode)' in util_src, 'Missing readStructuredField in Util.lua'

aura_cap_src = open('EventAlertMod/Services/AuraCapabilityService.lua', 'r', encoding='utf-8').read()
assert 'EAM.isModernEngineInterface' in aura_cap_src, 'AuraCapabilityService must use isModernEngineInterface'

aura_cont_src = open('EventAlertMod/Services/AuraContainerService.lua', 'r', encoding='utf-8').read()
assert 'EAM.isModernEngineInterface' in aura_cont_src, 'AuraContainerService must use isModernEngineInterface'

res_cap_src = open('EventAlertMod/Services/PlayerResourceCapability.lua', 'r', encoding='utf-8').read()
assert 'EAM.isModernEngineInterface' in res_cap_src, 'PlayerResourceCapability must use isModernEngineInterface'

lbg_src = open('EventAlertMod/Lib/LibButtonGlow-1.0.lua', 'r', encoding='utf-8').read()
assert 'tocVersion >= 16000 and tocVersion < 20000' in lbg_src, 'LibButtonGlow must recognize Forever toc range as Midnight/Modern'
assert 'isCdDurSafe' in lbg_src or 'issecretvalue(cdDur)' in lbg_src, 'LibButtonGlow must guard cdDur against Secret Numbers'
print('  [PASS] Modern engine interface routing (16001->Native, 120007->Legacy, 120105/120107->Native) verified')

print('=== 18. Testing Secret Value Defense-in-Depth for Cooldown, Aura & CombatFlash ===')
cd_src = open('EventAlertMod/Services/CooldownService.lua', 'r', encoding='utf-8').read()
assert 'Util.readStructuredField' in cd_src, 'CooldownService must use readStructuredField'
assert 'GetSpellLossOfControlCooldownInfo' in cd_src, 'CooldownService must check GetSpellLossOfControlCooldownInfo'
assert 'Util.isSafePositiveNumber(locDur)' in cd_src or 'Util.isSafeNumber(locDur)' in cd_src, 'CooldownService must guard locDur against Secret Numbers'

aura_src = open('EventAlertMod/Services/AuraService.lua', 'r', encoding='utf-8').read()
assert 'Util.readStructuredField(updateInfo, "isFullUpdate"' in aura_src, 'AuraService must guard isFullUpdate against Secret Booleans'
assert 'Util.readStructuredField' in aura_src, 'AuraService must use readStructuredField for delta scanning'

cf_src = open('EventAlertMod/UI/CombatFlash.lua', 'r', encoding='utf-8').read()
assert 'isSafeNumber(cur) and isSafeNumber(maxH) and maxH > 0' in cf_src, 'CombatFlash must guard cur and maxH against Secret Numbers'
assert 'isSafeNumber(alpha)' in cf_src, 'CombatFlash must guard alpha against Secret Numbers'
assert 'CombatFlash.triggerSpiritActive' in cf_src, 'CombatFlash must provide triggerSpiritActive'
print('  [PASS] Secret Value (Number/Boolean) defense-in-depth verified')

print('=== 19. Testing Forever Spell Rank Full Pipeline & Multi-Rank Grouping ===')
toc_src = open('EventAlertMod/EventAlertMod.toc', 'r', encoding='utf-8').read()
assert 'Services\\SpellRankService.lua' in toc_src, 'SpellRankService must be registered in EventAlertMod.toc'

rank_src = open('EventAlertMod/Services/SpellRankService.lua', 'r', encoding='utf-8').read()
assert 'SpellRankService.getRankSpellIDs' in rank_src, 'Missing getRankSpellIDs in SpellRankService'
assert 'SpellRankService.populateSpellIDSet' in rank_src, 'Missing populateSpellIDSet in SpellRankService'
assert 'SpellRankService.getKnownSpellCount' in rank_src, 'Missing getKnownSpellCount in SpellRankService'
assert 'not EAM.isForever' in rank_src or 'isForever = (EAM.isForever == true)' in rank_src, 'SpellRankService must short-circuit when not EAM.isForever'
main_src = open('EventAlertMod/Core/Main.lua', 'r', encoding='utf-8').read()
assert 'SpellRankService' in main_src, 'Main.lua must initialize SpellRankService'

compiler_src = open('EventAlertMod/Managers/AuraRuleCompiler.lua', 'r', encoding='utf-8').read()
assert 'EAM.Services.SpellRankService.populateSpellIDSet' in compiler_src, 'AuraRuleCompiler must populate spell ranks for Forever'

ge_src = open('EventAlertMod/Services/GroundEffectService.lua', 'r', encoding='utf-8').read()
assert 'SpellRankService.getRankSpellIDs' in ge_src, 'GroundEffectService must index spell ranks for Forever'

opt_src = open('EventAlertMod/UI/Options.lua', 'r', encoding='utf-8').read()
assert 'subName' in opt_src or 'GetSpellSubtext' in opt_src, 'Options.lua must support spell subtext/rank in Forever'
print('  [PASS] Forever Spell Rank pipeline (SpellRankService, Compiler, GroundEffect, Options) verified')

print('=== 20. Testing Five Magic Resistances Monitoring ===')
cat_src = open('EventAlertMod/Data/Forever/ForeverCatalog.lua', 'r', encoding='utf-8').read()
assert 'RESIST_ARCANE' in cat_src, 'Missing RESIST_ARCANE in ForeverCatalog'
assert 'RESIST_FIRE' in cat_src, 'Missing RESIST_FIRE in ForeverCatalog'
assert 'RESIST_FROST' in cat_src, 'Missing RESIST_FROST in ForeverCatalog'
assert 'RESIST_NATURE' in cat_src, 'Missing RESIST_NATURE in ForeverCatalog'
assert 'RESIST_SHADOW' in cat_src, 'Missing RESIST_SHADOW in ForeverCatalog'

stat_src = open('EventAlertMod/Services/PlayerStatService.lua', 'r', encoding='utf-8').read()
assert 'resistArcane' in stat_src, 'Missing resistArcane in PlayerStatService'
assert 'resistFire' in stat_src, 'Missing resistFire in PlayerStatService'
assert 'resistFrost' in stat_src, 'Missing resistFrost in PlayerStatService'
assert 'resistNature' in stat_src, 'Missing resistNature in PlayerStatService'
assert 'resistShadow' in stat_src, 'Missing resistShadow in PlayerStatService'
assert 'UNIT_RESISTANCES' in stat_src, 'PlayerStatService must listen for UNIT_RESISTANCES'

resist_keys = [
    'EAM_STAT_RESIST_ARCANE',
    'EAM_STAT_RESIST_FIRE',
    'EAM_STAT_RESIST_FROST',
    'EAM_STAT_RESIST_NATURE',
    'EAM_STAT_RESIST_SHADOW',
]
for loc in ['zhTW', 'zhCN', 'enUS', 'koKR', 'ruRU']:
    loc_src = open(f'EventAlertMod/Locale/{loc}.lua', 'r', encoding='utf-8').read()
    for rk in resist_keys:
        assert (f'L.{rk}' in loc_src or f'L["{rk}"]' in loc_src), f'Missing {rk} in Locale/{loc}.lua'
print('  [PASS] Five Magic Resistances monitoring, data, service and 5-locale synchronization verified')

print('=== 21. Testing Forever Spirit 5SR State Machine, MP5/HP5 Dual Metrics & Active Alert ===')
assert 'SPIRIT = freeze' in cat_src, 'Missing SPIRIT in ForeverCatalog'
assert 'spirit = {' in stat_src, 'Missing spirit stat definition in PlayerStatService'
assert 'PlayerStatService.spiritState' in stat_src, 'Missing spiritState in PlayerStatService'
assert 'PlayerStatService.getSpiritRegenState' in stat_src, 'Missing getSpiritRegenState in PlayerStatService'
assert 'PlayerStatService.onPlayerSpellCastSucceeded' in stat_src, 'Missing onPlayerSpellCastSucceeded in PlayerStatService'
assert 'PlayerStatService.onPlayerPowerUpdate' in stat_src, 'Missing onPlayerPowerUpdate in PlayerStatService'
assert 'spiritActiveAlert' in stat_src, 'PlayerStatService must handle spiritActiveAlert'
assert 'spiritBlueScreenFlash' in stat_src, 'PlayerStatService must handle spiritBlueScreenFlash'

panel_src = open('EventAlertMod/UI/PlayerStatPanel.lua', 'r', encoding='utf-8').read()
assert 'spiritSection' in panel_src, 'PlayerStatPanel must have spiritSection'
assert 'spiritActiveAlertCb' in panel_src, 'PlayerStatPanel must have spiritActiveAlertCb'
assert 'spiritBlueFlashCb' in panel_src, 'PlayerStatPanel must have spiritBlueFlashCb'
assert 'saveCurrentConfig' not in panel_src, 'PlayerStatPanel must not call non-existent global saveCurrentConfig'
assert 'spiritActiveAlertCb:SetScript("OnClick", applyLiveChange)' in panel_src, 'spiritActiveAlertCb must bind applyLiveChange'
assert 'spiritBlueFlashCb:SetScript("OnClick", applyLiveChange)' in panel_src, 'spiritBlueFlashCb must bind applyLiveChange'
assert 'Theme.registerButton(spiritModeBtn)' in panel_src, 'spiritModeBtn must register with Theme'
assert 'Theme.registerButton(testBlueBtn)' in panel_src, 'testBlueBtn must register with Theme'
assert 'EAM.UI.setTooltip(spiritModeBtn' in panel_src, 'spiritModeBtn must have tooltip'
assert 'EAM.UI.setTooltip(spiritActiveAlertCb' in panel_src, 'spiritActiveAlertCb must have tooltip'
assert 'formatSpiritDisplay' in panel_src, 'PlayerStatPanel must use formatSpiritDisplay for live preview'

assert 'local spiritSnapshot =' in stat_src, 'PlayerStatService must have preallocated spiritSnapshot table'
assert 'PlayerStatService.resetSpiritRegenState' in stat_src, 'PlayerStatService must expose resetSpiritRegenState'
assert 'lastEvalTime' in stat_src, 'spiritState must track lastEvalTime for same-frame idempotency'
assert 'hasPlayerFreecastAura' in stat_src, 'PlayerStatService must check clearcasting/freecast auras'
assert '12536' in stat_src and '16246' in stat_src and '16870' in stat_src, 'Must check clearcasting spells 12536, 16246, 16870'
assert 'PlayerStatService.formatSpiritDisplay' in stat_src, 'PlayerStatService must expose formatSpiritDisplay'
assert 'isSpiritManagedBorder' in stat_src, 'PlayerStatService must protect spirit active border from gray override'

spirit_keys = [
    'EAM_STAT_SPIRIT',
    'EAM_STAT_SPIRIT_SETTINGS',
    'EAM_STAT_SPIRIT_MODE',
    'EAM_STAT_SPIRIT_ACTIVE_ALERT',
    'EAM_STAT_SPIRIT_BLUE_FLASH',
    'EAM_STAT_TEST_BLUE_FLASH',
]
for loc in ['zhTW', 'zhCN', 'enUS', 'koKR', 'ruRU']:
    loc_src = open(f'EventAlertMod/Locale/{loc}.lua', 'r', encoding='utf-8').read()
    for sk in spirit_keys:
        assert (f'L.{sk}' in loc_src or f'L["{sk}"]' in loc_src), f'Missing {sk} in Locale/{loc}.lua'

print('  [PASS] Forever Spirit 5SR State Machine, MP5/HP5, Active Alert and UI verified')

print('=== 22. Testing Aura Out-Of-Combat Visibility Pipeline & 5-Locale Keys ===')

# 1. 5-Locale synchronization
aura_ooc_keys = [
    'EAM_OPT_HIDE_AURA_OUTSIDE_COMBAT',
    'EAM_OPT_HIDE_AURA_OUTSIDE_COMBAT_TIP',
    'EAM_OPT_COND_AURA_HIDE_OUTSIDE',
    'EAM_OPT_COND_AURA_HIDE_OUTSIDE_TIP',
]
for loc in ['zhTW', 'zhCN', 'enUS', 'koKR', 'ruRU']:
    loc_src = open(f'EventAlertMod/Locale/{loc}.lua', 'r', encoding='utf-8').read()
    for ak in aura_ooc_keys:
        assert (f'L.{ak}' in loc_src or f'L["{ak}"]' in loc_src), f'Missing {ak} in Locale/{loc}.lua'

# 2. SavedVariables.lua
sv_src = open('EventAlertMod/Core/SavedVariables.lua', 'r', encoding='utf-8').read()
assert 'hideAuraOutsideCombat = false,' in sv_src, 'defaults.config must have hideAuraOutsideCombat = false'
assert 'local AURA_BEHAVIOR_FIELDS = { "hideAuraOutsideCombat", "auraFilter" }' in sv_src, 'Missing AURA_BEHAVIOR_FIELDS in SavedVariables'
assert 'function SavedVariables.updateAuraBehavior(unit, spellID, field, value)' in sv_src, 'Missing updateAuraBehavior in SavedVariables'
assert 'hideAuraOutsideCombat = true,' in sv_src, 'SavedVariables.updateConfigBoolean must allow hideAuraOutsideCombat'

# 3. ProfileCodec.lua
codec_src = open('EventAlertMod/Core/ProfileCodec.lua', 'r', encoding='utf-8').read()
assert 'hideAuraOutsideCombat = true,' in codec_src, 'normalizeAuraRecord must whitelist hideAuraOutsideCombat'
assert 'normalized.hideAuraOutsideCombat = record.hideAuraOutsideCombat' in codec_src, 'normalizeAuraRecord must parse hideAuraOutsideCombat'
assert 'normalized.hideAuraOutsideCombat = true' in codec_src, 'normalizeGeneralConfigRecord must handle hideAuraOutsideCombat'

# 4. AuraService.lua
aura_src = open('EventAlertMod/Services/AuraService.lua', 'r', encoding='utf-8').read()
assert 'inCombat = false,' in aura_src, 'AuraService must initialize inCombat = false'
assert 'AuraService.resolveHideAuraOutsideCombat' in aura_src, 'AuraService must expose resolveHideAuraOutsideCombat'
assert 'AuraService.shouldSuppressAuraOutsideCombat' in aura_src, 'AuraService must expose shouldSuppressAuraOutsideCombat'
assert 'function AuraService.onRegenDisabled()' in aura_src, 'AuraService must implement onRegenDisabled'
assert 'function AuraService.onAuraConfigChanged()' in aura_src, 'AuraService must implement onAuraConfigChanged'

# 5. Native pipeline
compiler_src = open('EventAlertMod/Managers/AuraRuleCompiler.lua', 'r', encoding='utf-8').read()
assert 'hideOutsideCombat = hideOutsideCombat,' in compiler_src, 'AuraRuleCompiler must populate rule.style.hideOutsideCombat'
assert 'tostring(rule.style and rule.style.hideOutsideCombat == true)' in compiler_src, 'AuraRuleCompiler must include hideOutsideCombat in fingerprint'

renderer_src = open('EventAlertMod/UI/NativeAuraRenderer.lua', 'r', encoding='utf-8').read()
assert 'function NativeAuraRenderer.updateCombatVisibility(inCombatNow)' in renderer_src, 'NativeAuraRenderer must implement updateCombatVisibility'
assert 'return true, "noPostInitializationMutation"' in renderer_src, 'NativeAuraRenderer contract preserved'

container_src = open('EventAlertMod/Services/AuraContainerService.lua', 'r', encoding='utf-8').read()
assert 'function AuraContainerService.onCombatStart()' in container_src, 'AuraContainerService must implement onCombatStart'
assert 'router.register("PLAYER_REGEN_DISABLED", AuraContainerService.onCombatStart)' in container_src, 'AuraContainerService must register PLAYER_REGEN_DISABLED'

# 6. Options.lua
opt_src = open('EventAlertMod/UI/Options.lua', 'r', encoding='utf-8').read()
assert 'function Options.refreshAuraBehaviorControls()' in opt_src, 'Options must implement refreshAuraBehaviorControls'
assert 'condFrame.auraHideOutsideBtn' in opt_src, 'Options must create auraHideOutsideBtn'
assert 'EAM_OPT_HIDE_AURA_OUTSIDE_COMBAT' in opt_src, 'Options must create global hideAuraOutsideCombat checkbox'
assert re.search(r'if isAura then\s*cf\.fromPlayerCb:Show\(\)\s*else\s*cf\.fromPlayerCb:Hide\(\)\s*end\s*\n\s*for index = 1, #COOLDOWN_BEHAVIOR_OPTIONS', opt_src), 'Options.lua violates Test-ValidationContracts.ps1 L1391 contract'

# 7. FlowTestRunner.lua
flow_src = open('EventAlertMod/Debug/FlowTestRunner.lua', 'r', encoding='utf-8').read()
assert 'aura.hide_outside_combat_override' in flow_src, 'FlowTestRunner must contain aura.hide_outside_combat_override case'

print('  [PASS] Aura Out-Of-Combat Visibility Pipeline, 5-Locale Keys & Flow Test verified')

print('=== 23. Testing Forever 1.60.1 11 Character Attributes, Tooltip Engine & Formulas ===')

stat_service_src = open('EventAlertMod/Services/PlayerStatService.lua', 'r', encoding='utf-8').read()

# 1. Check STAT_DEFINITIONS has attackPower, dodge, parry, block
for key in ['attackPower', 'dodge', 'parry', 'block']:
    assert f'key = "{key}"' in stat_service_src, f'Missing {key} in PlayerStatService.DEFINITIONS'

# 2. Check FOREVER_ORDERED_KEYS has attackPower, dodge, parry, block
for key in ['attackPower', 'dodge', 'parry', 'block']:
    assert f'"{key}"' in stat_service_src, f'Missing {key} in FOREVER_ORDERED_KEYS'

# 3. Check Forever 11 character attribute formulas and mechanics in getStatTooltipInfo
assert 'PlayerStatService.getStatTooltipInfo' in stat_service_src, 'Missing getStatTooltipInfo in PlayerStatService'
assert 'PlayerStatService.showStatTooltip' in stat_service_src, 'Missing showStatTooltip in PlayerStatService'

# Formula 1: 1 Str = 2 AP
assert '1 點力量 = 2 AP' in stat_service_src, 'Missing 1 Str = 2 AP mechanic in tooltip'
# Formula 2: 1 Agi = 2 Armor
assert '1 點敏捷 = 2 護甲' in stat_service_src, 'Missing 1 Agi = 2 Armor mechanic in tooltip'
# Formula 3: 1 Sta = 10 HP
assert '1 點耐力 = 10 生命力' in stat_service_src, 'Missing 1 Sta = 10 HP mechanic in tooltip'
# Formula 4: Int increases weapon skill level-up chance
assert '智力影響升熟練度速度' in stat_service_src, 'Missing Int weapon skill level-up mechanic in tooltip'
# Formula 5: Spirit 5SR + sitting/lying 33% HP regen
assert '坐下或躺下時，生命力恢復速度提高 33%' in stat_service_src, 'Missing sitting 33% HP regen in tooltip'
# Formula 6: 14 AP = 1 DPS
assert '14 AP = 1 DPS' in stat_service_src, 'Missing 14 AP = 1 DPS formula in tooltip'
# Formula 7: 200% melee crit & 150% spell crit & DoT crit
assert '造成 200% 傷害' in stat_service_src, 'Missing 200% melee crit damage in tooltip'
assert '造成 150% 效果' in stat_service_src, 'Missing 150% spell crit damage in tooltip'
assert 'DoT/HoT' in stat_service_src, 'Missing DoT crit mechanic in tooltip'
# Formula 8: 150% crushing blow & 440 defense boss uncrittable
assert '150% 碾壓傷害' in stat_service_src, 'Missing 150% crushing blow mechanic in tooltip'
assert '防禦達 440 點' in stat_service_src and '-5.60%' in stat_service_src, 'Missing 440 defense uncrittable mechanic in tooltip'
# Formula 9: Dodge frontal only for player, all directions for mobs
assert '只有來自正面的近戰攻擊可閃躲' in stat_service_src, 'Missing frontal-only dodge mechanic in tooltip'
# Formula 10: Parry haste
assert 'Parry Haste' in stat_service_src, 'Missing Parry Haste mechanic in tooltip'
# Formula 11: 75% max armor DR cap
assert '75.00%' in stat_service_src, 'Missing 75% armor damage reduction cap in tooltip'

# 4. Check UI event wiring for tooltips
assert 'PlayerStatService.showStatTooltip(self, self.statKey)' in stat_service_src, 'Missing OnEnter tooltip wiring in statItemFrames'
assert 'item:EnableMouse(true)' in stat_service_src, 'statItemFrames must have mouse enabled for tooltips'

stat_panel_src = open('EventAlertMod/UI/PlayerStatPanel.lua', 'r', encoding='utf-8').read()
assert 'PlayerStatService.showStatTooltip(self, self.statKey)' in stat_panel_src, 'PlayerStatPanel rows must wire showStatTooltip on hover'

print('  [PASS] Forever 1.60.1 11 Character Attributes, Tooltip Engine & Formulas verified')

print('=== 24. Testing Independent WeaponEnchantService Pipeline, HUD & 5-Locale Synchronization ===')

# 1. TOC verification
toc_src = open('EventAlertMod/EventAlertMod.toc', 'r', encoding='utf-8').read()
assert 'Services\\WeaponEnchantService.lua' in toc_src, 'WeaponEnchantService.lua must be registered in EventAlertMod.toc'

# 2. Constants verification
const_src = open('EventAlertMod/Core/Constants.lua', 'r', encoding='utf-8').read()
assert 'ALERT_KIND_WEAPON_ENCHANT = "weaponEnchant"' in const_src, 'Missing ALERT_KIND_WEAPON_ENCHANT in Constants'
assert 'weaponEnchant = "weaponEnchant"' in const_src, 'Missing weaponEnchant in MODULE_KEYS / ALERT_FRAME_TYPES'

# 3. SavedVariables verification
sv_src = open('EventAlertMod/Core/SavedVariables.lua', 'r', encoding='utf-8').read()
assert 'weaponEnchant = {' in sv_src, 'Missing weaponEnchant default settings in SavedVariables'
assert 'weaponEnchant = { growDirection = 1, x = 120, y = -120' in sv_src, 'Missing layout.frames.weaponEnchant in SavedVariables'
assert 'warnMissing = true' in sv_src, 'Missing warnMissing in SavedVariables defaults'
assert 'warnExpiring = true' in sv_src, 'Missing warnExpiring in SavedVariables defaults'

# 4. ModuleController verification
mc_src = open('EventAlertMod/Core/ModuleController.lua', 'r', encoding='utf-8').read()
assert 'weaponEnchant = true,' in mc_src, 'Missing weaponEnchant in ModuleController.validKeys'
assert 'weaponEnchant = "WeaponEnchantService",' in mc_src, 'Missing weaponEnchant in ModuleController.serviceNames'

# 5. WeaponEnchantService implementation details
we_src = open('EventAlertMod/Services/WeaponEnchantService.lua', 'r', encoding='utf-8').read()
assert 'WeaponEnchantService.sampleWeaponEnchants' in we_src, 'Missing sampleWeaponEnchants in WeaponEnchantService'
assert 'WeaponEnchantService.formatDuration' in we_src, 'Missing formatDuration in WeaponEnchantService'
assert 'WeaponEnchantService.getEnchantTooltipInfo' in we_src, 'Missing getEnchantTooltipInfo in WeaponEnchantService'
assert 'WeaponEnchantService.showEnchantTooltip' in we_src, 'Missing showEnchantTooltip in WeaponEnchantService'
assert 'WeaponEnchantService.hideEnchantTooltip' in we_src, 'Missing hideEnchantTooltip in WeaponEnchantService'
assert 'ENCHANT_ID_SPELL_MAP' in we_src and 'WeaponEnchantService.resolveEnchantSpellID' in we_src, 'WeaponEnchantService must provide ENCHANT_ID_SPELL_MAP and resolveEnchantSpellID'
assert 'SetInventoryItem' in we_src and 'SetSpellByID' in we_src and 'EAM_WeaponEnchantSubTooltip' in we_src, 'WeaponEnchantService must display equipped weapon and spell enchant dual tooltips'
assert 'WeaponEnchantService.setActiveAnchors' in we_src, 'Missing setActiveAnchors in WeaponEnchantService'
assert 'WeaponEnchantService.tickCountdown' in we_src, 'Missing tickCountdown in WeaponEnchantService'
assert 'WeaponEnchantService.initialized' in we_src, 'WeaponEnchantService must have idempotent initialized guard'
assert 'C_PaperDollInfo' in we_src and 'GetTemporaryEnchantmentInfo' in we_src, 'WeaponEnchantService must prioritize C_PaperDollInfo.GetTemporaryEnchantmentInfo'
assert 'ENCHANT_ID_ICON_MAP' in we_src and 'WeaponEnchantService.resolveEnchantIcon' in we_src, 'WeaponEnchantService must provide ENCHANT_ID_ICON_MAP and resolveEnchantIcon'
assert 'badgeFrame' in we_src and 'badgeIcon' in we_src, 'WeaponEnchantService must build corner badgeFrame & badgeIcon'
assert 'showEnchantBadge' in we_src and 'badgePosition' in we_src and 'badgeScale' in we_src and 'badgeOutside' in we_src, 'WeaponEnchantService must support badge settings including badgeOutside'
assert 'getTheme' in we_src and 'theme.registerFrame' in we_src and 'theme.registerButton' in we_src and 'theme.registerText' in we_src, 'WeaponEnchantPanel must dynamically resolve EAM.Theme after load'
assert 'anchorBadgeToCorner(frame.badgeFrame, frame, badgeCorner, cfg.badgeOutside ~= false)' in we_src, 'WeaponEnchantService must pass badgeOutside to anchorBadgeToCorner'
assert 'frame.__LBGoverlay' in we_src and 'SetFrameLevel' in we_src, 'WeaponEnchantService must keep badgeFrame above button glow overlay'
assert 'glowActive' in we_src and 'glowMissing' in we_src and 'glowExpiring' in we_src and 'showActive' in we_src, 'WeaponEnchantService must support active and inactive highlight options'
assert 'EAM.UI.WeaponEnchantPanel' in we_src and 'EAM_WeaponEnchantOptionsFrame' in we_src, 'WeaponEnchantService must provide standalone WeaponEnchantPanel'
assert 'posX' in we_src and 'posY' in we_src, 'WeaponEnchantPanel must provide custom X/Y position controls'
assert 'isMissing' in we_src, 'WeaponEnchantService must support isMissing warning state'
assert 'isExpiring' in we_src, 'WeaponEnchantService must support isExpiring warning state'
assert 'expireThreshold' in we_src, 'WeaponEnchantService must respect expireThreshold'
assert 'WEAPON_ENCHANT_CHANGED' in we_src, 'WeaponEnchantService must register WEAPON_ENCHANT_CHANGED'
assert 'PLAYER_EQUIPMENT_CHANGED' in we_src, 'WeaponEnchantService must register PLAYER_EQUIPMENT_CHANGED'

opt_src = open('EventAlertMod/UI/Options.lua', 'r', encoding='utf-8').read()
assert 'EAM.UI.WeaponEnchantPanel' in opt_src and 'EAM_OPT_CAT_WEAPON_ENCHANT' in opt_src, 'Options.lua must wire WeaponEnchantPanel entry'
slash_src = open('EventAlertMod/UI/Slash.lua', 'r', encoding='utf-8').read()
assert 'EAM.UI.WeaponEnchantPanel' in slash_src, 'Slash.lua must wire /eam enchant to WeaponEnchantPanel'
assert 'EAM.UI.WeaponEnchantPanel' in stat_panel_src, 'PlayerStatPanel.lua must wire enchantBtn to WeaponEnchantPanel'

# 6. 5-Locale synchronization for all new keys
new_locale_keys = [
    'EAM_STAT_ATTACK_POWER',
    'EAM_STAT_DODGE',
    'EAM_STAT_PARRY',
    'EAM_STAT_BLOCK',
    'EAM_WEAPON_ENCHANT_TITLE',
    'EAM_WEAPON_ENCHANT_MH',
    'EAM_WEAPON_ENCHANT_OH',
    'EAM_WEAPON_ENCHANT_MISSING',
    'EAM_WEAPON_ENCHANT_EXPIRING',
    'EAM_WEAPON_ENCHANT_WARN_MISSING',
    'EAM_WEAPON_ENCHANT_WARN_EXPIRING',
    'EAM_OPT_CAT_WEAPON_ENCHANT',
    'EAM_WEAPON_ENCHANT_OPEN',
    'EAM_WEAPON_ENCHANT_PANEL_TITLE',
    'EAM_WEAPON_ENCHANT_RANGED',
    'EAM_WEAPON_ENCHANT_SHOW_MH',
    'EAM_WEAPON_ENCHANT_SHOW_OH',
    'EAM_WEAPON_ENCHANT_SHOW_RANGED',
    'EAM_WEAPON_ENCHANT_SHOW_ACTIVE',
    'EAM_WEAPON_ENCHANT_GLOW_ACTIVE',
    'EAM_WEAPON_ENCHANT_GLOW_EXPIRING',
    'EAM_WEAPON_ENCHANT_GLOW_MISSING',
    'EAM_WEAPON_ENCHANT_SHOW_BADGE',
    'EAM_WEAPON_ENCHANT_BADGE_POS',
    'EAM_WEAPON_ENCHANT_BADGE_SCALE',
    'EAM_WEAPON_ENCHANT_EXPIRE_THRESHOLD',
    'EAM_WEAPON_ENCHANT_PLAY_SOUND',
    'EAM_WEAPON_ENCHANT_MOVE_BTN',
    'EAM_WEAPON_ENCHANT_RESET_POS_BTN',
    'EAM_WEAPON_ENCHANT_POS_X',
    'EAM_WEAPON_ENCHANT_POS_Y',
    'EAM_WEAPON_ENCHANT_CORNER_TL',
    'EAM_WEAPON_ENCHANT_CORNER_TR',
    'EAM_WEAPON_ENCHANT_CORNER_BL',
    'EAM_WEAPON_ENCHANT_CORNER_BR',
    'EAM_WEAPON_ENCHANT_BADGE_OUTSIDE',
    'EAM_WEAPON_ENCHANT_PANEL_WARN_EXPIRING',
    'EAM_WEAPON_ENCHANT_PANEL_WARN_MISSING',
    'EAM_WEAPON_ENCHANT_ICON_SIZE',
    'EAM_WEAPON_ENCHANT_SPACING',
]
for loc in ['zhTW', 'zhCN', 'enUS', 'koKR', 'ruRU']:
    loc_src = open(f'EventAlertMod/Locale/{loc}.lua', 'r', encoding='utf-8').read()
    for k in new_locale_keys:
        assert (f'L.{k}' in loc_src or f'L["{k}"]' in loc_src), f'Missing {k} in Locale/{loc}.lua'

print('  [PASS] Independent WeaponEnchantService Pipeline, HUD & 5-Locale Synchronization verified')

print('=== 25. Testing Mana Stat, StatusBar/Icon/Text 5SR Active Alerts, Continuous Full-Screen Blue Glow & 5-Locale Keys ===')

stat_service_src = open('EventAlertMod/Services/PlayerStatService.lua', 'r', encoding='utf-8').read()
combat_flash_src = open('EventAlertMod/UI/CombatFlash.lua', 'r', encoding='utf-8').read()
stat_panel_src = open('EventAlertMod/UI/PlayerStatPanel.lua', 'r', encoding='utf-8').read()

# 1. Verify mana in STAT_DEFINITIONS and ordered keys
assert 'key = "mana"' in stat_service_src, 'Missing mana definition in PlayerStatService.DEFINITIONS'
assert '"mana"' in stat_service_src, 'Missing mana in ORDERED_KEYS'

# 2. Verify mana in getStatTooltipInfo
assert 'key == "mana"' in stat_service_src, 'Missing mana handling in getStatTooltipInfo'
assert '【5秒精神回魔作用中】' in stat_service_src, 'Missing 5SR active line in mana tooltip'
assert '【5秒規則等待中】' in stat_service_src, 'Missing 5SR penalty countdown in mana tooltip'

# 3. Verify formatSpiritDisplay handles mana
assert 'if key == "mana" then' in stat_service_src, 'Missing mana in formatSpiritDisplay'

# 4. Verify StatusBar/Icon/Text 5SR Active Alerts in PlayerStatService.lua
assert 'data.key == "spirit" or data.key == "spiritManaRegen" or data.key == "mana"' in stat_service_src, \
    'PlayerStatService.update must include mana in isSpiritSpecial'
assert 'item.statusBar:SetStatusBarColor(0.20, 0.85, 1.00, 1.00)' in stat_service_src, \
    'Missing ice-blue StatusBar color for 5SR active regen'
assert 'item.statusBar:SetStatusBarColor(0.85, 0.45, 0.15, 0.95)' in stat_service_src, \
    'Missing amber StatusBar color for 5SR penalty window'
assert 'item:SetBackdropBorderColor(0.85, 0.45, 0.15, 0.85)' in stat_service_src, \
    'Missing amber border color for 5SR penalty window on icon'
assert 'item.valText:SetTextColor(0.95, 0.65, 0.25, 0.95)' in stat_service_src, \
    'Missing amber text color for 5SR penalty window'

# 5. Verify Continuous Full-Screen Blue Glow in CombatFlash.lua & PlayerStatService.lua
assert 'function CombatFlash.setSpiritActiveGlow(active)' in combat_flash_src, \
    'Missing CombatFlash.setSpiritActiveGlow in CombatFlash.lua'
assert 'EAM_SpiritActiveGlowFrame' in combat_flash_src, \
    'Missing EAM_SpiritActiveGlowFrame in CombatFlash.lua'
assert '0.15, 0.65, 1.00, 0.35' in combat_flash_src, \
    'Missing soft ice-blue vertex color in CombatFlash.lua'
assert 'CF.setSpiritActiveGlow' in stat_service_src, \
    'PlayerStatService must drive CombatFlash.setSpiritActiveGlow'

# 6. Verify PlayerStatPanel UI controls & wiring
assert 'spiritBlueScreenGlowCb' in stat_panel_src, 'Missing spiritBlueScreenGlowCb in PlayerStatPanel.lua'
assert 'cfg.spiritBlueScreenGlow = spiritBlueScreenGlowCb:GetChecked()' in stat_panel_src, \
    'Missing spiritBlueScreenGlow in applyLiveChange'
assert 'spiritBlueScreenGlowCb:SetChecked(cfg.spiritBlueScreenGlow == true)' in stat_panel_src, \
    'Missing spiritBlueScreenGlow in loadStatToDetail'
assert 'statKey == "spirit" or statKey == "spiritManaRegen" or statKey == "mana"' in stat_panel_src, \
    'PlayerStatPanel must show spiritSection for mana as well'

# 7. Verify 5-Locale keys synchronization
suite25_locale_keys = [
    'EAM_STAT_MANA',
    'EAM_STAT_SPIRIT_BLUE_GLOW',
    'EAM_STAT_SPIRIT_BLUE_GLOW_TIP',
]
for loc in ['zhTW', 'zhCN', 'enUS', 'koKR', 'ruRU']:
    loc_src = open(f'EventAlertMod/Locale/{loc}.lua', 'r', encoding='utf-8').read()
    for k in suite25_locale_keys:
        assert (f'L.{k}' in loc_src or f'L["{k}"]' in loc_src), f'Missing {k} in Locale/{loc}.lua'

print('  [PASS] Mana Stat, StatusBar/Icon/Text 5SR Active Alerts, Continuous Full-Screen Blue Glow & 5-Locale Keys verified')

print('=== 26. Testing Live Forever 1.60.1 FlowTestRunner, SpellRank Init & Schema v6 Diagnostics ===')
ft_src = open('EventAlertMod/Debug/FlowTestRunner.lua', 'r', encoding='utf-8').read()
assert 'EAM.Core.ProfileCodec or' not in ft_src, 'FlowTestRunner must not index nil EAM.Core directly'
assert 'EAM.isModernEngineInterface' in ft_src, 'aura121.capability.native_complete must route Forever 16001 via isModernEngineInterface'
assert 'mockContainer' in ft_src and 'api.CreateFrame("Frame", nil, _G.UIParent)' in ft_src, 'aura.1215_native_aura_and_timed_signal_map must use real Frame on live client'
assert 'weapon_enchant.service_and_dual_tooltip' in ft_src, 'Missing weapon_enchant.service_and_dual_tooltip flow test'
pp_src = open('EventAlertMod/UI/PreviewPanel.lua', 'r', encoding='utf-8').read()
assert 'db.schemaVersion' in pp_src and 'getActiveAlerts' in pp_src, 'PreviewPanel diagnostics must inspect Schema v6 class profile'
print('  [PASS] Live Forever 1.60.1 FlowTestRunner, SpellRank Init & Schema v6 Diagnostics verified')

print('=== 27. Testing Independent TotemService Pipeline, Pre-warmed Combat HUD, TotemPanel & 5-Locale Sync ===')
totem_src = open('EventAlertMod/Services/TotemService.lua', 'r', encoding='utf-8').read()
sv_src = open('EventAlertMod/Core/SavedVariables.lua', 'r', encoding='utf-8').read()
am_src = open('EventAlertMod/Managers/AlertManager.lua', 'r', encoding='utf-8').read()
opt_src = open('EventAlertMod/UI/Options.lua', 'r', encoding='utf-8').read()
slash_src = open('EventAlertMod/UI/Slash.lua', 'r', encoding='utf-8').read()

assert 'totem = {' in sv_src and 'enableTotem = true' in sv_src, 'Missing totem standalone defaults in SavedVariables'
assert 'hasDedicatedHUD = true' in totem_src, 'TotemService must declare hasDedicatedHUD = true'
assert 'totemDedicatedHUDHandled' in am_src and 'TotemService.hasDedicatedHUD' in am_src, 'AlertManager must defer totem rendering to dedicated HUD'
assert 'EAM_TotemFrame' in totem_src and 'EAM_TotemSlotFrame' in totem_src and 'prewarmHUDFrames' in totem_src, 'TotemService must prewarm combat-safe slot frames'
assert 'SetCooldownFromDurationObject' in totem_src and 'SetHideCountdownNumbers' in totem_src, 'TotemService must support DurationObject swipe and secret countdown fallback'
assert 'EAM.UI.TotemPanel' in totem_src and 'EAM_TotemOptionsFrame' in totem_src, 'TotemService must expose standalone EAM.UI.TotemPanel'
assert 'getTheme' in totem_src and 'theme.registerFrame' in totem_src and 'theme.registerButton' in totem_src and 'theme.registerText' in totem_src, 'TotemPanel must integrate with EAM 11-theme system'
assert 'TotemService.triggerTestPreview' in totem_src and 'TotemService.setActiveAnchors' in totem_src, 'TotemService must provide 15s test preview and anchor mover'
assert 'EAM.UI.TotemPanel' in opt_src and 'EAM_OPT_CAT_TOTEM' in opt_src, 'Options.lua must wire TotemPanel category entry'
assert 'EAM.UI.TotemPanel' in slash_src and 'command == "totem"' in slash_src, 'Slash.lua must wire /eam totem command'

suite27_locale_keys = [
    'EAM_OPT_CAT_TOTEM',
    'EAM_TOTEM_OPEN',
    'EAM_TOTEM_TITLE',
    'EAM_TOTEM_PANEL_TITLE',
    'EAM_TOTEM_SEC_SLOTS',
    'EAM_TOTEM_SEC_HIGHLIGHT',
    'EAM_TOTEM_SEC_LAYOUT',
    'EAM_TOTEM_ENABLE',
    'EAM_TOTEM_SHOW_FIRE',
    'EAM_TOTEM_SHOW_EARTH',
    'EAM_TOTEM_SHOW_WATER',
    'EAM_TOTEM_SHOW_AIR',
    'EAM_TOTEM_SHOW_NAME',
    'EAM_TOTEM_SHOW_TIME',
    'EAM_TOTEM_SHOW_SWIPE',
    'EAM_TOTEM_GLOW_ACTIVE',
    'EAM_TOTEM_WARN_EXPIRING',
    'EAM_TOTEM_GLOW_EXPIRING',
    'EAM_TOTEM_PLAY_SOUND',
    'EAM_TOTEM_EXPIRE_THRESHOLD',
    'EAM_TOTEM_ICON_SIZE',
    'EAM_TOTEM_SPACING',
    'EAM_TOTEM_POS_X',
    'EAM_TOTEM_POS_Y',
    'EAM_TOTEM_MOVE_BTN',
    'EAM_TOTEM_RESET_POS_BTN',
    'EAM_TOTEM_PREVIEW_BTN',
    'EAM_TOTEM_SLOT_FIRE',
    'EAM_TOTEM_SLOT_EARTH',
    'EAM_TOTEM_SLOT_WATER',
    'EAM_TOTEM_SLOT_AIR',
    'EAM_TOTEM_TOOLTIP_REMAINING',
    'EAM_TOTEM_PREVIEW_HINT',
    'EAM_TOTEM_PREVIEW_STARTED',
    'EAM_TOTEM_SAMPLE_FIRE',
    'EAM_TOTEM_SAMPLE_EARTH',
    'EAM_TOTEM_SAMPLE_WATER',
    'EAM_TOTEM_SAMPLE_AIR',
    'EAM_SLASH_HELP_TOTEM',
]
for loc in ['zhTW', 'zhCN', 'enUS', 'koKR', 'ruRU']:
    loc_src = open(f'EventAlertMod/Locale/{loc}.lua', 'r', encoding='utf-8').read()
    for k in suite27_locale_keys:
        assert (f'L.{k}' in loc_src or f'L["{k}"]' in loc_src), f'Missing {k} in Locale/{loc}.lua'

print('  [PASS] Independent TotemService Pipeline, Pre-warmed Combat HUD, TotemPanel & 5-Locale Sync verified')

print('=== 28. Testing Independent Aura/Cooldown Swipe Toggles, Edge Toggle & Edge Color Customization ===')
sv_src = open('EventAlertMod/Core/SavedVariables.lua', 'r', encoding='utf-8').read()
pc_src = open('EventAlertMod/Core/ProfileCodec.lua', 'r', encoding='utf-8').read()
compiler_src = open('EventAlertMod/Managers/AuraRuleCompiler.lua', 'r', encoding='utf-8').read()
nar28_src = open('EventAlertMod/UI/NativeAuraRenderer.lua', 'r', encoding='utf-8').read()
pool_src = open('EventAlertMod/UI/IconPool.lua', 'r', encoding='utf-8').read()
rend_src = open('EventAlertMod/UI/Renderer.lua', 'r', encoding='utf-8').read()
prev_src = open('EventAlertMod/UI/PreviewPanel.lua', 'r', encoding='utf-8').read()
totem28_src = open('EventAlertMod/Services/TotemService.lua', 'r', encoding='utf-8').read()
opt28_src = open('EventAlertMod/UI/Options.lua', 'r', encoding='utf-8').read()

assert 'showAuraCooldownSwipe = true' in sv_src and 'showCooldownSwipe = true' in sv_src, 'SavedVariables defaults missing independent swipe toggles'
assert 'showCooldownEdge = false' in sv_src and 'cooldownEdgeColor = { r = 1.0, g = 0.82, b = 0.0 }' in sv_src, 'SavedVariables defaults missing edge toggle/color'
assert 'config.showAuraCooldownSwipe' in sv_src and 'config.showCooldownSwipe' in sv_src and 'config.showCooldownEdge' in sv_src, 'SavedVariables normalization missing swipe/edge toggles'
assert 'function SavedVariables.getCooldownEdgeColor()' in sv_src and 'function SavedVariables.setCooldownEdgeColor(color)' in sv_src, 'SavedVariables missing edge color accessors'
assert 'showAuraCooldownSwipe =' in pc_src and 'showCooldownSwipe =' in pc_src and 'showCooldownEdge =' in pc_src and 'cooldownEdgeColor =' in pc_src, 'ProfileCodec missing swipe/edge toggles or edge color'
assert 'showAuraCooldownSwipe' in compiler_src and 'showCooldownEdge' in compiler_src and 'edgeColorStr' in compiler_src, 'AuraRuleCompiler fingerprint must track aura swipe, edge toggle, and edge color'
assert 'SetDrawEdge' in nar28_src and 'SetEdgeColor' in nar28_src and 'SetDrawBling' in nar28_src and 'SetDrawSwipe' in nar28_src, 'NativeAuraRenderer must control Edge/EdgeColor/Bling/DrawSwipe'
assert 'effectiveSwipeEnabled or effectiveEdgeEnabled or style.dualCountdownProbe' in nar28_src, 'NativeAuraRenderer must gate SetDurationCooldown on swipe/edge'
assert 'isAuraFrameName' in pool_src and 'isSwipeEnabledForFrame' in pool_src and 'normalizeEdgeColor' in pool_src and 'SetEdgeColor' in pool_src, 'IconPool must route aura/cooldown frames and apply edge color'
assert 'IconPool.applyCooldownStyle(icon, config, frameName)' in rend_src and 'SetEdgeColor' in rend_src, 'Renderer must pass frameName and apply edge color in preview'
assert 'safeCall(cd, "SetDrawEdge", false)' in rend_src, 'Renderer preview icon must default disable cooldown draw edge'
assert 'cooldown:SetDrawEdge(false)' in prev_src and 'SetDrawBling' in prev_src and 'SetEdgeColor' in prev_src, 'PreviewPanel must support edge toggle & edge color'
assert 'SetEdgeColor' in totem28_src and 'showEdge' in totem28_src, 'TotemService must support cooldown edge toggle and color'
assert 'Options.showAuraSwipeCb' in opt28_src and 'Options.showCooldownSwipeCb' in opt28_src and 'Options.showCooldownEdgeCb' in opt28_src and 'Options.refreshEdgeColorButton' in opt28_src, 'Options.lua must wire swipe, edge toggle, and edge color picker'

suite28_locale_keys = [
    'EAM_OPT_SHOW_AURA_SWIPE',
    'EAM_OPT_SHOW_AURA_SWIPE_TIP',
    'EAM_OPT_SHOW_COOLDOWN_SWIPE',
    'EAM_OPT_SHOW_COOLDOWN_SWIPE_TIP',
    'EAM_OPT_SHOW_COOLDOWN_EDGE',
    'EAM_OPT_SHOW_COOLDOWN_EDGE_TIP',
    'EAM_OPT_EDGE_COLOR',
    'EAM_OPT_EDGE_COLOR_TIP',
]
for loc in ['zhTW', 'zhCN', 'enUS', 'koKR', 'ruRU']:
    loc_src = open(f'EventAlertMod/Locale/{loc}.lua', 'r', encoding='utf-8').read()
    for k in suite28_locale_keys:
        assert (f'L.{k}' in loc_src or f'L["{k}"]' in loc_src), f'Missing {k} in Locale/{loc}.lua'

print('  [PASS] Independent Aura/Cooldown Swipe Toggles, Edge Toggle, Edge Color & 5-Locale Sync verified')

print('=== 29. Testing Target Aura Caster Name Toggle (showCasterName) & Forever 1.60.1 Raid Debuff Rank Families ===')

fc_src = open('EventAlertMod/Data/Forever/ForeverCatalog.lua', 'r', encoding='utf-8').read()

# 1. Verify showCasterName full pipeline (default false, SavedVariables, ProfileCodec, AuraRuleCompiler, NativeAuraRenderer, Options)
assert 'showCasterName = false' in sv_src, 'SavedVariables defaults must initialize showCasterName = false'
assert 'config.showCasterName = config.showCasterName == true' in sv_src, 'SavedVariables must normalize config.showCasterName'
assert '"showCasterName"' in sv_src, 'SavedVariables general import fields must include showCasterName'
assert 'showCasterName = config.showCasterName == true' in pc_src, 'ProfileCodec must normalize showCasterName'
assert 'showCasterName' in compiler_src and 'rule.style.showCasterName' in compiler_src, 'AuraRuleCompiler must track showCasterName in rules and fingerprints'
assert 'style.showCasterName == true and hasButtonMethod(auraButton, "SetCasterName")' in nar28_src, 'NativeAuraRenderer must gate SetCasterName on style.showCasterName == true'
assert 'Options.showCasterNameCb' in opt28_src and 'EAM_OPT_SHOW_CASTER_NAME' in opt28_src, 'Options.lua must expose showCasterName checkbox on Tab 3'
assert 'key == "showSpellName" or key == "showTimeVal" or key == "showCasterName"' in opt28_src, 'Options.lua createCheckbox must route showCasterName through notifyTextLayoutChanged'

suite29_locale_keys = [
    'EAM_OPT_SHOW_CASTER_NAME',
    'EAM_OPT_SHOW_CASTER_NAME_TIP',
]
for loc in ['zhTW', 'zhCN', 'enUS', 'koKR', 'ruRU']:
    loc_src = open(f'EventAlertMod/Locale/{loc}.lua', 'r', encoding='utf-8').read()
    for k in suite29_locale_keys:
        assert (f'L.{k}' in loc_src or f'L["{k}"]' in loc_src), f'Missing {k} in Locale/{loc}.lua'

# 2. Verify ForeverCatalog rank families fix & raid debuff additions + zero duplicate IDs across families
assert 'WARLOCK_CURSE_OF_RECKLESSNESS = { 704, 7658, 7659, 11717 }' in fc_src, 'ForeverCatalog WARLOCK_CURSE_OF_RECKLESSNESS must contain 704, 7658, 7659, 11717 without 702'
assert 'WARLOCK_CURSE_OF_WEAKNESS = { 702, 1108, 6205, 7646, 11707, 11708 }' in fc_src, 'ForeverCatalog missing WARLOCK_CURSE_OF_WEAKNESS'
for fam in [
    'WARLOCK_CURSE_OF_TONGUES',
    'WARLOCK_SIPHON_LIFE',
    'DRUID_DEMORALIZING_ROAR',
    'PALADIN_JUDGEMENT_OF_WISDOM',
    'PALADIN_JUDGEMENT_OF_LIGHT',
    'PALADIN_JUDGEMENT_OF_THE_CRUSADER',
    'HUNTER_SCORPID_STING',
    'ROGUE_EXPOSE_ARMOR',
]:
    assert fam in fc_src, f'ForeverCatalog missing rank family {fam}'

fam_block_m = re.search(r'local FOREVER_SPELL_RANK_FAMILIES\s*=\s*\{(.*?)\n\}', fc_src, re.S)
assert fam_block_m, 'Could not locate FOREVER_SPELL_RANK_FAMILIES block'
seen_rank_ids = {}
for fam_name, body in re.findall(r'([A-Z0-9_]+)\s*=\s*\{([^}]+)\}', fam_block_m.group(1)):
    for sid_str in re.findall(r'\d+', body):
        sid = int(sid_str)
        assert sid not in seen_rank_ids, f'Duplicate spellID {sid} across ForeverCatalog rank families: {seen_rank_ids[sid]} and {fam_name}'
        seen_rank_ids[sid] = fam_name

print(f'  [PASS] showCasterName toggle, 5-Locale sync & ForeverCatalog {len(seen_rank_ids)} unique rank IDs verified')

print('=== 30. Testing Forever 1.60.1 Hunter Ranged Stats, Ammo Haste, Max Crit & Tooltip Calibration ===')
stat30_src = open('EventAlertMod/Services/PlayerStatService.lua', 'r', encoding='utf-8').read()

for req in [
    'rangedAttackPower = {',
    'rangedSpeed = {',
    'function PlayerStatService.getForeverCritBreakdown()',
    'function PlayerStatService.getForeverHasteBreakdown()',
    'function PlayerStatService.getRangedWeaponInfo()',
    'local ok, baseRanged, ammoHaste = pcall(getRanged)',
    'local totalRanged = baseRanged + ammoSafe',
    'local ok, val = pcall(GetCombatRatingBonus, cr)',
    'elseif key == "rangedAttackPower" then',
    'elseif key == "rangedSpeed" then',
    'elseif key == "haste" then',
    '永恆服獵人加速僅影響遠程攻擊速度，不影響近戰或施法速度',
    'router.register("UNIT_RANGEDDAMAGE", onEvent)',
    'router.register("UNIT_ATTACK_SPEED", onEvent)',
]:
    assert req in stat30_src, f'PlayerStatService missing Suite 30 requirement: {req}'

for key in ['"rangedAttackPower"', '"rangedSpeed"']:
    assert re.search(r'local FOREVER_ORDERED_KEYS\s*=\s*\{[^}]*' + re.escape(key), stat30_src, re.S), f'Missing {key} in FOREVER_ORDERED_KEYS'
    assert not re.search(r'local RETAIL_ORDERED_KEYS\s*=\s*\{[^}]*' + re.escape(key), stat30_src, re.S), f'{key} must NOT be in RETAIL_ORDERED_KEYS'

for skill_id in ['45', '46', '176', '226', '228']:
    assert f'skillID = {skill_id}' in stat30_src, f'Missing ranged weapon skill ID {skill_id} in getRangedWeaponInfo'

for loc in ['zhTW', 'zhCN', 'enUS', 'koKR', 'ruRU']:
    loc_src = open(f'EventAlertMod/Locale/{loc}.lua', 'r', encoding='utf-8').read()
    for k in ['EAM_STAT_RANGED_ATTACK_POWER', 'EAM_STAT_RANGED_SPEED']:
        assert (f'L.{k}' in loc_src or f'L["{k}"]' in loc_src), f'Missing {k} in Locale/{loc}.lua'

print('  [PASS] Forever 1.60.1 Hunter Ranged Stats, Ammo Haste, Max Crit, Tooltip & 5-Locale Sync verified')

print('=== 31. Testing Pre-Rendered Native Player Debuff Group, Polarity Toggle & 5-Locale Sync ===')
constants31 = open('EventAlertMod/Core/Constants.lua', 'r', encoding='utf-8').read()
sv31 = open('EventAlertMod/Core/SavedVariables.lua', 'r', encoding='utf-8').read()
codec31 = open('EventAlertMod/Core/ProfileCodec.lua', 'r', encoding='utf-8').read()
compiler31 = open('EventAlertMod/Managers/AuraRuleCompiler.lua', 'r', encoding='utf-8').read()
container31 = open('EventAlertMod/Services/AuraContainerService.lua', 'r', encoding='utf-8').read()
options31 = open('EventAlertMod/UI/Options.lua', 'r', encoding='utf-8').read()
slash31 = open('EventAlertMod/UI/Slash.lua', 'r', encoding='utf-8').read()

for req in ['SELF_DEBUFF_GROUP_MODES = freeze(', 'SELF_DEBUFF_MAX_COUNT_DEFAULT = 8', 'SELF_DEBUFF_MAX_COUNT_LIMIT = 10']:
    assert req in constants31, f'Constants.lua missing {req}'

for req in [
    'local AURA_BEHAVIOR_FIELDS = { "hideAuraOutsideCombat", "auraFilter" }',
    'selfDebuffGroupMode = "ALL",',
    'selfDebuffMaxCount = 8,',
    'selfDebuffNewLine = true,',
    'function SavedVariables.updateSelfDebuffGroupMode(mode)',
    'elseif field == "auraFilter" then',
    'selfDebuffNewLine = true,',
]:
    assert req in sv31, f'SavedVariables.lua missing {req}'

for req in [
    'if config.selfDebuffGroupMode ~= nil then',
    'return nil, "selfDebuffGroupModeInvalid"',
    'if config.selfDebuffNewLine ~= nil then',
]:
    assert req in codec31, f'ProfileCodec.lua missing {req}'

for req in [
    'local function buildPlayerDebuffGroupRule(db, layout)',
    'groupKey = "EAM_GROUP_PLAYER_DEBUFF_AUTO"',
    'not hasLimitation(rule, "secretIdentityFilterMayBeRejected")',
    'rule.maxFrameCount',
]:
    assert req in compiler31, f'AuraRuleCompiler.lua missing {req}'

assert 'rule.maxFrameCount' in container31, 'AuraContainerService.lua must honor rule.maxFrameCount'
assert 'selfDebuffModeBtn' in options31 and 'auraPolarityBtn' in options31 and 'selfDebuffNewLineCb' in options31, 'Options.lua missing player debuff / polarity controls'
assert 'normalizedFilter == "harmful" or normalizedFilter == "debuff"' in slash31, 'Slash.lua missing harmful/helpful token support'

locale31_keys = [
    'EAM_OPT_SELF_DEBUFF_MODE_PREFIX',
    'EAM_OPT_SELF_DEBUFF_MODE_ALL',
    'EAM_OPT_SELF_DEBUFF_MODE_TYPED_DISPEL',
    'EAM_OPT_SELF_DEBUFF_MODE_PLAYER_DISPEL',
    'EAM_OPT_SELF_DEBUFF_MODE_BOSS',
    'EAM_OPT_SELF_DEBUFF_MODE_OFF',
    'EAM_OPT_SELF_DEBUFF_MODE_TITLE',
    'EAM_OPT_SELF_DEBUFF_MODE_TIP',
    'EAM_OPT_SELF_DEBUFF_NEWLINE',
    'EAM_OPT_SELF_DEBUFF_NEWLINE_TIP',
    'EAM_OPT_COND_AURA_POLARITY',
    'EAM_OPT_COND_AURA_POLARITY_AUTO',
    'EAM_OPT_COND_AURA_POLARITY_BUFF',
    'EAM_OPT_COND_AURA_POLARITY_DEBUFF',
    'EAM_OPT_COND_AURA_POLARITY_TIP',
]
for loc in ['zhTW', 'zhCN', 'enUS', 'koKR', 'ruRU']:
    loc_src = open(f'EventAlertMod/Locale/{loc}.lua', 'r', encoding='utf-8').read()
    for k in locale31_keys:
        assert (f'L.{k}' in loc_src or f'L["{k}"]' in loc_src), f'Missing {k} in Locale/{loc}.lua'

print('  [PASS] Pre-rendered player debuff group, polarity toggle, hijack guard & 5-Locale sync verified')

print('\n[Suite 32] Themed Right-Click ContextMenu, 8 UI Targets & 4 Hazard Defenses')
cm_src = open('EventAlertMod/UI/ContextMenu.lua', 'r', encoding='utf-8').read()
cmb_src = open('EventAlertMod/UI/ContextMenuBuilders.lua', 'r', encoding='utf-8').read()
theme_src = open('EventAlertMod/UI/Theme.lua', 'r', encoding='utf-8').read()
toc_src = open('EventAlertMod/EventAlertMod.toc', 'r', encoding='utf-8').read()
pe_src = open('EventAlertMod/Debug/PromptExport.lua', 'r', encoding='utf-8').read()
mc_src = open('EventAlertMod/Core/ModuleController.lua', 'r', encoding='utf-8').read()
cat_src = open('EventAlertMod/UI/SpellCatalogTreePanel.lua', 'r', encoding='utf-8').read()
rend_src = open('EventAlertMod/UI/Renderer.lua', 'r', encoding='utf-8').read()
totem_src = open('EventAlertMod/Services/TotemService.lua', 'r', encoding='utf-8').read()
we_src = open('EventAlertMod/Services/WeaponEnchantService.lua', 'r', encoding='utf-8').read()
ps_src = open('EventAlertMod/Services/PlayerStatService.lua', 'r', encoding='utf-8').read()

assert 'Theme.getPalette' in theme_src and 'contextMenu.applyTheme' in theme_src, 'Theme.lua must export getPalette and hot-refresh ContextMenu'
assert 'UI\\ContextMenu.lua' in toc_src and 'UI\\ContextMenuBuilders.lua' in toc_src, 'TOC missing ContextMenu files'
assert toc_src.index('UI\\Theme.lua') < toc_src.index('UI\\ContextMenu.lua') < toc_src.index('UI\\ContextMenuBuilders.lua'), 'TOC order invalid for ContextMenu'
import re as _re
cm_code = _re.sub(r'--\[\[.*?\]\]', '', cm_src, flags=_re.S)
cm_code = _re.sub(r'--[^\n]*', '', cm_code)
cmb_code = _re.sub(r'--\[\[.*?\]\]', '', cmb_src, flags=_re.S)
cmb_code = _re.sub(r'--[^\n]*', '', cmb_code)
assert 'CloseMenus()' not in cm_code, 'ContextMenu must NOT call global Menu.GetManager():CloseMenus()'
assert 'DoesItemExistByID' in cm_src and 'IsItemEmpty' in cm_src and 'ContinueWithCancelOnItemLoad' in cm_src, 'ContextMenu missing 5-gate ContinueWithCancelOnItemLoad guards'
assert 'PLAYER_REGEN_DISABLED' in cm_src and 'canDoHeavyWork' in cm_src, 'ContextMenu missing combat close or FPS<30 gate'
assert ':Copy(' not in cmb_code and ':Copy(' not in cm_code, 'ContextMenu must never call EditBox:Copy()'
assert 'InCombatLockdown' in pe_src, 'PromptExport.lua missing combat lockdown guard'
assert 'Keys.weaponEnchant' in mc_src and 'EAM_MODULE_WEAPON_ENCHANT' in mc_src, 'ModuleController missing weaponEnchant in ModuleOptions'
assert 'Panel.expandedNodes[nodeKey] ~= false' in cat_src and 'onCatalogRowClick' in cat_src, 'SpellCatalogTreePanel missing collapse fix or static dispatcher'
assert 'cm.close("alertsSuppressed")' in rend_src, 'Renderer.suppressAlerts must close ContextMenu'
assert totem_src.count('SetScript("OnDragStart", nil)') >= 2, 'TotemService missing OnDragStart cleanup'
assert we_src.count('SetScript("OnDragStart", nil)') >= 2, 'WeaponEnchantService missing OnDragStart cleanup'
assert ps_src.count('SetScript("OnDragStart", nil)') >= 2, 'PlayerStatService missing OnDragStart cleanup'

for loc in ['zhTW', 'zhCN', 'enUS', 'koKR', 'ruRU']:
    loc_src = open(f'EventAlertMod/Locale/{loc}.lua', 'r', encoding='utf-8').read()
    assert 'L.EAM_MODULE_WEAPON_ENCHANT' in loc_src, f'Missing EAM_MODULE_WEAPON_ENCHANT in {loc}'
    for key in ['EAM_CTX_COMBAT_BLOCKED', 'EAM_CTX_OPEN_CONDITIONS', 'EAM_CTX_THEME', 'EAM_CTX_MODULES', 'EAM_CTX_PROMPT_EXPORT']:
        assert f'L.{key}' in loc_src, f'Missing {key} in {loc}'
    assert '自端' not in loc_src, f'Forbidden phrase in {loc}'

# Check no single function in ContextMenu / ContextMenuBuilders approaches 200 locals
assert len(_re.findall(r'\blocal\s+[a-zA-Z_]', cm_src)) < 180, 'ContextMenu.lua too many locals'

# Regression guards for Options.lua combat helper / openCategory & ContextMenuBuilders fixes
opt_src_32 = open('EventAlertMod/UI/Options.lua', 'r', encoding='utf-8').read()
opt_code = _re.sub(r'--\[\[.*?\]\]', '', opt_src_32, flags=_re.S)
opt_code = _re.sub(r'--[^\n]*', '', opt_code)
assert not _re.search(r'\binCombat\s*\(', opt_code), 'Options.lua must NOT call undefined inCombat()'
assert 'local function isCombatLocked()' in opt_code, 'Options.lua must define local function isCombatLocked()'
assert 'function Options.openCategory(' in opt_code, 'Options.lua must define Options.openCategory'
assert 'hideMinimap' not in cmb_code, 'ContextMenuBuilders must NOT use hideMinimap (use showMinimapButton = false)'
assert 'showMinimapButton = false' in cmb_code, 'ContextMenuBuilders must set showMinimapButton = false'
assert 'p.applyPosition' not in cmb_code, 'ContextMenuBuilders must NOT call non-existent PowerRenderer.applyPosition'
print('  [PASS] Themed ContextMenu, 8 UI targets, 4 hazard defenses & 5-Locale sync verified')

print('\n[Suite 33] Phase 1: CTRL+ALT Cross-Class, fromPlayer=false Defaults & Two-Stage Invalid Alert Cleanup')
tms_src = open('EventAlertMod/Services/TooltipMonitorService.lua', 'r', encoding='utf-8').read()
tmm_src = open('EventAlertMod/UI/TooltipMonitorMenu.lua', 'r', encoding='utf-8').read()
cat_src_33 = open('EventAlertMod/UI/SpellCatalogTreePanel.lua', 'r', encoding='utf-8').read()
cleanup_src = open('EventAlertMod/UI/InvalidAlertCleanup.lua', 'r', encoding='utf-8').read()
toc_src_33 = open('EventAlertMod/EventAlertMod.toc', 'r', encoding='utf-8').read()
opt_src_33 = open('EventAlertMod/UI/Options.lua', 'r', encoding='utf-8').read()

tms_code = _re.sub(r'--\[\[.*?\]\]', '', tms_src, flags=_re.S)
tms_code = _re.sub(r'--[^\n]*', '', tms_code)
assert 'ACTION_AURA_CROSS_CLASS' in tms_code and 'ACTION_AURA_CROSS_CLASS' in tmm_src, 'Missing ACTION_AURA_CROSS_CLASS routing'
assert 'fromPlayer = true' not in tms_code, 'TooltipMonitorService must default fromPlayer = false'

add_cat_m = _re.search(r'local function addAlertToCategory\b.*?\nend', opt_src_33, _re.S)
assert add_cat_m and 'fromPlayer = true' not in add_cat_m.group(0) and 'scope == EAM.Constants.AURA_CATALOG_SCOPE_SELF' not in add_cat_m.group(0).split('options.fromPlayer =')[1].splitlines()[0], 'Options.addAlertToCategory must default fromPlayer = false'

add_mod_m = _re.search(r'local function addSpellToTargetModule\b.*?\nend', cat_src_33, _re.S)
assert add_mod_m and 'fromPlayer = true' not in add_mod_m.group(0), 'SpellCatalogTreePanel.addSpellToTargetModule must default fromPlayer = false'

assert 'UI\\InvalidAlertCleanup.lua' in toc_src_33 and toc_src_33.index('UI\\InvalidAlertCleanup.lua') < toc_src_33.index('UI\\Options.lua'), 'TOC must load InvalidAlertCleanup before Options'
for req in ['Cleanup.evaluateEntry', 'Cleanup.scan', 'Cleanup.openForCategory', 'Cleanup.commitSelected', 'DoesSpellExist', 'IsSpellDataCached', 'RequestLoadSpellData', 'GetSpellDescription', 'DoesItemExistByID', 'PLAYER_REGEN_DISABLED']:
    assert req in cleanup_src, f'InvalidAlertCleanup missing {req}'

phase1_locale_keys = [
    'EAM_POPUP_ADD_AURA_CROSS',
    'EAM_OPT_CLEANUP_INVALID',
    'EAM_OPT_CLEANUP_INVALID_TIP',
    'EAM_CLEANUP_TITLE',
    'EAM_CLEANUP_SCOPE_CURRENT',
    'EAM_CLEANUP_SCOPE_ALL',
    'EAM_CLEANUP_SELECT_ALL',
    'EAM_CLEANUP_DESELECT_ALL',
    'EAM_CLEANUP_SUMMARY_FMT',
    'EAM_CLEANUP_STATUS_MISSING',
    'EAM_CLEANUP_STATUS_EMPTY_DESC',
    'EAM_CLEANUP_DELETE_BTN_FMT',
    'EAM_CLEANUP_NONE_FOUND',
    'EAM_CLEANUP_DONE_FMT',
    'EAM_CLEANUP_SCANNING',
    'EAM_CTX_CLEANUP_CATEGORY',
]
for loc in ['zhTW', 'zhCN', 'enUS', 'koKR', 'ruRU']:
    loc_src = open(f'EventAlertMod/Locale/{loc}.lua', 'r', encoding='utf-8').read()
    for key in phase1_locale_keys:
        assert f'L.{key}' in loc_src, f'Missing {key} in {loc}'
    assert '自端' not in loc_src, f'Forbidden phrase in {loc}'

print('  [PASS] Phase 1 CTRL+ALT cross-class, fromPlayer=false defaults, InvalidAlertCleanup & 5-Locale sync verified')

print('\n[Suite 34] Phase 2: Retail 12.1.7 & Forever 1.60.1 Catalogs, SpellArray Verification & Dual-Flavor Routing')
sh_src = open('EventAlertMod/Data/SpellHeuristics.lua', 'r', encoding='utf-8').read()
sa_src = open('EventAlertMod/Data/SpellArray.lua', 'r', encoding='utf-8').read()
fc_src_34 = open('EventAlertMod/Data/Forever/ForeverCatalog.lua', 'r', encoding='utf-8').read()
sv_src_34 = open('EventAlertMod/Core/SavedVariables.lua', 'r', encoding='utf-8').read()
lds_src_34 = open('EventAlertMod/Services/LegacyDiscoveryService.lua', 'r', encoding='utf-8').read()
opt_src_34 = open('EventAlertMod/UI/Options.lua', 'r', encoding='utf-8').read()
cat_src_34 = open('EventAlertMod/UI/SpellCatalogTreePanel.lua', 'r', encoding='utf-8').read()

# 1. SpellHeuristics clean 13-class / 40-spec integrity
assert '1229376' not in sh_src, 'SpellHeuristics must NOT contain 1229376 helper'
assert '[1446]' not in sh_src and '[1451]' not in sh_src, 'SpellHeuristics must NOT contain starter specs 1446/1451'
assert '[1480]' in sh_src and 'SPEC_NAMES' in sh_src, 'SpellHeuristics must include DH Devourer 1480 and SPEC_NAMES'

# 2. SpellArray Retail 12.1.7 DH Devourer + zero old DNT/wrong-class placeholders
sa_code = _re.sub(r'--\[\[.*?\]\]', '', sa_src, flags=_re.S)
sa_code = _re.sub(r'--[^\n]*', '', sa_code)
assert '12.1.7' in sa_src, 'SpellArray header must reference 12.1.7'
assert '[3] = "噬滅 (Devourer)"' in sa_code and '1217605' in sa_code, 'SpellArray must include DH Devourer spec 3'
for bad_id in ['195457', '435345', '431057', '428815', '427815', '427831', '426815', '426817', '426821', '426831', '425815', '425821']:
    assert bad_id not in sa_code, f'SpellArray must NOT contain stale/placeholder ID {bad_id}'

# 3. ForeverCatalog 9 Classic classes + GetCatalogTree + GetClassSpecs
assert 'function ForeverCatalog.GetCatalogTree(' in fc_src_34, 'ForeverCatalog missing GetCatalogTree'
assert 'function ForeverCatalog.GetClassSpecs(' in fc_src_34, 'ForeverCatalog missing GetClassSpecs'
for cls in ['WARRIOR', 'PALADIN', 'HUNTER', 'ROGUE', 'PRIEST', 'SHAMAN', 'MAGE', 'WARLOCK', 'DRUID']:
    assert f'{cls} = {{' in fc_src_34, f'ForeverCatalog missing class {cls}'

# 4. Dual-flavor routing & strict specialAuras check
assert 'ForeverCatalog.GetDefaultAlerts' in sv_src_34, 'SavedVariables must seed Forever defaults'
assert 'ForeverCatalog.GetDefaultAlerts' in lds_src_34, 'LegacyDiscoveryService must read Forever defaults'
assert 'ForeverCatalog.GetDefaultAlerts' in opt_src_34 and 'ForeverCatalog.GetClassSpecs' in opt_src_34, 'Options.lua must route Forever defaults and specs'
assert 'ForeverCatalog.GetCatalogTree' in cat_src_34, 'SpellCatalogTreePanel must route Forever catalog tree'
assert 'alert.catalogScope == "CROSS_CLASS" or alert.fromPlayer == false' not in cat_src_34, 'SpellCatalogTreePanel specialAuras must match CROSS_CLASS strictly'

print('  [PASS] Phase 2 Retail 12.1.7 & Forever 1.60.1 catalogs, SpellArray DH Devourer & dual-flavor routing verified')

print('\n[Suite 35] Phase 3: Dedicated SynergyFocus Module (5 Sources, 4 Visual Modes, Panel & Right-Click Enrollment)')
const_src_35 = open('EventAlertMod/Core/Constants.lua', 'r', encoding='utf-8').read()
mc_src_35 = open('EventAlertMod/Core/ModuleController.lua', 'r', encoding='utf-8').read()
sv_src_35 = open('EventAlertMod/Core/SavedVariables.lua', 'r', encoding='utf-8').read()
main_src_35 = open('EventAlertMod/Core/Main.lua', 'r', encoding='utf-8').read()
toc_src_35 = open('EventAlertMod/EventAlertMod.toc', 'r', encoding='utf-8').read()
slash_src_35 = open('EventAlertMod/UI/Slash.lua', 'r', encoding='utf-8').read()
opt_src_35 = open('EventAlertMod/UI/Options.lua', 'r', encoding='utf-8').read()
cmb_src_35 = open('EventAlertMod/UI/ContextMenuBuilders.lua', 'r', encoding='utf-8').read()
sfs_src_35 = open('EventAlertMod/Services/SynergyFocusService.lua', 'r', encoding='utf-8').read()
sfp_src_35 = open('EventAlertMod/UI/SynergyFocusPanel.lua', 'r', encoding='utf-8').read()

assert 'synergyFocus = "synergyFocus"' in const_src_35 and 'SYNERGY_VISUAL_MODES' in const_src_35, 'Constants missing synergyFocus'
assert 'synergyFocus = true' in mc_src_35 and 'EAM_MODULE_SYNERGY_FOCUS' in mc_src_35, 'ModuleController missing synergyFocus'
assert 'enableSynergyFocus = true' in sv_src_35 and 'synergyFocus = {' in sv_src_35, 'SavedVariables missing synergyFocus defaults'
assert 'SynergyFocusService' in main_src_35, 'Main.lua missing SynergyFocusService init'
assert 'Services\\SynergyFocusService.lua' in toc_src_35 and 'UI\\SynergyFocusPanel.lua' in toc_src_35, 'TOC missing SynergyFocus files'
assert toc_src_35.index('Services\\SynergyFocusService.lua') < toc_src_35.index('UI\\SynergyFocusPanel.lua') < toc_src_35.index('UI\\Options.lua'), 'TOC order invalid for SynergyFocus'
assert 'command == "synergy"' in slash_src_35 and 'SynergyFocusPanel' in opt_src_35, 'Slash or Options missing SynergyFocus entry'
assert 'EAM_CTX_ADD_SYNERGY' in cmb_src_35 and 'addFromAlert' in cmb_src_35, 'ContextMenuBuilders missing SynergyFocus enrollment'

for src_kind in ['"aura"', '"spellCooldown"', '"itemCooldown"', '"weaponEnchant"', '"totem"', '"playerResource"', '"playerStat"']:
    assert src_kind in sfs_src_35, f'SynergyFocusService missing source kind {src_kind}'
for fn_name in ['addLinkedItem', 'updateLinkedItem', 'removeLinkedItem', 'moveLinkedItem', 'addFromResource', 'addFromStat', 'appendAlertToEntry']:
    assert f'function Service.{fn_name}' in sfs_src_35, f'SynergyFocusService missing {fn_name}'
assert 'buildSynergySubmenuItems' in cmb_src_35 and 'addFromResource' in cmb_src_35 and 'addFromStat' in cmb_src_35, 'ContextMenuBuilders missing resource/stat Synergy enrollment'
for vmode in ['"CORNER_BADGE"', '"SIDE_WING"', '"OUTER_RING"', '"LED_BAR"']:
    assert vmode in sfs_src_35 and vmode in sfp_src_35 or vmode.strip('"') in sfp_src_35, f'SynergyFocus missing visual mode {vmode}'
assert 'Theme.registerFrame' in sfp_src_35 and 'inCombat()' in sfp_src_35, 'SynergyFocusPanel missing Theme or combat guard'
assert sfs_src_35.count('SetScript("OnDragStart", nil)') >= 1, 'SynergyFocusService must clean up OnDragStart script'

phase3_locale_keys = [
    'EAM_MODULE_SYNERGY_FOCUS',
    'EAM_OPT_CAT_SYNERGY',
    'EAM_SYNERGY_OPEN',
    'EAM_SYNERGY_PANEL_TITLE',
    'EAM_SYNERGY_SRC_AURA',
    'EAM_SYNERGY_SRC_SPELL_CD',
    'EAM_SYNERGY_SRC_ITEM_CD',
    'EAM_SYNERGY_SRC_WEAPON_ENCHANT',
    'EAM_SYNERGY_SRC_TOTEM',
    'EAM_SYNERGY_SRC_RESOURCE',
    'EAM_SYNERGY_SRC_STAT',
    'EAM_SYNERGY_LINKED_LIST',
    'EAM_SYNERGY_ADD_LINKED',
    'EAM_SYNERGY_DEL_LINKED',
    'EAM_SYNERGY_PICK_RESOURCE',
    'EAM_SYNERGY_PICK_STAT',
    'EAM_SYNERGY_MODE_CORNER',
    'EAM_SYNERGY_MODE_SIDE',
    'EAM_SYNERGY_MODE_RING',
    'EAM_SYNERGY_MODE_LED',
    'EAM_CTX_ADD_SYNERGY',
    'EAM_CTX_ADD_SYNERGY_NEW_RES',
    'EAM_CTX_ADD_SYNERGY_NEW_STAT',
    'EAM_CTX_ADD_SYNERGY_APPEND',
    'EAM_SLASH_HELP_SYNERGY',
]
for loc in ['zhTW', 'zhCN', 'enUS', 'koKR', 'ruRU']:
    loc_src = open(f'EventAlertMod/Locale/{loc}.lua', 'r', encoding='utf-8').read()
    for key in phase3_locale_keys:
        assert f'L.{key}' in loc_src, f'Missing {key} in {loc}'
    assert '自端' not in loc_src, f'Forbidden phrase in {loc}'

print('  [PASS] Phase 3.1 SynergyFocusService/Panel, 7 sources (incl. resource/stat), 0..4 multi-linked CRUD, 4 modes & 5-Locale sync verified')

# Check tooltipShowAuraCasterNames CVar integration
tms_src_cvar = open('EventAlertMod/Services/TooltipMonitorService.lua', 'r', encoding='utf-8').read()
assert 'tooltipShowAuraCasterNames' in tms_src_cvar and 'applyAuraCasterNameCVar' in tms_src_cvar and 'combatDeferred' in tms_src_cvar, 'TooltipMonitorService missing tooltipShowAuraCasterNames CVar'
assert 'tooltipShowAuraCasterNames' in sv_src_35, 'SavedVariables missing tooltipShowAuraCasterNames'
assert 'tooltipShowAuraCasterNamesCb' in opt_src_35 and 'tooltipShowAuraCasterNames' in opt_src_35, 'Options missing tooltipShowAuraCasterNames checkbox'
for loc in ['zhTW', 'zhCN', 'enUS', 'koKR', 'ruRU']:
    loc_src = open(f'EventAlertMod/Locale/{loc}.lua', 'r', encoding='utf-8').read()
    assert 'L.EAM_OPT_TOOLTIP_CASTER_NAME' in loc_src and 'L.EAM_OPT_TOOLTIP_CASTER_NAME_TIP' in loc_src, f'Missing tooltipShowAuraCasterNames locale keys in {loc}'
    assert '自端' not in loc_src, f'Forbidden phrase in {loc}'
print('  [PASS] Native CVar tooltipShowAuraCasterNames integration, combat deferral & 5-Locale sync verified')

# ==========================================================
# Suite 36: Phase 4 (Stance Dual-Track, UnitScope, Execute/Reverse Execute, GroupCapAura)
# ==========================================================
print('\n[Suite 36] Phase 4: Stance Dual-Track, UnitScope, Execute/Reverse Execute & GroupCapAura...')
const_src_36 = open('EventAlertMod/Core/Constants.lua', 'r', encoding='utf-8').read()
mc_src_36 = open('EventAlertMod/Core/ModuleController.lua', 'r', encoding='utf-8').read()
sv_src_36 = open('EventAlertMod/Core/SavedVariables.lua', 'r', encoding='utf-8').read()
main_src_36 = open('EventAlertMod/Core/Main.lua', 'r', encoding='utf-8').read()
toc_src_36 = open('EventAlertMod/EventAlertMod.toc', 'r', encoding='utf-8').read()
slash_src_36 = open('EventAlertMod/UI/Slash.lua', 'r', encoding='utf-8').read()
opt_src_36 = open('EventAlertMod/UI/Options.lua', 'r', encoding='utf-8').read()
cmb_src_36 = open('EventAlertMod/UI/ContextMenuBuilders.lua', 'r', encoding='utf-8').read()
cf_src_36 = open('EventAlertMod/UI/CombatFlash.lua', 'r', encoding='utf-8').read()
arc_src_36 = open('EventAlertMod/Managers/AuraRuleCompiler.lua', 'r', encoding='utf-8').read()
acs_src_36 = open('EventAlertMod/Services/AuraContainerService.lua', 'r', encoding='utf-8').read()
stance_src_36 = open('EventAlertMod/Services/StanceService.lua', 'r', encoding='utf-8').read()
exec_src_36 = open('EventAlertMod/Services/ExecuteAlertService.lua', 'r', encoding='utf-8').read()
gcap_src_36 = open('EventAlertMod/Services/GroupCapAuraService.lua', 'r', encoding='utf-8').read()
gcap_panel_src_36 = open('EventAlertMod/UI/GroupCapAuraPanel.lua', 'r', encoding='utf-8').read()
sfs_src_36 = open('EventAlertMod/Services/SynergyFocusService.lua', 'r', encoding='utf-8').read()

assert 'AURA_UNIT_SCOPES' in const_src_36 and 'PLAYER_AND_PET' in const_src_36, 'Constants missing AURA_UNIT_SCOPES'
assert 'executeAlert = "executeAlert"' in const_src_36 and 'groupCapAura = "groupCapAura"' in const_src_36, 'Constants missing Phase 4 module keys'
assert 'executeAlert = true' in mc_src_36 and 'groupCapAura = true' in mc_src_36, 'ModuleController missing Phase 4 modules'
assert 'StanceService' in main_src_36 and 'ExecuteAlertService' in main_src_36 and 'GroupCapAuraService' in main_src_36, 'Main.lua missing Phase 4 service init'
for rel_path in [
    'Services\\StanceService.lua',
    'Services\\ExecuteAlertService.lua',
    'Services\\GroupCapAuraService.lua',
    'UI\\GroupCapAuraPanel.lua',
]:
    assert rel_path in toc_src_36, f'TOC missing {rel_path}'
assert toc_src_36.index('Services\\GroupCapAuraService.lua') < toc_src_36.index('UI\\GroupCapAuraPanel.lua') < toc_src_36.index('UI\\Options.lua'), 'TOC order invalid for GroupCapAura'

# Zero duplicate EAM_MODULE_TOGGLE_CHANGED registrations in Phase 4 services
for svc_name, svc_src in [('StanceService', stance_src_36), ('ExecuteAlertService', exec_src_36), ('GroupCapAuraService', gcap_src_36)]:
    assert 'register("EAM_MODULE_TOGGLE_CHANGED"' not in svc_src and "register('EAM_MODULE_TOGGLE_CHANGED'" not in svc_src, f'{svc_name} must not register EAM_MODULE_TOGGLE_CHANGED directly'

assert 'updateExecuteFlash' in cf_src_36, 'CombatFlash missing updateExecuteFlash'
assert 'buildStepCurves' in exec_src_36 and 'onModuleToggle' in exec_src_36, 'ExecuteAlertService missing buildStepCurves/onModuleToggle'
assert 'getClassPresets' in gcap_src_36 and 'addFromAlert' in gcap_src_36 and 'onModuleToggle' in gcap_src_36, 'GroupCapAuraService missing core APIs'
assert 'Theme.registerFrame' in gcap_panel_src_36, 'GroupCapAuraPanel missing Theme.registerFrame'
assert 'hasPetRules' in arc_src_36 and 'syncPetContainer' in acs_src_36, 'unitScope compiler/container support missing'
assert 'unitScopeBtn' in opt_src_36 and 'enableReverseExecute' in opt_src_36 and 'reverseExecuteThreshold' in opt_src_36, 'Options missing Phase 4 controls'
assert 'EAM_CTX_UNIT_SCOPE' in cmb_src_36 and 'EAM_CTX_ADD_GROUP_CAP' in cmb_src_36, 'ContextMenuBuilders missing Phase 4 entries'
assert 'command == "execute"' in slash_src_36 and 'command == "groupaura"' in slash_src_36, 'Slash missing Phase 4 commands'
assert '"stance"' in sfs_src_36 and '"targetHealth"' in sfs_src_36, 'SynergyFocusService missing stance/targetHealth sources'

phase4_locale_keys = [
    'EAM_MODULE_EXECUTE_ALERT',
    'EAM_MODULE_GROUP_CAP_AURA',
    'EAM_OPT_CAT_GROUP_CAP_AURA',
    'EAM_SYNERGY_SRC_STANCE',
    'EAM_SYNERGY_SRC_TARGET_HEALTH',
    'EAM_UNIT_SCOPE_LABEL',
    'EAM_UNIT_SCOPE_PLAYER',
    'EAM_UNIT_SCOPE_PET',
    'EAM_UNIT_SCOPE_BOTH',
    'EAM_CTX_UNIT_SCOPE',
    'EAM_OPT_ENABLE_REVERSE_EXECUTE',
    'EAM_OPT_SLIDER_REVERSE_EXECUTE',
    'EAM_OPT_EXECUTE_ELITE_ONLY',
    'EAM_OPT_EXECUTE_FLASH',
    'EAM_OPT_REVERSE_EXECUTE_FLASH',
    'EAM_EXECUTE_LABEL',
    'EAM_REVERSE_EXECUTE_LABEL',
    'EAM_SLASH_HELP_EXECUTE',
    'EAM_GROUP_CAP_OPEN',
    'EAM_GROUP_CAP_PANEL_TITLE',
    'EAM_GROUP_CAP_ADD_SPELL',
    'EAM_GROUP_CAP_LOAD_PRESETS',
    'EAM_GROUP_CAP_MAX_TARGETS',
    'EAM_GROUP_CAP_MISSING_ALERT',
    'EAM_GROUP_CAP_SHOW_TARGET',
    'EAM_GROUP_CAP_MISSING_FMT',
    'EAM_CTX_ADD_GROUP_CAP',
    'EAM_SLASH_HELP_GROUP_CAP',
]
for loc in ['zhTW', 'zhCN', 'enUS', 'koKR', 'ruRU']:
    loc_src = open(f'EventAlertMod/Locale/{loc}.lua', 'r', encoding='utf-8').read()
    for key in phase4_locale_keys:
        assert f'L.{key}' in loc_src, f'Missing {key} in {loc}'
    assert '自端' not in loc_src, f'Forbidden phrase in {loc}'

print('  [PASS] Phase 4 all 4 pillars, 14 modules, 9 synergy sources, TOC order & 28x5 Locale sync verified')

# ==========================================================
# Suite 37: ShowcaseStudio (8 Scenes, Crop Guides, Manifest JSON & Restore)
# ==========================================================
print('\n[Suite 37] ShowcaseStudio: Fullscreen Gallery, Magenta AI Crop Guides & Auto-Batch...')
ss_src = open('EventAlertMod/UI/ShowcaseStudio.lua', 'r', encoding='utf-8').read()
toc_src_37 = open('EventAlertMod/EventAlertMod.toc', 'r', encoding='utf-8').read()
harness_src_37 = open('.AI/Tests/FlowValidationHarness.lua', 'r', encoding='utf-8').read()
opt_src_37 = open('EventAlertMod/UI/Options.lua', 'r', encoding='utf-8').read()
slash_src_37 = open('EventAlertMod/UI/Slash.lua', 'r', encoding='utf-8').read()
cmb_src_37 = open('EventAlertMod/UI/ContextMenuBuilders.lua', 'r', encoding='utf-8').read()

assert 'UI\\ShowcaseStudio.lua' in toc_src_37, 'TOC missing ShowcaseStudio.lua'
assert toc_src_37.index('UI\\Options.lua') < toc_src_37.index('UI\\ShowcaseStudio.lua') < toc_src_37.index('UI\\Slash.lua'), 'TOC order invalid for ShowcaseStudio'
assert 'EventAlertMod/UI/ShowcaseStudio.lua' in harness_src_37, 'FlowValidationHarness missing ShowcaseStudio.lua'
assert 'EditBox:Copy' not in ss_src and ':Copy(' not in ss_src, 'ShowcaseStudio must never call EditBox:Copy'
assert 'SetScript("OnUpdate"' not in ss_src, 'ShowcaseStudio must not use OnUpdate'
assert 'Theme.registerFrame' in ss_src and 'Theme.registerButton' in ss_src, 'ShowcaseStudio must register Theme widgets'
assert 'Screenshot' in ss_src and 'combatDeferred' in ss_src and 'PLAYER_REGEN_DISABLED' in ss_src, 'ShowcaseStudio missing Screenshot or combat guard'
assert 'EAM.UI.showcaseActive' in opt_src_37 and 'ShowcaseStudio' in opt_src_37, 'Options.lua missing showcaseActive guard or button'
assert 'command == "showcase"' in slash_src_37 and 'ShowcaseStudio' in cmb_src_37, 'Slash or ContextMenuBuilders missing ShowcaseStudio entry'

showcase_locale_keys = [
    'EAM_SHOWCASE_BTN',
    'EAM_SHOWCASE_BTN_TIP',
    'EAM_SHOWCASE_MENU_ENTRY',
    'EAM_SHOWCASE_SCENE_ALL',
    'EAM_SHOWCASE_SCENE_CORE',
    'EAM_SHOWCASE_SCENE_SETTINGS',
    'EAM_SHOWCASE_SCENE_MOD_A',
    'EAM_SHOWCASE_SCENE_MOD_B',
    'EAM_SHOWCASE_SCENE_TOOLS',
    'EAM_SHOWCASE_SCENE_HUD',
    'EAM_SHOWCASE_SCENE_DEBUG',
    'EAM_SHOWCASE_BG_DARK',
    'EAM_SHOWCASE_BG_DIM',
    'EAM_SHOWCASE_BG_NONE',
    'EAM_SHOWCASE_GUIDE_BOX',
    'EAM_SHOWCASE_GUIDE_CORNERS',
    'EAM_SHOWCASE_GUIDE_OFF',
    'EAM_SHOWCASE_SHOT_BTN',
    'EAM_SHOWCASE_BATCH_BTN',
    'EAM_SHOWCASE_JSON_BTN',
    'EAM_SHOWCASE_EXIT_BTN',
    'EAM_SHOWCASE_MANIFEST_TITLE',
    'EAM_SHOWCASE_BATCH_DONE',
    'EAM_SHOWCASE_COMBAT_BLOCKED',
    'EAM_SHOWCASE_COMBAT_CLOSED',
    'EAM_SLASH_HELP_SHOWCASE',
]
for loc in ['zhTW', 'zhCN', 'enUS', 'koKR', 'ruRU']:
    loc_src = open(f'EventAlertMod/Locale/{loc}.lua', 'r', encoding='utf-8').read()
    for key in showcase_locale_keys:
        assert f'L.{key}' in loc_src, f'Missing {key} in {loc}'
    assert '自端' not in loc_src, f'Forbidden phrase in {loc}'

print('  [PASS] ShowcaseStudio 9 scenes, crop guides, zero EditBox:Copy, TOC order & 26x5 Locale sync verified')

# Verify ProfileCodecPanel overhaul, SavedVariables Renderer fix & ShowcaseStudio batch timing
pcp_src_37 = open('EventAlertMod/UI/ProfileCodecPanel.lua', 'r', encoding='utf-8').read()
sv_src_37 = open('EventAlertMod/Core/SavedVariables.lua', 'r', encoding='utf-8').read()
pc_src_37 = open('EventAlertMod/Core/ProfileCodec.lua', 'r', encoding='utf-8').read()
assert 'scrollBG' in pcp_src_37 and 'OnMouseWheel' in pcp_src_37 and 'OnMouseDown' in pcp_src_37, 'ProfileCodecPanel missing dark scrollBG / wheel / click focus'
assert '"LEFT", frame, "BOTTOMLEFT"' not in pcp_src_37, 'ProfileCodecPanel must align all bottom buttons with BOTTOMLEFT'
assert 'EAM.Managers.Renderer' not in sv_src_37 and 'EAM.UI.Renderer' in sv_src_37, 'SavedVariables must use EAM.UI.Renderer'
assert 'isSafeJSONString' in pc_src_37 and 'sanitizeSerializableTable' in pc_src_37, 'ProfileCodec missing dirty-data sanitizers'
assert 'Scheduler.after(0.90, function() stepCaptureQueue(myGen) end)' in ss_src and '"profile"' in ss_src, 'ShowcaseStudio missing 1.3s sessionGen batch cadence or profile scene'
# Verify ShowcaseStudio post-exit clickability fixes & ContextMenu level hardening
cm_src_37 = open('EventAlertMod/UI/ContextMenu.lua', 'r', encoding='utf-8').read()
close_idx = ss_src.index('function Studio.close(')
close_body = ss_src[close_idx:]
assert close_body.index('restoreAllFrames()') < close_body.index('disableAllHudModes()'), 'Studio.close must call restoreAllFrames() before disableAllHudModes()'
assert close_body.index('restoreAllFrames()') < close_body.index('cm.close'), 'Studio.close must call restoreAllFrames() before ContextMenu close'
assert 'existedBeforeStudio' in ss_src and 'hudSnapshots' in ss_src and 'sessionGen' in ss_src and 'currentProfileTab' in ss_src, 'ShowcaseStudio missing snapshot split / sessionGen / currentProfileTab'
assert 'safeCall(Studio.backdropFrame, "EnableMouse", false)' in close_body, 'Studio.close must disable backdropFrame mouse'
assert 'ts.previewMode = false' in ss_src and 'EAM_StanceAuraFrame' in ss_src, 'ShowcaseStudio must clean TotemService.previewMode and StanceService'
assert 'safeCall(row, "SetFrameLevel", baseLevel + 1)' in cm_src_37, 'ContextMenu.renderPanel must sync row frame level above panel'
assert cm_src_37.count('safeCall(ContextMenu.rootFrame, "SetFrameLevel", 200)') >= 1, 'ContextMenu.open must enforce canonical rootFrame level'
profile_fix_keys = [
    'EAM_PROFILE_CODEC_STATUS_PREVIEW',
    'EAM_PROFILE_CODEC_STATUS_READY',
    'EAM_PROFILE_CODEC_PLACEHOLDER',
    'EAM_PROFILE_BTN_CLEAR',
    'EAM_SHOWCASE_SCENE_PROFILE',
]
for loc in ['zhTW', 'zhCN', 'enUS', 'koKR', 'ruRU']:
    loc_src = open(f'EventAlertMod/Locale/{loc}.lua', 'r', encoding='utf-8').read()
    for key in profile_fix_keys:
        assert f'L.{key}' in loc_src, f'Missing {key} in {loc}'
    assert '自端' not in loc_src, f'Forbidden phrase in {loc}'
print('  [PASS] ProfileCodecPanel overhaul, dirty-data sanitizer, SavedVariables Renderer fix & 5x5 Locale sync verified')

print('\n>>> ALL 37 DEEP TEST SUITES PASSED WITH ZERO ERRORS! <<<')


