--[[ EAM_FILE_COMMENTARY
EventAlertMod Retail Rewrite
Module: Data/SpellArray
檔案: Data\SpellArray.lua

實戰校對版本: 12.1.7 (Midnight)
優化內容:
- 全量 13 職業 40 專精（含惡魔獵人第 3 專精：噬滅 Devourer, SpecID 1480）均經 Wowhead Live 12.1.7 逐筆驗證。
- 全面清除舊版錯置與占位 ID（如火法 117828、冰法 195457、DNT 測試法術與無效 404 Hero ID）。
- 保留 DoT/HoT Pandemic、層數高亮與爆發期冷卻／光環實戰結構。
]]

local _, EAM = ...

EAM.Data.SpellArray = {
    MAGE = {
        specs = {
            [1] = "秘法 (Arcane)",
            [2] = "火焰 (Fire)",
            [3] = "冰霜 (Frost)",
        },
        [1] = { -- Arcane
            { id = 12051, type = "spellCooldown", grayOnMove = true }, -- 喚醒
            { id = 205025, type = "aura", unit = "player", glowOnApply = true }, -- 氣定神閒
            { id = 235450, type = "aura", unit = "player" }, -- 稜彩屏障
            { id = 5143, type = "spellCooldown", grayOnMove = true }, -- 秘法飛彈
            { id = 30451, type = "spellCooldown", grayOnMove = true }, -- 秘法衝擊
        },
        [2] = { -- Fire
            { id = 190319, type = "spellCooldown" }, -- 燃灼
            { id = 48108, type = "aura", unit = "player", glowOnApply = true }, -- 焦炎之痕！
            { id = 48107, type = "aura", unit = "player", glowOnApply = true }, -- 升溫
            { id = 195283, type = "aura", unit = "player" }, -- 焦炎之痕
            { id = 235313, type = "aura", unit = "player" }, -- 熾炎屏障
            { id = 133, type = "spellCooldown", grayOnMove = true }, -- 火球術
            { id = 2120, type = "spellCooldown", grayOnMove = true }, -- 烈焰風暴
        },
        [3] = { -- Frost
            { id = 12472, type = "spellCooldown" }, -- 冰寒脈動
            { id = 44544, type = "aura", unit = "player", maxStacksAlert = 2 }, -- 冰霜之指
            { id = 11426, type = "aura", unit = "player" }, -- 寒冰護體
            { id = 205021, type = "aura", unit = "player" }, -- 冰霜射線
            { id = 116, type = "spellCooldown", grayOnMove = true }, -- 寒冰箭
        },
        general = {
            { id = 80353, type = "aura", unit = "player" }, -- 時間扭曲
            { id = 45438, type = "spellCooldown" }, -- 寒冰屏障
            { id = 235450, type = "aura", unit = "player" }, -- 稜彩屏障
        },
    },
    WARRIOR = {
        specs = {
            [1] = "武器 (Arms)",
            [2] = "狂怒 (Fury)",
            [3] = "防護 (Protection)",
        },
        [1] = { -- Arms
            { id = 260708, type = "aura", unit = "player", pandemicTime = 3.6 }, -- 橫掃攻擊
            { id = 772, type = "aura", unit = "target", pandemicTime = 4.5 }, -- 撕裂
            { id = 7384, type = "aura", unit = "player" }, -- 壓制
            { id = 118038, type = "aura", unit = "player" }, -- 劍下亡魂
            { id = 227847, type = "spellCooldown" }, -- 劍刃風暴
            { id = 262161, type = "spellCooldown" }, -- 破戰制霸
        },
        [2] = { -- Fury
            { id = 1719, type = "spellCooldown" }, -- 魯莽
            { id = 184362, type = "aura", unit = "player", pandemicTime = 1.2 }, -- 狂怒
            { id = 184364, type = "aura", unit = "player" }, -- 狂怒恢復
            { id = 227847, type = "spellCooldown" }, -- 劍刃風暴
            { id = 386196, type = "aura", unit = "player" }, -- 狂暴姿態
        },
        [3] = { -- Protection
            { id = 871, type = "spellCooldown" }, -- 盾牆
            { id = 12975, type = "spellCooldown" }, -- 破釜沉舟
            { id = 132404, type = "aura", unit = "player", pandemicTime = 1.8 }, -- 盾牌格擋
            { id = 190456, type = "aura", unit = "player", showValue = true }, -- 無視苦痛
            { id = 1160, type = "aura", unit = "target" }, -- 挫志怒吼
            { id = 228920, type = "spellCooldown" }, -- 劫毀旋刃
        },
        general = {
            { id = 107574, type = "spellCooldown" }, -- 巨像化身
            { id = 97462, type = "spellCooldown" }, -- 振奮咆哮
        },
    },
    PALADIN = {
        specs = {
            [1] = "神聖 (Holy)",
            [2] = "防護 (Protection)",
            [3] = "懲戒 (Retribution)",
        },
        [1] = { -- Holy
            { id = 31821, type = "spellCooldown" }, -- 精通光環
            { id = 200025, type = "aura", unit = "player", pandemicTime = 2.4 }, -- 美德信標
            { id = 53563, type = "aura", unit = "player" }, -- 聖光信標
            { id = 156322, type = "aura", unit = "player" }, -- [Hero] 太陽先驅：永恆之火
            { id = 498, type = "spellCooldown" }, -- 聖佑術
            { id = 19750, type = "spellCooldown", grayOnMove = true }, -- 聖光閃現
        },
        [2] = { -- Protection
            { id = 132403, type = "aura", unit = "player", pandemicTime = 1.35 }, -- 公正之盾
            { id = 31850, type = "spellCooldown" }, -- 忠誠防衛者
            { id = 86659, type = "spellCooldown" }, -- 遠古諸王守護者
            { id = 31935, type = "aura", unit = "target" }, -- 復仇之盾
            { id = 389539, type = "aura", unit = "player" }, -- 哨兵
            { id = 432459, type = "spellCooldown" }, -- [Hero] 光鑄者：神聖堅盾
        },
        [3] = { -- Retribution
            { id = 31884, type = "spellCooldown" }, -- 復仇之怒
            { id = 343527, type = "aura", unit = "target" }, -- 死刑宣判
            { id = 343721, type = "aura", unit = "target" }, -- 最終清算
            { id = 156322, type = "aura", unit = "player" }, -- [Hero] 太陽先驅：永恆之火
            { id = 223819, type = "aura", unit = "player", glowOnApply = true }, -- 神聖意圖
            { id = 403876, type = "spellCooldown" }, -- 聖佑術
        },
        general = {
            { id = 642, type = "spellCooldown" }, -- 聖盾術
            { id = 1022, type = "spellCooldown" }, -- 保護祝福
        },
    },
    HUNTER = {
        specs = {
            [1] = "野獸控制 (Beast Mastery)",
            [2] = "射擊 (Marksmanship)",
            [3] = "生存 (Survival)",
        },
        [1] = { -- Beast Mastery
            { id = 19574, type = "spellCooldown" }, -- 狂野怒火
            { id = 217200, type = "aura", unit = "target" }, -- 鋒銳射擊
            { id = 193530, type = "aura", unit = "player" }, -- 野性守護
            { id = 268877, type = "aura", unit = "player", pandemicTime = 1.8 }, -- 獸劈斬
        },
        [2] = { -- Marksmanship
            { id = 288613, type = "spellCooldown" }, -- 強擊
            { id = 257622, type = "aura", unit = "player", glowOnApply = true }, -- 花式射擊
            { id = 257044, type = "spellCooldown" }, -- 急速射擊
            { id = 260243, type = "spellCooldown" }, -- 箭雨
            { id = 19434, type = "spellCooldown", grayOnMove = true }, -- 瞄準射擊
        },
        [3] = { -- Survival
            { id = 186289, type = "aura", unit = "player" }, -- 神鷹守護
            { id = 266779, type = "aura", unit = "player" }, -- 聯手襲擊
            { id = 269747, type = "aura", unit = "target" }, -- 野火炸彈
            { id = 190925, type = "spellCooldown" }, -- 魚叉
        },
        general = {
            { id = 186265, type = "spellCooldown" }, -- 巨龜守護
            { id = 5384, type = "spellCooldown" }, -- 假死
            { id = 264667, type = "spellCooldown" }, -- 野性之怒
            { id = 53271, type = "spellCooldown" }, -- 主人的呼喚
        },
    },
    ROGUE = {
        specs = {
            [1] = "刺殺 (Assassination)",
            [2] = "狂徒 (Outlaw)",
            [3] = "敏銳 (Subtlety)",
        },
        [1] = { -- Assassination
            { id = 360194, type = "aura", unit = "target" }, -- 死亡印記
            { id = 1943, type = "aura", unit = "target", pandemicTime = 7.2 }, -- 割裂
            { id = 703, type = "aura", unit = "target", pandemicTime = 5.4 }, -- 絞喉
            { id = 385627, type = "aura", unit = "target" }, -- 王禍
            { id = 32645, type = "aura", unit = "player" }, -- 毒化
        },
        [2] = { -- Outlaw
            { id = 13750, type = "spellCooldown" }, -- 能量刺激
            { id = 13877, type = "aura", unit = "player" }, -- 劍刃亂舞
            { id = 193356, type = "aura", unit = "player" }, -- 舷砲齊射
            { id = 315341, type = "aura", unit = "target" }, -- 正中眉心
            { id = 51690, type = "spellCooldown" }, -- 狂舞殘殺
        },
        [3] = { -- Subtlety
            { id = 185313, type = "spellCooldown" }, -- 暗影之舞
            { id = 121471, type = "aura", unit = "player" }, -- 暗影之刃
            { id = 315496, type = "aura", unit = "player" }, -- 切割
        },
        general = {
            { id = 5277, type = "spellCooldown" }, -- 閃避
            { id = 31224, type = "spellCooldown" }, -- 暗影披風
        },
    },
    PRIEST = {
        specs = {
            [1] = "戒律 (Discipline)",
            [2] = "神聖 (Holy)",
            [3] = "暗影 (Shadow)",
        },
        [1] = { -- Discipline
            { id = 33206, type = "spellCooldown" }, -- 痛苦鎮壓
            { id = 62618, type = "spellCooldown" }, -- 真言術：壁
            { id = 421453, type = "spellCooldown" }, -- 終極懺罪
            { id = 472433, type = "aura", unit = "player" }, -- 佈道
            { id = 47540, type = "spellCooldown", grayOnMove = true }, -- 懺悟
        },
        [2] = { -- Holy
            { id = 47788, type = "spellCooldown" }, -- 守護聖靈
            { id = 64843, type = "spellCooldown" }, -- 神聖禮頌
            { id = 200183, type = "aura", unit = "player" }, -- 神化
            { id = 139, type = "aura", unit = "player" }, -- 恢復
            { id = 120517, type = "spellCooldown" }, -- [Hero] 執政官：輝環
            { id = 2060, type = "spellCooldown", grayOnMove = true }, -- 治療術
            { id = 596, type = "spellCooldown", grayOnMove = true }, -- 治療禱言
        },
        [3] = { -- Shadow
            { id = 228260, type = "spellCooldown" }, -- 虛無形態
            { id = 34914, type = "aura", unit = "target", pandemicTime = 6.3 }, -- 吸血之觸
            { id = 589, type = "aura", unit = "target", pandemicTime = 4.8 }, -- 暗言術：痛
            { id = 263165, type = "spellCooldown" }, -- [Hero] 虛織者：虛無洪流
            { id = 335467, type = "aura", unit = "target" }, -- 暗言術：瘋
            { id = 47585, type = "spellCooldown" }, -- 影散
            { id = 8092, type = "spellCooldown", grayOnMove = true }, -- 心靈震爆
        },
        general = {
            { id = 17, type = "aura", unit = "player" }, -- 真言術：盾
            { id = 15286, type = "spellCooldown" }, -- 吸血鬼的擁抱
        },
    },
    DEATHKNIGHT = {
        specs = {
            [1] = "鮮血 (Blood)",
            [2] = "冰霜 (Frost)",
            [3] = "邪惡 (Unholy)",
        },
        [1] = { -- Blood
            { id = 55233, type = "spellCooldown" }, -- 血族之裔
            { id = 49028, type = "spellCooldown" }, -- 符文武器幻舞
            { id = 195181, type = "aura", unit = "player", minStacksAlert = 3 }, -- 骸骨之盾
            { id = 439843, type = "spellCooldown" }, -- [Hero] 死亡使者：奪魂印記
            { id = 1263569, type = "aura", unit = "player" }, -- 憎惡體外肢
        },
        [2] = { -- Frost
            { id = 47568, type = "spellCooldown" }, -- 強力符文武器
            { id = 51271, type = "spellCooldown" }, -- 冰霜之柱
            { id = 196770, type = "aura", unit = "player" }, -- 冷酷凜冬
            { id = 439843, type = "spellCooldown" }, -- [Hero] 死亡使者：奪魂印記
            { id = 1249658, type = "aura", unit = "player" }, -- 辛德拉苟莎之息
        },
        [3] = { -- Unholy
            { id = 1233448, type = "aura", unit = "player" }, -- 黑暗變身
            { id = 42650, type = "spellCooldown" }, -- 亡靈大軍
            { id = 191587, type = "aura", unit = "target" }, -- 惡性瘟疫
            { id = 46584, type = "spellCooldown" }, -- 死者復生
        },
        general = {
            { id = 48792, type = "spellCooldown" }, -- 冰錮堅韌
            { id = 48707, type = "spellCooldown" }, -- 反魔法護罩
        },
    },
    SHAMAN = {
        specs = {
            [1] = "元素 (Elemental)",
            [2] = "增強 (Enhancement)",
            [3] = "恢復 (Restoration)",
        },
        [1] = { -- Elemental
            { id = 191634, type = "spellCooldown" }, -- 風暴守護者
            { id = 188389, type = "aura", unit = "target" }, -- 烈焰震擊
            { id = 114050, type = "spellCooldown" }, -- 卓越術
            { id = 443454, type = "spellCooldown" }, -- [Hero] 先知：先祖迅捷
            { id = 188196, type = "spellCooldown", grayOnMove = true, moveBuffs = { 79206 } }, -- 閃電箭
            { id = 51505, type = "spellCooldown", grayOnMove = true, moveBuffs = { 79206 } }, -- 熔岩爆發
        },
        [2] = { -- Enhancement
            { id = 114051, type = "spellCooldown" }, -- 卓越術
            { id = 344179, type = "aura", unit = "player", maxStacksAlert = 10 }, -- 氣漩武器
            { id = 384352, type = "aura", unit = "player" }, -- 末日之風
            { id = 197214, type = "spellCooldown" }, -- 裂地浩劫
        },
        [3] = { -- Restoration
            { id = 98008, type = "spellCooldown" }, -- 靈魂連結圖騰
            { id = 974, type = "aura", unit = "player", minStacksAlert = 2 }, -- 大地之盾
            { id = 61295, type = "aura", unit = "player" }, -- 激流
            { id = 114052, type = "spellCooldown" }, -- 卓越術
            { id = 443454, type = "spellCooldown" }, -- [Hero] 先知：先祖迅捷
            { id = 73920, type = "aura", unit = "player" }, -- 治癒之雨
        },
        general = {
            { id = 108271, type = "spellCooldown" }, -- 星界轉移
            { id = 79206, type = "spellCooldown" }, -- 靈行者之賜
        },
    },
    MONK = {
        specs = {
            [1] = "酒仙 (Brewmaster)",
            [2] = "織霧 (Mistweaver)",
            [3] = "踏風 (Windwalker)",
        },
        [1] = { -- Brewmaster
            { id = 124275, type = "aura", unit = "player" }, -- 醉仙小緩勁
            { id = 322507, type = "aura", unit = "player", showValue = true }, -- 天尊絕釀
            { id = 132578, type = "spellCooldown" }, -- 召喚玄牛怒兆
            { id = 121253, type = "aura", unit = "target" }, -- 酒罈破
            { id = 325153, type = "spellCooldown" }, -- 爆炸酒桶
        },
        [2] = { -- Mistweaver
            { id = 116849, type = "spellCooldown" }, -- 氣繭護體
            { id = 119611, type = "aura", unit = "player" }, -- 回生迷霧
            { id = 115310, type = "spellCooldown" }, -- 五氣歸元
            { id = 443028, type = "spellCooldown" }, -- [Hero] 天尊引導者：天尊導體
            { id = 116680, type = "aura", unit = "player" }, -- 聚雷茶
        },
        [3] = { -- Windwalker
            { id = 123904, type = "spellCooldown" }, -- 召喚白虎雪怒
            { id = 137639, type = "spellCooldown" }, -- 風、火、大地
            { id = 122470, type = "spellCooldown" }, -- 乾坤挪移
            { id = 392983, type = "spellCooldown" }, -- 馭風打擊
            { id = 1249625, type = "aura", unit = "player" }, -- 登峰造極
        },
        general = {
            { id = 122278, type = "spellCooldown" }, -- 卸勁訣
            { id = 122783, type = "spellCooldown" }, -- 祛魔訣
        },
    },
    DRUID = {
        specs = {
            [1] = "平衡 (Balance)",
            [2] = "野性 (Feral)",
            [3] = "守護者 (Guardian)",
            [4] = "恢復 (Restoration)",
        },
        [1] = { -- Balance
            { id = 102560, type = "spellCooldown" }, -- 化身：伊露恩天選者
            { id = 194223, type = "spellCooldown" }, -- 星穹連線
            { id = 8921, type = "aura", unit = "target", pandemicTime = 6.6 }, -- 月火術
            { id = 93402, type = "aura", unit = "target", pandemicTime = 5.4 }, -- 日炎術
            { id = 202770, type = "spellCooldown" }, -- 伊露恩之怒
            { id = 5176, type = "spellCooldown", grayOnMove = true }, -- 憤怒
        },
        [2] = { -- Feral
            { id = 106951, type = "spellCooldown" }, -- 狂暴
            { id = 1079, type = "aura", unit = "target", pandemicTime = 7.2 }, -- 撕扯
            { id = 1822, type = "aura", unit = "target", pandemicTime = 4.5 }, -- 掃擊
            { id = 5217, type = "aura", unit = "player" }, -- 猛虎之怒
            { id = 102543, type = "spellCooldown" }, -- 化身：亞夏曼的化身
        },
        [3] = { -- Guardian
            { id = 102558, type = "spellCooldown" }, -- 化身：厄索克守護者
            { id = 192081, type = "aura", unit = "player", pandemicTime = 1.8 }, -- 鋼鐵毛皮
            { id = 22812, type = "spellCooldown" }, -- 樹皮術
            { id = 61336, type = "spellCooldown" }, -- 求生本能
            { id = 155835, type = "aura", unit = "player" }, -- 針刺毛皮
        },
        [4] = { -- Restoration
            { id = 33891, type = "spellCooldown" }, -- 化身：生命之樹
            { id = 774, type = "aura", unit = "player", pandemicTime = 4.5 }, -- 回春術
            { id = 33763, type = "aura", unit = "player", pandemicTime = 4.5 }, -- 生命之花
            { id = 740, type = "spellCooldown" }, -- 寧靜
            { id = 102342, type = "spellCooldown" }, -- 鐵樹皮術
            { id = 197721, type = "spellCooldown" }, -- 繁茂
        },
        general = {
            { id = 102401, type = "spellCooldown" }, -- 狂野衝鋒
            { id = 29166, type = "spellCooldown" }, -- 啟動
            { id = 391528, type = "spellCooldown" }, -- 召集魂靈
        },
    },
    WARLOCK = {
        specs = {
            [1] = "痛苦 (Affliction)",
            [2] = "惡魔學識 (Demonology)",
            [3] = "毀滅 (Destruction)",
        },
        [1] = { -- Affliction
            { id = 205180, type = "spellCooldown" }, -- 召喚暗凝
            { id = 980, type = "aura", unit = "target", pandemicTime = 5.4 }, -- 痛苦
            { id = 172, type = "aura", unit = "target", pandemicTime = 4.2 }, -- 腐蝕術
            { id = 1259790, type = "aura", unit = "target", pandemicTime = 4.5 }, -- 痛苦動盪
            { id = 48181, type = "aura", unit = "target" }, -- 蝕魂術
            { id = 442726, type = "spellCooldown" }, -- [Hero] 喚魔者：惡意
            { id = 198590, type = "aura", unit = "player" }, -- 吸取靈魂
        },
        [2] = { -- Demonology
            { id = 265187, type = "spellCooldown" }, -- 召喚惡魔暴君
            { id = 264173, type = "aura", unit = "player", maxStacksAlert = 4 }, -- 魔能之核
            { id = 686, type = "spellCooldown", grayOnMove = true }, -- 暗影箭
            { id = 105174, type = "spellCooldown", grayOnMove = true }, -- 古爾丹之手
        },
        [3] = { -- Destruction
            { id = 1122, type = "spellCooldown" }, -- 召喚煉獄火
            { id = 117828, type = "aura", unit = "player", pandemicTime = 1.5 }, -- 爆燃
            { id = 80240, type = "aura", unit = "target" }, -- 浩劫
            { id = 442726, type = "spellCooldown" }, -- [Hero] 喚魔者：惡意
            { id = 29722, type = "spellCooldown", grayOnMove = true }, -- 燒盡
            { id = 116858, type = "spellCooldown", grayOnMove = true }, -- 混沌箭
        },
        general = {
            { id = 104773, type = "spellCooldown" }, -- 心志堅定
            { id = 20707, type = "spellCooldown" }, -- 靈魂石
            { id = 89808, type = "spellCooldown", unit = "pet" }, -- 焦化魔法
            { id = 19647, type = "spellCooldown", unit = "pet" }, -- 法術封鎖
        },
    },
    DEMONHUNTER = {
        specs = {
            [1] = "浩劫 (Havoc)",
            [2] = "復仇 (Vengeance)",
            [3] = "噬滅 (Devourer)",
        },
        [1] = { -- Havoc
            { id = 191427, type = "spellCooldown" }, -- 惡魔化身
            { id = 188499, type = "spellCooldown" }, -- 劍刃之舞
            { id = 179057, type = "aura", unit = "target" }, -- 混沌新星
            { id = 206476, type = "aura", unit = "player", pandemicTime = 1.5 }, -- 能量全開
        },
        [2] = { -- Vengeance
            { id = 187827, type = "spellCooldown" }, -- 惡魔化身
            { id = 203720, type = "spellCooldown" }, -- 惡魔尖刺
            { id = 204596, type = "aura", unit = "target" }, -- 火焰符印
            { id = 207407, type = "spellCooldown" }, -- 靈魂屠夫
            { id = 247456, type = "aura", unit = "target", minStacksAlert = 5 }, -- 脆弱
        },
        [3] = { -- Devourer (SpecID 1480, Retail 12.1.7)
            { id = 1217605, type = "spellCooldown" }, -- 虛無惡魔化身 (Void Metamorphosis)
            { id = 473728, type = "spellCooldown" }, -- 虛無射線 (Void Ray)
            { id = 1221167, type = "spellCooldown" }, -- 崩陷之星 (Collapsing Star)
            { id = 1226019, type = "spellCooldown" }, -- 收割 (Reap)
            { id = 1234195, type = "aura", unit = "target" }, -- 虛無新星 (Void Nova)
            { id = 1241937, type = "aura", unit = "player" }, -- 靈魂獻祭 (Soul Immolation)
            { id = 1245412, type = "spellCooldown" }, -- 虛無之刃 (Voidblade)
            { id = 1234796, type = "spellCooldown" }, -- 轉移 (Shift)
        },
        general = {
            { id = 198589, type = "spellCooldown" }, -- 殘影
            { id = 196718, type = "spellCooldown" }, -- 黑暗
        },
    },
    EVOKER = {
        specs = {
            [1] = "湮滅 (Devastation)",
            [2] = "護存 (Preservation)",
            [3] = "增輝 (Augmentation)",
        },
        [1] = { -- Devastation
            { id = 375087, type = "spellCooldown" }, -- 龍之怒
            { id = 357208, type = "spellCooldown" }, -- 火焰之息
            { id = 356995, type = "spellCooldown", grayOnMove = true, moveBuffs = { 358267 } }, -- 崩解
        },
        [2] = { -- Preservation
            { id = 370960, type = "spellCooldown" }, -- 翡翠共融
            { id = 366155, type = "aura", unit = "player", pandemicTime = 3.6 }, -- 逆轉
            { id = 363534, type = "spellCooldown" }, -- 時光倒轉
            { id = 359816, type = "aura", unit = "player" }, -- 夢境飛翔
            { id = 364343, type = "aura", unit = "player" }, -- 回音
            { id = 370537, type = "aura", unit = "player" }, -- 靜滯
        },
        [3] = { -- Augmentation
            { id = 395152, type = "aura", unit = "player", pandemicTime = 1.5 }, -- 黯黑力量
            { id = 403631, type = "spellCooldown" }, -- 亙古吐息
            { id = 360827, type = "aura", unit = "player" }, -- 極熾鱗片
            { id = 361021, type = "aura", unit = "player" }, -- 感知力量
            { id = 404977, type = "spellCooldown" }, -- 時間跳躍
            { id = 412710, type = "aura", unit = "player" }, -- 永恆不朽
        },
        general = {
            { id = 363916, type = "spellCooldown" }, -- 黑曜鱗片
            { id = 357170, type = "spellCooldown" }, -- 時間擴張
        },
    },
}
