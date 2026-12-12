--[[
    Velora-Hub  |  V1.0  |  Roblox Luau
    - 只支持 中文 / English
    - 黄色主题(Black 黑金 / Amber 琥珀 / Lemon 柠檬)
    - 顶部标题栏:左边 Logo + Velora Hub + 当前游戏(支持=金点 / 不支持=红点),
      右边显示 "当前页面名 | 高级副标题",点哪页就显示哪页
    - 左侧导航(13 项,分 4 组):Home Activity | Main | Tools | Misc | 底部头像 + Free
    - 文字整体提亮:白(主) / 浅灰(次) / 暗灰(分组标题),层次分明
    - 计时器启动即开始;点 "—" 收缩成一条标题栏;悬浮圆角 Logo 开/关 UI(电脑 Ctrl)

]]

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local UIS = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local Stats = game:GetService("Stats")
local TeleportService = game:GetService("TeleportService")
local HttpService = game:GetService("HttpService")
local GuiService = game:GetService("GuiService")
local TextService = game:GetService("TextService")
local MarketplaceService = game:GetService("MarketplaceService")

local LP = Players.LocalPlayer
local Camera = workspace.CurrentCamera or workspace:WaitForChild("Camera")
local genv = (getgenv and getgenv()) or _G
-- 按 X 隐藏后再执行一次脚本:直接叫回原来的界面,功能不中断
if genv.VeloraHub and genv.VeloraHub.IsHidden and genv.VeloraHub.IsHidden() then
	genv.VeloraHub.Show()
	return
end
-- 启动通知(Roblox 原生右下角通知)+ 启动期间重复执行 => 提示等待
do
	local BOOT_SECONDS = 4 -- 启动通知显示多久,这段时间内再执行会提示"请等待"(入场动画结束时也会解锁)
	local BOOT_STALE = 20 -- 保险:万一启动中途报错,超过这个秒数自动解锁
	local function notify(text)
		task.spawn(function()
			for _ = 1, 20 do -- SetCore 刚进游戏时可能还没注册好,失败就重试
				local ok = pcall(function()
					game:GetService("StarterGui"):SetCore("SendNotification", {
						Title = "Velora",
						Text = text,
						Duration = BOOT_SECONDS,
						Icon = "rbxthumb://type=Asset&id=132262896425840&w=150&h=150",
					})
				end)
				if ok then return end
				task.wait(0.25)
			end
		end)
	end
	local last = genv.__VELORA_BOOT
	if last and os.clock() - last < BOOT_STALE then
		notify("请等待…")
		return
	end
	genv.__VELORA_BOOT = os.clock()
	genv.__VELORA_BOOT_SECONDS = BOOT_SECONDS
	notify("Velora 正在启动运行…")
end
if genv.__YSHUB_UNLOAD then pcall(genv.__YSHUB_UNLOAD) end
if genv.__VELORA_UNLOAD then pcall(genv.__VELORA_UNLOAD) end

----------------------------------------------------------------------
-- 配置(改这里)
----------------------------------------------------------------------
local CONFIG = {
	Logo = "rbxthumb://type=Asset&id=132262896425840&w=420&h=420",
	FontStyle = "Builder", -- "Builder"(更清晰,专为小字号界面设计)或 "Gotham"
	Version = "V1.0",
	ScriptURL = "", -- 可选:填你的 loadstring 链接,换服/重连后自动重新执行
	-- 入场动画:Image 填上传后的 V 图标(Velora-Logo-V.png 的 rbxassetid://数字),留空就用上面的 Logo;Enabled = false 关闭;点击/触摸屏幕可跳过
	Intro = { Enabled = true, Image = "", Aspect = 1.454 },
	Links = {
		Discord = "https://discord.gg/yourlink",
		TikTok = "https://www.tiktok.com/@yourname",
		Changelog = "https://yoursite.com/changelog",
		Report = "https://discord.gg/yourlink",
	},
	-- 侧边栏图标默认用符号字符,想换图片就填 rbxassetid,例如 home = "rbxassetid://123"
	Icons = {}, -- 例:Icons = { home = "rbxassetid://123", auto = "rbxassetid://456" }(id: home activity auto farm player visuals event windows server config settings official donate)
	-- 支持的游戏:place / universe 填数字 ID,match 填游戏名里的关键词(小写),name 是侧边栏显示的名字
	-- 匹配到 = 金色点;匹配不到 = 红色点
	SupportedGames = {
		{ match = "steal an egg", name = "Steal An Egg" },
		-- { place = 1234567890, name = "My Game" },
	},
}

-- 给 Steal 页面留的接口(游戏逻辑自己填)
local Hooks = {
	Steal = {
		Toggle = function(on, cfg) end,
		Start = function(cfg) end,
		Stop = function() end,
	},
}

----------------------------------------------------------------------
-- 设计尺寸(设计像素,整体用 UIScale 缩放)
----------------------------------------------------------------------
local SW, HDR = 340, 118 -- 侧边栏宽 / 标题栏高
local W, H = 2279, 1303 -- 窗口
local PX, PY = 209, 34 -- 页面内容偏移(标题已移到顶部标题栏)
local F = setmetatable({}, { __index = function(_, k) return Enum.Font[k] end })
do
	local function pick(n, fb)
		local ok, v = pcall(function() return Enum.Font[n] end)
		return (ok and v) or fb
	end
	if CONFIG.FontStyle == "Builder" then
		F.Gotham = pick("BuilderSans", Enum.Font.Gotham)
		F.GothamMedium = pick("BuilderSansMedium", Enum.Font.GothamMedium)
		F.GothamBold = pick("BuilderSansBold", Enum.Font.GothamBold)
		F.Black = pick("BuilderSansExtraBold", Enum.Font.GothamBlack)
	else
		F.Black = Enum.Font.GothamBlack
	end
end
local LEFT, RIGHT, CENTER = Enum.TextXAlignment.Left, Enum.TextXAlignment.Right, Enum.TextXAlignment.Center

local alive = true
local conns = {}
local function connect(sig, fn)
	local c = sig:Connect(fn)
	conns[#conns + 1] = c
	return c
end

local UIState = { hidden = false, asking = false }

-- 拖动:每一帧直接读鼠标 / 手指位置,滑过别的 UI 也不会被卡住;
-- 松手有三重保险(状态检测 + InputEnded + 触摸静止超时),不会出现"手松了但还在拖"的卡死
local function dragger(source, target, onMoveStart, onFinish, onMove)
	local active
	source.InputBegan:Connect(function(i)
		local mouse = i.UserInputType == Enum.UserInputType.MouseButton1
		if active or not (mouse or i.UserInputType == Enum.UserInputType.Touch) then return end
		local function pointer()
			if mouse then return UIS:GetMouseLocation() end
			return Vector2.new(i.Position.X, i.Position.Y)
		end
		local start, from, moved = pointer(), target and target.Position, false
		local lastP, lastT = start, os.clock()
		local ended
		local function finish()
			if not active then return end
			active:Disconnect()
			active = nil
			if ended then ended:Disconnect() ended = nil end
			UIState.dragging = false
			if onFinish then onFinish(moved) end
		end
		ended = UIS.InputEnded:Connect(function(inp) if inp == i then finish() end end)
		active = connect(RunService.RenderStepped, function()
			local p = pointer()
			local d = p - start
			if p ~= lastP then lastP, lastT = p, os.clock() end
			if not moved and d.Magnitude > 6 then
				moved = true
				UIState.dragging = true
				if onMoveStart then onMoveStart() end
			end
			if moved then
				if onMove then
					onMove(d)
				elseif target then
					target.Position = UDim2.new(from.X.Scale, from.X.Offset + d.X, from.Y.Scale, from.Y.Offset + d.Y)
				end
			end
			local released
			if mouse then
				released = not UIS:IsMouseButtonPressed(Enum.UserInputType.MouseButton1)
			else
				released = i.UserInputState == Enum.UserInputState.End or i.UserInputState == Enum.UserInputState.Cancel
					or (moved and os.clock() - lastT > 4)
			end
			if released or not alive then finish() end
		end)
	end)
end

----------------------------------------------------------------------
-- 主题(全是黄色系)
----------------------------------------------------------------------
local function palette(accent)
	local function c(v) return Color3.fromRGB(v, v, v + 2) end
	return {
		bg = c(11), side = c(14), card = c(17), card2 = c(22),
		stroke = c(40), line = c(31), btn = c(22), btnHover = c(32), btnStroke = c(50),
		field = c(13), trackOff = c(42), knobOff = c(150),
		text = Color3.fromRGB(252, 252, 250), sub = c(194), dim = c(144), ico = c(206),
		accent = accent, ring = accent:Lerp(Color3.new(0, 0, 0), 0.55), onAccent = Color3.fromRGB(28, 20, 6),
		knobOn = Color3.fromRGB(252, 244, 222), soft = accent:Lerp(c(22), 0.86),
	}
end
local THEMES = {
	Black = palette(Color3.fromRGB(246, 190, 52)),
	Amber = palette(Color3.fromRGB(255, 160, 30)),
	Lemon = palette(Color3.fromRGB(250, 224, 64)),
}
local THEME_LIST = { "Black", "Amber", "Lemon" }

----------------------------------------------------------------------
-- 配置存档
----------------------------------------------------------------------
local SAVE = "VeloraHub_config.json"
local Cfg = {
	hideName = false, hideAvatar = false, lang = "English", theme = "Black", glow = true, notify = true, hud = true, uiScale = 1,
	steal = { on = true, zones = { 12, 15, 16 }, antiGuard = true, mapGuard = true, decoy = true, skipToll = false, move = "Teleport", delivery = "Fast tween", retry = 0.15 },
}
pcall(function()
	if isfile and readfile and isfile(SAVE) then
		local d = HttpService:JSONDecode(readfile(SAVE))
		for k, v in pairs(d) do
			if type(v) == "table" and type(Cfg[k]) == "table" then
				for k2, v2 in pairs(v) do Cfg[k][k2] = v2 end
			else
				Cfg[k] = v
			end
		end
	end
end)
local function saveCfg()
	if writefile then pcall(function() writefile(SAVE, HttpService:JSONEncode(Cfg)) end) end
end
if not THEMES[Cfg.theme] then Cfg.theme = "Black" end

local T = THEMES[Cfg.theme]
local bound, hooks, langBound, langHooks = {}, {}, {}, {}

----------------------------------------------------------------------
-- 语言:只有 English / 中文
-- 规则:键就是英文原文,中文表里没有的键就直接显示英文
----------------------------------------------------------------------
local LANGS = { "English", "中文" }
local S = {}
S.English = {
	nav_home = "Home", nav_activity = "Activity", nav_auto = "Auto", nav_farm = "Farm", nav_player = "Player", nav_visuals = "Visuals", nav_event = "Event",
	nav_windows = "UI Windows", nav_server = "Server", nav_config = "Config", nav_settings = "Settings", nav_official = "Official", nav_donate = "Donate",
	sec_main = "MAIN", sec_tools = "TOOLS", sec_misc = "MISC", ver_tag = "V1.0 - Latest version", user_plan = "Free",
	tag_home = "Welcome back", tag_activity = "Your session, in real time", tag_auto = "Hands-free steal automation", tag_farm = "Effortless resource farming", tag_visuals = "Refined visual clarity",
	tag_event = "Live event tracking", tag_windows = "Interface & keybinds", tag_server = "Seamless server control", tag_config = "Your setup, preserved",
	tag_settings = "Fine-tune everything", tag_official = "Join the community", tag_donate = "Unlock the full experience",
	welcome = "Welcome back", running = "Running", search = "Search",
	lbl_profile = "PROFILE", free = "FREE", hide_name = "Hide name", hide_avatar = "Hide avatar", language = "Language", theme = "Theme",
	lbl_live = "LIVE", updated = "UPDATED NOW", fps = "FPS", ping = "PING", lbl_players = "PLAYERS", session = "SESSION", chart = "FPS · PING (LAST 5 MIN)", legend = "— ping",
	lbl_server = "SERVER", rejoin = "Rejoin", rejoin_sub = "Reconnect to this same server", rejoin_btn = "Rejoin", hop = "Server hop", hop_sub = "Move to a different server", hop_btn = "Hop",
	players_row = "Players", players_sub = "Current server", version = "Version", working = "Working",
	lbl_community = "COMMUNITY", discord = "Discord", tiktok = "TikTok", changelog = "Changelog", report = "Report a bug", open = "Open",
	th_Black = "Black", th_Amber = "Amber", th_Lemon = "Lemon",
	sub_steal = "%s mode · %d zones", tag_zones = "%s  ·  %d ZONES", sub_players = "Player control · %d online",
	start_btn = "Start", stop_btn = "Stop",
	close_title = "Close the UI?", close_msg = "All UI will disappear, but features keep running.\nRun the script again to bring it back.", close_cancel = "Cancel", close_ok = "Continue",
}
S["中文"] = {
	nav_home = "主页", nav_activity = "动态", nav_auto = "自动", nav_farm = "农场", nav_player = "玩家", nav_visuals = "视觉", nav_event = "活动",
	nav_windows = "界面窗口", nav_server = "服务器", nav_config = "配置", nav_settings = "设置", nav_official = "官方", nav_donate = "捐赠",
	sec_main = "主要", sec_tools = "工具", sec_misc = "其他", ver_tag = "V1.0 - 最新版本", user_plan = "免费",
	tag_home = "欢迎回来", tag_activity = "你的会话,实时呈现", tag_auto = "全自动偷取,解放双手", tag_farm = "轻松高效的农场", tag_visuals = "清晰精致的视觉", tag_event = "实时活动追踪",
	tag_windows = "界面与快捷键", tag_server = "无缝服务器控制", tag_config = "你的设置,永久保留", tag_settings = "随心微调每个细节", tag_official = "加入官方社区", tag_donate = "解锁完整体验",
	welcome = "欢迎回来", running = "运行中", search = "搜索",
	lbl_profile = "个人资料", free = "免费", hide_name = "隐藏名字", hide_avatar = "隐藏头像", language = "语言", theme = "主题",
	lbl_live = "实时", updated = "刚刚更新", fps = "帧率", ping = "延迟", lbl_players = "玩家", session = "会话", chart = "帧率 · 延迟(最近 5 分钟)", legend = "— 延迟",
	lbl_server = "服务器", rejoin = "重新加入", rejoin_sub = "重新连接到当前服务器", rejoin_btn = "重连", hop = "换服", hop_sub = "切换到其他服务器", hop_btn = "换服",
	players_row = "玩家数", players_sub = "当前服务器", version = "版本", working = "正常",
	lbl_community = "社区", discord = "Discord", tiktok = "TikTok", changelog = "更新日志", report = "反馈问题", open = "打开",
	th_Black = "黑金", th_Amber = "琥珀", th_Lemon = "柠檬",
	sub_steal = "%s 模式 · %d 个区域", tag_zones = "%s  ·  %d 个区域", sub_players = "玩家管理 · 在线 %d 人",
	start_btn = "开始", stop_btn = "停止",
	close_title = "确定要关闭界面吗?", close_msg = "所有界面都会关闭,但功能会继续运行。\n想再打开,重新执行一次脚本即可。", close_cancel = "取消", close_ok = "继续",
	["STATUS"] = "状态说明", ["PREFERENCES"] = "偏好设置",
	["Fully working"] = "完美运行", ["Runs perfectly — every feature is stable."] = "可以完美正常运行,所有功能都很稳定。",
	["Working, still improving"] = "可运行,持续完善中", ["Runs fine, some features are still in progress."] = "可以运行,但部分功能还在完善。",
	["Unstable"] = "不稳定", ["Works sometimes, but features may fail at times."] = "有时可以运行,但功能偶尔会出问题。",
	["Not working"] = "无法运行", ["Cannot run — a major problem is blocking it."] = "完全无法运行,存在重大问题。",
	["STABLE"] = "稳定", ["IN PROGRESS"] = "完善中", ["UNSTABLE"] = "不稳定", ["DOWN"] = "不可用",
	["FPS HUD"] = "帧率悬浮窗", ["Floating FPS and ping readout"] = "悬浮显示帧率与延迟",
	["Smooth"] = "流畅", ["Playable"] = "尚可", ["Laggy"] = "卡顿",
	-- Premium
	["Your plan"] = "你的方案", ["PLAN"] = "方案", ["Upgrade to unlock extra features."] = "升级以解锁更多功能。", ["License key"] = "授权密钥",
	["Redeem"] = "兑换", ["Enter a key first"] = "请先输入密钥", ["Invalid key"] = "密钥无效", ["PERKS"] = "权益",
	["Priority updates"] = "优先更新", ["Extra zones"] = "更多区域", ["Faster routes"] = "更快路线", ["Premium role"] = "会员身份",
	-- Steal
	["AUTO STEAL"] = "自动偷取", ["Steal loop"] = "偷取循环", ["Jumps to the egg, grabs it and flies the return lane."] = "跳到蛋的位置,抓取后沿返回通道飞回。",
	["LAST RETURN"] = "上次返回", ["EGGS"] = "蛋数", ["SUCCESS"] = "成功率", ["NEXT STORM"] = "下次风暴", ["BEST ZONE"] = "最佳区域",
	["TELEPORT ZONES"] = "传送区域", ["ZONE"] = "区域",
	["Cherry Blossom"] = "樱花", ["Titan Temple"] = "泰坦神殿", ["Angels & Demons"] = "天使与恶魔", ["Enchanted Forest"] = "魔法森林", ["Alien Planet"] = "外星球", ["Tundra"] = "苔原",
	["SAFETY"] = "安全", ["Anti guard"] = "防守卫", ["Stay clear of guard knockback"] = "避开守卫击退", ["Map guard"] = "地图保护", ["Never teleport outside the map"] = "绝不传送到地图外",
	["Decoy at start spot"] = "起点诱饵", ["Skip toll areas"] = "跳过收费区域",
	["ROUTE"] = "路线", ["Move to egg"] = "移动到蛋", ["Instant"] = "瞬间", ["Walk"] = "步行", ["Teleport"] = "传送",
	["Delivery method"] = "送达方式", ["Fast tween"] = "快速补间", ["Smooth tween"] = "平滑补间", ["Fly"] = "飞行", ["Retry delay"] = "重试延迟", ["Reset"] = "重置",
	["Steal started"] = "已开始偷取", ["Steal stopped"] = "已停止偷取", ["Delay reset to 0.15s"] = "延迟已重置为 0.15s",
	-- Trade / Visuals / Rage
	["Trade tools"] = "交易工具", ["TRADE"] = "交易", ["FILTERS"] = "过滤", ["Auto accept"] = "自动接受", ["Accept incoming requests"] = "接受收到的请求",
	["Block spam"] = "屏蔽刷屏", ["Ignore repeated requests"] = "忽略重复请求", ["Trade log"] = "交易记录", ["Keep a local history"] = "保留本地记录",
	["Sound alert"] = "声音提醒", ["Play a sound on new trade"] = "有新交易时播放声音", ["Only friends"] = "仅好友", ["Ignore everyone else"] = "忽略其他所有人",
	["Min. value"] = "最低价值", ["Skip low-value trades"] = "跳过低价值交易", ["Auto decline"] = "自动拒绝", ["Decline unknown items"] = "拒绝未知物品",
	["Visual tweaks"] = "视觉调整", ["WORLD"] = "世界", ["HUD"] = "界面", ["Fullbright"] = "全亮", ["Remove darkness"] = "移除黑暗", ["No fog"] = "无雾",
	["Clear distance fog"] = "清除远处的雾", ["FOV boost"] = "视野增强", ["Wider field of view"] = "更宽的视野", ["FPS counter"] = "帧率显示",
	["Show FPS on screen"] = "在屏幕上显示帧率", ["Ping counter"] = "延迟显示", ["Show ping on screen"] = "在屏幕上显示延迟",
	["Advanced options"] = "高级选项", ["RAGE"] = "狂暴", ["LIMITS"] = "限制", ["Auto loop"] = "自动循环", ["Repeat actions"] = "重复执行动作",
	["Fast mode"] = "快速模式", ["Reduce delays"] = "减少延迟", ["Safe mode"] = "安全模式", ["Cap the speed"] = "限制速度", ["Auto stop"] = "自动停止", ["Stop on low health"] = "低血量时停止",
	-- Players / Settings
	["PLAYERS IN SERVER"] = "服务器内玩家", ["Copy"] = "复制", ["Copied %s"] = "已复制 %s",
	["Interface & keybinds"] = "界面与快捷键", ["INTERFACE"] = "界面", ["Glow effect"] = "发光效果", ["Gold light around the window"] = "窗口周围的金色光效",
	["Notifications"] = "通知", ["Small pop-ups at the bottom"] = "底部的小弹窗", ["UI scale"] = "界面缩放", ["Window position"] = "窗口位置",
	["KEYBINDS"] = "快捷键", ["Toggle UI"] = "开关界面", ["Focus search"] = "聚焦搜索", ["Move window"] = "移动窗口", ["Drag top bar"] = "拖动顶部栏",
	["Unload script"] = "卸载脚本", ["Position reset"] = "位置已重置",
	-- 新增页面
	["SESSION LOG"] = "会话记录", ["Velora Hub loaded"] = "Velora Hub 已加载",
	["WINDOW"] = "窗口", ["Collapse window"] = "收起窗口", ["Shrink to the title bar"] = "收缩为标题栏", ["Collapse"] = "收起",
	["Close window"] = "关闭窗口", ["Hide the UI (Ctrl to open)"] = "隐藏界面(Ctrl 可重新打开)", ["Hide"] = "隐藏",
	["SCRIPT"] = "脚本", ["Place ID"] = "地点 ID", ["Job ID"] = "服务器 ID", ["Executor"] = "执行器",
	["NETWORK"] = "网络", ["CONFIG"] = "配置", ["Save config"] = "保存配置", ["Write settings to file"] = "写入配置文件", ["Save"] = "保存",
	["Copy config"] = "复制配置", ["Copy settings as JSON"] = "以 JSON 复制设置", ["Reset config"] = "重置配置", ["Delete the saved file"] = "删除已保存的文件",
	["CURRENT"] = "当前设置", ["File"] = "文件", ["Config saved"] = "配置已保存", ["Config copied"] = "配置已复制", ["Config reset"] = "配置已重置", ["Nothing to reset"] = "没有可重置的内容",
	["ABOUT"] = "关于", ["Built for"] = "适用游戏", ["Status"] = "状态", ["Supported"] = "已支持", ["Not supported"] = "暂不支持",
	["AUTO FARM"] = "自动农场", ["Auto collect"] = "自动收集", ["Pick up drops nearby"] = "拾取附近掉落物", ["Auto hatch"] = "自动孵化", ["Hatch eggs when ready"] = "蛋就绪时自动孵化",
	["Auto sell"] = "自动出售", ["Sell when inventory is full"] = "背包满时自动出售", ["Anti AFK"] = "防挂机", ["Stay connected while idle"] = "闲置时保持连接", ["FARM LIMITS"] = "农场限制",
	["EVENTS"] = "活动", ["Event alerts"] = "活动提醒", ["Notify when an event starts"] = "活动开始时通知", ["Auto join"] = "自动参加", ["Join events automatically"] = "自动参加活动",
	["Event timer"] = "活动倒计时", ["Show the next event countdown"] = "显示下次活动倒计时", ["REWARDS"] = "奖励", ["Auto claim"] = "自动领取", ["Claim rewards when ready"] = "奖励就绪时自动领取",
	["Play a sound on new event"] = "有新活动时播放声音",
	-- 提示
	["Rejoining..."] = "正在重新加入...", ["Searching for a server..."] = "正在搜索服务器...", ["No other server found"] = "没有找到其他服务器",
	["Hopping to a new server..."] = "正在跳转到新服务器...", ["Teleport failed"] = "传送失败", ["%s link copied"] = "已复制 %s 链接",
	["No link set for %s"] = "未设置 %s 链接", ["Version %s copied"] = "已复制版本号 %s", ["No results for \"%s\""] = "没有找到 \"%s\"",
}
if not S[Cfg.lang] then Cfg.lang = "English" end
local curLang = Cfg.lang

local function L(key)
	return (S[curLang] and S[curLang][key]) or S.English[key] or key
end
local function LF(key, ...)
	return string.format(L(key), ...)
end
local function bindText(inst, key, fmt, prop)
	prop = prop or "Text"
	langBound[#langBound + 1] = { inst = inst, key = key, fmt = fmt, prop = prop }
	local s = L(key)
	if fmt then s = fmt(s) end
	inst[prop] = s
end

----------------------------------------------------------------------
-- 基础工具
----------------------------------------------------------------------
local function tw(o, t, props, style, dir)
	local tween = TweenService:Create(o, TweenInfo.new(t, style or Enum.EasingStyle.Quint, dir or Enum.EasingDirection.Out), props)
	tween:Play()
	return tween
end

-- 字号统一放大:越小的字放大越多(小标签最明显),大标题只放一点点
local function fs(n)
	if n <= 18 then return math.floor(n * 1.4 + 0.5)
	elseif n <= 22 then return math.floor(n * 1.34 + 0.5)
	elseif n <= 26 then return math.floor(n * 1.22 + 0.5)
	elseif n <= 30 then return math.floor(n * 1.16 + 0.5)
	elseif n <= 42 then return math.floor(n * 1.08 + 0.5) end
	return n
end

local function mk(class, props, parent)
	local o = Instance.new(class)
	for k, v in pairs(props or {}) do
		if k == "TextSize" then v = fs(v) end
		o[k] = v
	end
	o.Parent = parent
	return o
end

local function bind(inst, prop, key)
	inst[prop] = T[key]
	bound[#bound + 1] = { inst, prop, key }
end

local function corner(o, r)
	return mk("UICorner", { CornerRadius = (r == "full") and UDim.new(0.5, 0) or UDim.new(0, r) }, o)
end

local function strokeOf(o, key, th)
	local s = mk("UIStroke", { Thickness = th or 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border, LineJoinMode = Enum.LineJoinMode.Round }, o)
	bind(s, "Color", key or "stroke")
	return s
end

local function box(parent, x, y, w, h, key, r)
	local f = mk("Frame", { Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h), BorderSizePixel = 0 }, parent)
	if key then bind(f, "BackgroundColor3", key) else f.BackgroundTransparency = 1 end
	if r then corner(f, r) end
	return f
end

local function label(parent, txt, x, y, size, key, font, align, w)
	align = align or LEFT
	if not font then font = (size <= 22 and key == "sub") and F.GothamBold or F.GothamMedium end
	local ax = (align == LEFT) and 0 or ((align == RIGHT) and 1 or 0.5)
	local l = mk("TextLabel", {
		BackgroundTransparency = 1, AnchorPoint = Vector2.new(ax, 0.5), Position = UDim2.fromOffset(x, y),
		Size = UDim2.fromOffset(w or 700, fs(size) + 14), Font = font, TextSize = size,
		TextXAlignment = align, TextYAlignment = Enum.TextYAlignment.Center, Text = "",
	}, parent)
	bind(l, "TextColor3", key or "text")
	if type(txt) == "string" and txt:sub(1, 1) == "$" then bindText(l, txt:sub(2)) else l.Text = txt or "" end
	return l
end

local function div(parent, y, x, w)
	return box(parent, x or 35, y, w or 689, 2, "line")
end

local function copyText(s)
	local f = setclipboard or toclipboard or (Clipboard and Clipboard.set)
	if f then pcall(f, s) end
end

local function applyLang(l)
	curLang = l
	Cfg.lang = l
	for _, e in ipairs(langBound) do
		local s = L(e.key)
		if e.fmt then s = e.fmt(s) end
		e.inst[e.prop] = s
	end
	for _, f in ipairs(langHooks) do pcall(f) end
	saveCfg()
end

local function applyTheme(name)
	T = THEMES[name] or THEMES.Black
	Cfg.theme = name
	for _, b in ipairs(bound) do
		pcall(function() tw(b[1], 0.35, { [b[2]] = T[b[3]] }) end)
	end
	for _, f in ipairs(hooks) do pcall(f) end
	saveCfg()
end

----------------------------------------------------------------------
-- ScreenGui / 容器
----------------------------------------------------------------------
local gui = Instance.new("ScreenGui")
gui.Name = "VeloraHub"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.DisplayOrder = 999
pcall(function() if syn and syn.protect_gui then syn.protect_gui(gui) end end)
local okParent = pcall(function() gui.Parent = (gethui and gethui()) or game:GetService("CoreGui") end)
if not okParent or not gui.Parent then gui.Parent = LP:WaitForChild("PlayerGui") end

local Fx = { RAD = 40, halos = {} }

----------------------------------------------------------------------
-- 白色矢量图标:全部用 Frame / UIStroke 拼出来
-- (Gotham 字体里没有 ✕ ✓ ▼ ⌂ 这类符号,会显示成方框;emoji 又是彩色的,所以自己画)
----------------------------------------------------------------------
do
	local function build(name, px, color)
		local root = mk("Frame", { BackgroundTransparency = 1, BorderSizePixel = 0, Size = UDim2.fromOffset(px, px) })
		local k = px / 40
		local fills, strokes = {}, {}
		local function line(x1, y1, x2, y2, th)
			th = (th or 3.2) * k
			local dx, dy = (x2 - x1) * k, (y2 - y1) * k
			local f = mk("Frame", {
				AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset((x1 + x2) / 2 * k, (y1 + y2) / 2 * k),
				Size = UDim2.fromOffset(math.sqrt(dx * dx + dy * dy) + th * 0.5, th), Rotation = math.deg(math.atan2(dy, dx)),
				BorderSizePixel = 0, BackgroundColor3 = color,
			}, root)
			corner(f, "full")
			fills[#fills + 1] = f
		end
		local function fill(cx, cy, w, h, r, rot)
			local f = mk("Frame", {
				AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(cx * k, cy * k), Size = UDim2.fromOffset(w * k, h * k),
				Rotation = rot or 0, BorderSizePixel = 0, BackgroundColor3 = color,
			}, root)
			if r == "full" then corner(f, "full") elseif r and r > 0 then corner(f, r * k) end
			fills[#fills + 1] = f
		end
		local function ring(x, y, w, h, r, th, rot)
			th = (th or 3.2) * k
			local f = mk("Frame", {
				AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset((x + w / 2) * k, (y + h / 2) * k),
				Size = UDim2.fromOffset(math.max(w * k - th * 2, 1), math.max(h * k - th * 2, 1)),
				Rotation = rot or 0, BackgroundTransparency = 1, BorderSizePixel = 0,
			}, root)
			if r == "full" then corner(f, "full") elseif r and r > 0 then corner(f, r * k) end
			strokes[#strokes + 1] = mk("UIStroke", { Thickness = th, Color = color, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, f)
		end
		local function poly(pts, th, closed)
			for i = 1, #pts - 1 do line(pts[i][1], pts[i][2], pts[i + 1][1], pts[i + 1][2], th) end
			if closed then line(pts[#pts][1], pts[#pts][2], pts[1][1], pts[1][2], th) end
		end

		if name == "home" then
			poly({ { 5, 19 }, { 20, 6 }, { 35, 19 } })
			poly({ { 10, 17 }, { 10, 33 }, { 30, 33 }, { 30, 17 } })
			ring(16.5, 24, 7, 9, 2, 2.6)
		elseif name == "activity" then
			poly({ { 4, 22 }, { 12, 22 }, { 17, 9 }, { 23, 33 }, { 28, 16 }, { 31, 22 }, { 36, 22 } }, 3)
		elseif name == "auto" then
			poly({ { 23, 4 }, { 9, 23 }, { 19, 23 }, { 16, 36 }, { 31, 16 }, { 21, 16 } }, 2.8, true)
		elseif name == "farm" then
			line(20, 35, 20, 18)
			line(11, 35, 29, 35)
			ring(6, 15.5, 14, 9, 4.5, 2.8, 28)
			ring(20, 9.5, 14, 9, 4.5, 2.8, -28)
		elseif name == "player" then
			ring(13, 5, 14, 14, "full", 3)
			ring(7, 23, 26, 12, 6, 3)
		elseif name == "visuals" then
			ring(3, 11, 34, 18, "full", 3)
			ring(14.5, 14.5, 11, 11, "full", 2.8)
			fill(20, 20, 3, 3, "full")
		elseif name == "event" then
			ring(6, 8, 28, 26, 4, 3)
			line(8, 17, 32, 17, 2.6)
			line(14, 4.5, 14, 11, 3)
			line(26, 4.5, 26, 11, 3)
			fill(15, 25, 4, 4, 1.2)
			fill(25, 25, 4, 4, 1.2)
		elseif name == "windows" then
			ring(5, 8, 30, 24, 4, 3)
			line(6, 15.5, 34, 15.5, 2.6)
			fill(10.5, 11.8, 2.6, 2.6, "full")
		elseif name == "server" then
			ring(6, 6, 28, 12, 4, 3)
			ring(6, 22, 28, 12, 4, 3)
			fill(12, 12, 3.6, 3.6, "full")
			fill(12, 28, 3.6, 3.6, "full")
		elseif name == "config" then
			for _, r in ipairs({ { 10, 27 }, { 20, 13 }, { 30, 23 } }) do
				line(5, r[1], 35, r[1], 2.6)
				fill(r[2], r[1], 8.5, 8.5, "full")
			end
		elseif name == "settings" then
			ring(8, 8, 24, 24, "full", 3)
			ring(15.5, 15.5, 9, 9, "full", 2.8)
			for a = 0, 7 do
				local r = math.rad(a * 45)
				line(20 + 11.5 * math.cos(r), 20 + 11.5 * math.sin(r), 20 + 18 * math.cos(r), 20 + 18 * math.sin(r), 4.2)
			end
		elseif name == "official" then
			ring(4, 4, 32, 32, "full", 3)
			poly({ { 12, 20.5 }, { 18, 26.5 }, { 28.5, 14.5 } }, 3.2)
		elseif name == "donate" then
			fill(14.35, 16.35, 16, 16, "full")
			fill(25.65, 16.35, 16, 16, "full")
			fill(20, 22, 16, 16, 3, 45)
		elseif name == "check" then
			poly({ { 8, 21 }, { 16, 29 }, { 32, 11 } }, 4)
		elseif name == "cross" then
			line(10, 10, 30, 30, 4)
			line(30, 10, 10, 30, 4)
		elseif name == "arrow" or name == "hop" then
			line(6, 20, 33, 20, 3.6)
			line(23, 10, 33, 20, 3.6)
			line(23, 30, 33, 20, 3.6)
		elseif name == "chevron" then
			poly({ { 8, 14 }, { 20, 26 }, { 32, 14 } }, 4)
		elseif name == "play" then
			poly({ { 12, 7 }, { 12, 33 }, { 33, 20 } }, 3.4, true)
		elseif name == "stop" then
			fill(20, 20, 22, 22, 5)
		elseif name == "open" then
			line(10, 30, 30, 10, 3.6)
			poly({ { 14, 10 }, { 30, 10 }, { 30, 26 } }, 3.6)
		elseif name == "refresh" then
			local pts = {}
			for a = 25, 325, 15 do
				local r = math.rad(a)
				pts[#pts + 1] = { 20 + 12.5 * math.cos(r), 20 + 12.5 * math.sin(r) }
			end
			poly(pts, 3.4)
			local E = pts[#pts]
			local ar = math.rad(325)
			local tx, ty = -math.sin(ar), math.cos(ar)
			local tip = { E[1] + tx * 3, E[2] + ty * 3 }
			for _, deg in ipairs({ 40, -40 }) do
				local a = math.rad(deg)
				local bx, by = -tx, -ty
				line(tip[1], tip[2], tip[1] + (bx * math.cos(a) - by * math.sin(a)) * 7, tip[2] + (bx * math.sin(a) + by * math.cos(a)) * 7, 3.4)
			end
		end

		local obj = { root = root }
		function obj.paint(c, t)
			for _, f in ipairs(fills) do
				if t and t > 0 then tw(f, t, { BackgroundColor3 = c }) else f.BackgroundColor3 = c end
			end
			for _, s in ipairs(strokes) do
				if t and t > 0 then tw(s, t, { Color = c }) else s.Color = c end
			end
		end
		return obj
	end

	-- col:主题色的键名(会跟着主题变)或者一个 Color3
	function Fx.icon(name, parent, px, col)
		local key = type(col) == "string" and col or nil
		local obj = build(name, px, key and T[key] or col or Color3.new(1, 1, 1))
		obj.root.Parent = parent
		if key then hooks[#hooks + 1] = function() obj.paint(T[key], 0.35) end end
		return obj
	end
end

local Holder = mk("Frame", { Name = "Holder", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), BackgroundTransparency = 1, Size = UDim2.fromOffset(W * 0.4, H * 0.4) }, gui)
local Inner = mk("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(W, H), BackgroundTransparency = 1 }, Holder)
local Scale = mk("UIScale", { Scale = 0.4 }, Inner)

-- 窗口:普通 Frame(不用 CanvasGroup,CanvasGroup 会把文字渲染成模糊的贴图)
local Win = mk("Frame", { Size = UDim2.fromOffset(W, H), BorderSizePixel = 0, ClipsDescendants = true, ZIndex = 2 }, Inner)
bind(Win, "BackgroundColor3", "bg")
corner(Win, Fx.RAD)

-- 淡入淡出用一层同色"面纱"代替 GroupTransparency
Fx.veil = mk("Frame", { Size = UDim2.fromScale(1, 1), BorderSizePixel = 0, ZIndex = 40, Active = false }, Win)
bind(Fx.veil, "BackgroundColor3", "bg")
corner(Fx.veil, Fx.RAD)

-- 细金边(照参考图:1~2px 的细线,上下中间稍亮,没有厚厚的外发光)
local Border = mk("Frame", { Size = UDim2.fromOffset(W, H), BackgroundTransparency = 1, ZIndex = 3 }, Inner)
corner(Border, Fx.RAD)
-- 外围光环:渐变色边框 + 三层柔光,渐变会缓慢旋转(扫光),比单色发光更精致
local BStroke = mk("UIStroke", { Color = Color3.new(1, 1, 1), Thickness = 4, Transparency = 1, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, Border)
local BGrad = mk("UIGradient", {}, BStroke)
function Fx.shade(c, k) return c:Lerp(Color3.new(1, 1, 1), k) end
function Fx.warm(c)
	local h, s, v = c:ToHSV()
	return Color3.fromHSV((h - 0.045) % 1, math.min(1, s * 1.05), v)
end
local function paintBorder()
	local a = T.accent
	BGrad.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, T.ring), ColorSequenceKeypoint.new(0.22, a), ColorSequenceKeypoint.new(0.5, Fx.shade(a, 0.72)),
		ColorSequenceKeypoint.new(0.78, Fx.warm(a)), ColorSequenceKeypoint.new(1, T.ring),
	})
	for _, h in ipairs(Fx.halos) do
		h.g.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Fx.warm(a)), ColorSequenceKeypoint.new(0.5, Fx.shade(a, 0.5)), ColorSequenceKeypoint.new(1, Fx.warm(a)),
		})
	end
end
Fx.spinB, Fx.spinH = {}, {}
function Fx.spin(list, g)
	g.Rotation = 0
	list[#list + 1] = g
end
Fx.spin(Fx.spinB, BGrad)

-- 三层柔光:越往外越淡,两个亮区沿着边框慢慢绕一圈
for _, hd in ipairs({ { 8, 0.55 }, { 18, 0.8 }, { 30, 0.92 } }) do
	local hf = mk("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Visible = false }, Border)
	corner(hf, Fx.RAD)
	local hs = mk("UIStroke", { Color = Color3.new(1, 1, 1), Thickness = hd[1], Transparency = 1, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, hf)
	local g, lo = hd[2], math.min(1, hd[2] + 0.3)
	local hg = mk("UIGradient", {
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, lo), NumberSequenceKeypoint.new(0.25, g), NumberSequenceKeypoint.new(0.5, lo),
			NumberSequenceKeypoint.new(0.75, g), NumberSequenceKeypoint.new(1, lo),
		}),
	}, hs)
	Fx.spin(Fx.spinH, hg)
	Fx.halos[#Fx.halos + 1] = { f = hf, s = hs, g = hg, on = false }
end
paintBorder()
hooks[#hooks + 1] = paintBorder
function Fx.setGlow(on)
	for _, h in ipairs(Fx.halos) do
		h.on = on and true or false
		if on then h.f.Visible = true end
		tw(h.s, 0.35, { Transparency = on and 0 or 1 })
		if not on then task.delay(0.37, function() if not h.on then h.f.Visible = false end end) end
	end
end

-- 侧边栏(在标题栏下面)+ 标题栏(整条宽度)
local Side = box(Win, 0, HDR, SW, H - HDR, nil)
Side.ZIndex = 4
do -- 侧边栏底色:分三块拼,左下角跟着窗口圆角
	local function fillSide(x, y, w, h, r) local f = box(Side, x, y, w, h, "side", r) f.ZIndex = 1 end
	fillSide(0, 0, SW, H - HDR - Fx.RAD, nil)
	fillSide(0, H - HDR - Fx.RAD * 2, SW, Fx.RAD * 2, Fx.RAD)
	fillSide(SW - Fx.RAD, H - HDR - Fx.RAD, Fx.RAD, Fx.RAD, nil)
end
box(Side, SW - 2, 0, 2, H - HDR, "line")
local Header = mk("Frame", { Size = UDim2.fromOffset(W, HDR), BackgroundTransparency = 1, ZIndex = 4 }, Win)
local HLine = box(Win, 0, HDR, W, 2, "line")
HLine.ZIndex = 5
-- 切页时用同色幕布淡入淡出(代替 CanvasGroup 的透明度)
Fx.curtain = mk("Frame", { Position = UDim2.fromOffset(SW, HDR + 2), Size = UDim2.fromOffset(W - SW, H - HDR - 2), BorderSizePixel = 0, BackgroundTransparency = 1, Visible = false, ZIndex = 3 }, Win)
bind(Fx.curtain, "BackgroundColor3", "bg")

-- 覆盖层(下拉 / 提示)
local Over = mk("Frame", { Size = UDim2.fromOffset(W, H), BackgroundTransparency = 1, ZIndex = 20 }, Win)
local Blocker = mk("TextButton", { Text = "", BackgroundTransparency = 1, Size = UDim2.fromOffset(W, H), Visible = false, ZIndex = 1, AutoButtonColor = false }, Over)
local activePopup
local function closePopup()
	if activePopup then
		local p = activePopup
		activePopup = nil
		p.close()
	end
end
Blocker.MouseButton1Click:Connect(closePopup)

local switchPage, setVisible, unload, refreshHeader, toggleUI, toast

----------------------------------------------------------------------
-- 提示(toast)
----------------------------------------------------------------------
local actLog, actRender = {}, nil
local function pushActivity(msg)
	actLog[#actLog + 1] = { t = os.date("%H:%M:%S"), msg = msg }
	if #actLog > 100 then table.remove(actLog, 1) end
	if actRender then pcall(actRender) end
end

local currentToast
function toast(msg)
	pushActivity(msg)
	if not Cfg.notify then return end
	if currentToast then currentToast:Destroy() end
	local size = TextService:GetTextSize(msg, 26, F.GothamMedium, Vector2.new(1400, 100))
	local w = size.X + 90
	local cx = SW + (W - SW) / 2
	local f = mk("Frame", { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromOffset(cx, H - 12), Size = UDim2.fromOffset(w, 66), BackgroundColor3 = T.card2, BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 3 }, Over)
	corner(f, 33)
	local st = mk("UIStroke", { Color = T.accent, Thickness = 2, Transparency = 1, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, f)
	local dot = mk("Frame", { Position = UDim2.fromOffset(26, 26), Size = UDim2.fromOffset(14, 14), BackgroundColor3 = T.accent, BackgroundTransparency = 1, BorderSizePixel = 0 }, f)
	corner(dot, "full")
	local tl = mk("TextLabel", { BackgroundTransparency = 1, Position = UDim2.fromOffset(54, 0), Size = UDim2.new(1, -70, 1, 0), Font = F.GothamMedium, TextSize = 26, Text = msg, TextColor3 = T.text, TextTransparency = 1, TextXAlignment = LEFT }, f)
	tw(f, 0.25, { Position = UDim2.fromOffset(cx, H - 34), BackgroundTransparency = 0 })
	tw(st, 0.25, { Transparency = 0.2 })
	tw(dot, 0.25, { BackgroundTransparency = 0 })
	tw(tl, 0.25, { TextTransparency = 0 })
	currentToast = f
	task.delay(2.4, function()
		if currentToast == f then
			tw(f, 0.25, { Position = UDim2.fromOffset(cx, H - 12), BackgroundTransparency = 1 })
			tw(st, 0.25, { Transparency = 1 })
			tw(dot, 0.25, { BackgroundTransparency = 1 })
			tw(tl, 0.25, { TextTransparency = 1 })
			task.delay(0.3, function() f:Destroy() if currentToast == f then currentToast = nil end end)
		end
	end)
end

----------------------------------------------------------------------
-- 组件:卡片 / 开关 / 按钮 / 下拉 / 分段 / 滑块
----------------------------------------------------------------------
local function card(parent, x, y, w, h)
	local f = box(parent, x, y, w, h, "card", 42)
	mk("UIGradient", { Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(224, 224, 224)), Rotation = 90 }, f)
	strokeOf(f, "stroke", 2)
	return f
end

local function Toggle(parent, x, y, w, h, init, cb)
	local state = init and true or false
	local track = mk("TextButton", { Text = "", AutoButtonColor = false, Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h), BorderSizePixel = 0 }, parent)
	corner(track, "full")
	local d = h - 10
	local knob = mk("Frame", { Size = UDim2.fromOffset(d, d), Position = UDim2.fromOffset(5, 5), BorderSizePixel = 0 }, track)
	corner(knob, "full")
	local function render(anim)
		local ti = anim and TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.Out) or TweenInfo.new(0)
		TweenService:Create(knob, ti, {
			Position = UDim2.fromOffset(state and (w - d - 5) or 5, 5), Size = UDim2.fromOffset(d, d),
			BackgroundColor3 = state and T.onAccent or T.knobOff,
		}):Play()
		TweenService:Create(track, TweenInfo.new(anim and 0.22 or 0), { BackgroundColor3 = state and T.accent or T.trackOff }):Play()
	end
	render(false)
	hooks[#hooks + 1] = function() render(true) end
	track.MouseButton1Down:Connect(function()
		tw(knob, 0.12, { Size = UDim2.fromOffset(d + 12, d), Position = UDim2.fromOffset(state and (w - d - 5 - 12) or 5, 5) })
	end)
	track.MouseLeave:Connect(function() render(true) end)
	local obj = {}
	function obj.Set(v, silent)
		state = v and true or false
		render(true)
		if not silent and cb then task.spawn(cb, state) end
	end
	function obj.Get() return state end
	track.MouseButton1Click:Connect(function()
		state = not state
		render(true)
		if cb then task.spawn(cb, state) end
	end)
	return obj
end

local function Button(parent, x, y, w, h, txt, cb, opts)
	opts = opts or {}
	local primary = opts.primary
	local b = mk("TextButton", { Text = "", AutoButtonColor = false, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(x + w / 2, y + h / 2), Size = UDim2.fromOffset(w, h), BorderSizePixel = 0 }, parent)
	corner(b, opts.r or 18)
	local st = mk("UIStroke", { Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, b)
	local us = mk("UIScale", {}, b)
	if primary then mk("UIGradient", { Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(205, 205, 205)), Rotation = 90 }, b) end
	local l = label(b, txt, w / 2, h / 2, opts.size or 26, primary and "onAccent" or "text", primary and F.GothamBold or F.GothamMedium, CENTER, w)
	local icons
	if opts.icon then
		local row = mk("Frame", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1) }, b)
		mk("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center, VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, 12), SortOrder = Enum.SortOrder.LayoutOrder }, row)
		l.Parent = row
		l.AutomaticSize = Enum.AutomaticSize.X
		l.Size = UDim2.fromOffset(0, (opts.size or 26) + 14)
		l.TextXAlignment = LEFT
		l.LayoutOrder = 2
		icons = {}
		local first = true
		for _, nm in ipairs(type(opts.icon) == "table" and opts.icon or { opts.icon }) do
			local ic = Fx.icon(nm, row, (opts.size or 26) + 2, primary and "onAccent" or "text")
			ic.root.LayoutOrder = 1
			ic.root.Visible = first
			first = false
			icons[nm] = ic
		end
	end
	local function setIcon(nm)
		if icons then for k2, ic in pairs(icons) do ic.root.Visible = (k2 == nm) end end
	end
	local hover = false
	local function paint(anim)
		local bg = primary and (hover and T.accent:Lerp(Color3.new(1, 1, 1), 0.14) or T.accent) or (hover and T.btnHover or T.btn)
		local sc = primary and bg or (hover and T.ring or T.btnStroke)
		tw(b, anim and 0.15 or 0, { BackgroundColor3 = bg })
		tw(st, anim and 0.15 or 0, { Color = sc })
	end
	paint(false)
	hooks[#hooks + 1] = function() paint(true) end
	b.MouseEnter:Connect(function() hover = true paint(true) end)
	b.MouseLeave:Connect(function() hover = false paint(true) tw(us, 0.12, { Scale = 1 }) end)
	b.MouseButton1Down:Connect(function() tw(us, 0.08, { Scale = 0.95 }) end)
	b.MouseButton1Up:Connect(function() tw(us, 0.18, { Scale = 1 }, Enum.EasingStyle.Back) end)
	b.MouseButton1Click:Connect(function() if cb then task.spawn(cb) end end)
	return b, l, setIcon
end

local function Dropdown(parent, x, y, w, h, values, cur, fmt, cb)
	local btn = mk("TextButton", { Text = "", AutoButtonColor = false, Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h), BorderSizePixel = 0 }, parent)
	bind(btn, "BackgroundColor3", "field")
	corner(btn, 16)
	strokeOf(btn, "btnStroke", 2)
	local txt = label(btn, "", 24, h / 2, 27, "text", F.GothamMedium, LEFT, w - 70)
	local arrow = Fx.icon("chevron", btn, 22, "sub").root
	arrow.AnchorPoint = Vector2.new(0.5, 0.5)
	arrow.Position = UDim2.fromOffset(w - 34, h / 2)
	local list = mk("Frame", { Visible = false, ClipsDescendants = true, BorderSizePixel = 0, Size = UDim2.fromOffset(w, 0), ZIndex = 2 }, Over)
	bind(list, "BackgroundColor3", "field")
	corner(list, 18)
	strokeOf(list, "ring", 2)
	local obj = { value = cur }
	local opts = {}
	local isOpen = false
	local function refresh()
		txt.Text = fmt(obj.value)
		for i, o in ipairs(opts) do
			o.l.Text = fmt(values[i])
			o.l.TextColor3 = (values[i] == obj.value) and T.accent or T.text
		end
	end
	for i, v in ipairs(values) do
		local o = mk("TextButton", { Text = "", AutoButtonColor = false, BackgroundTransparency = 1, Position = UDim2.fromOffset(6, 6 + (i - 1) * h), Size = UDim2.fromOffset(w - 12, h), BorderSizePixel = 0 }, list)
		bind(o, "BackgroundColor3", "btnHover")
		corner(o, 12)
		local l = mk("TextLabel", { BackgroundTransparency = 1, Position = UDim2.fromOffset(18, 0), Size = UDim2.new(1, -30, 1, 0), Font = F.GothamMedium, TextSize = 26, TextXAlignment = LEFT, Text = "" }, o)
		opts[i] = { l = l }
		o.MouseEnter:Connect(function() tw(o, 0.12, { BackgroundTransparency = 0 }) end)
		o.MouseLeave:Connect(function() tw(o, 0.12, { BackgroundTransparency = 1 }) end)
		o.MouseButton1Click:Connect(function()
			obj.value = v
			refresh()
			closePopup()
			if cb then task.spawn(cb, v) end
		end)
	end
	local function close()
		if not isOpen then return end
		isOpen = false
		tw(arrow, 0.2, { Rotation = 0 })
		tw(list, 0.18, { Size = UDim2.fromOffset(w, 0) })
		Blocker.Visible = false
		task.delay(0.19, function() if not isOpen then list.Visible = false end end)
	end
	obj.close = close
	local function open()
		closePopup()
		isOpen = true
		local rel = (btn.AbsolutePosition - Over.AbsolutePosition) / Scale.Scale
		list.Position = UDim2.fromOffset(rel.X, rel.Y + h + 8)
		list.Size = UDim2.fromOffset(w, 0)
		list.Visible = true
		Blocker.Visible = true
		refresh()
		tw(arrow, 0.2, { Rotation = 180 })
		tw(list, 0.25, { Size = UDim2.fromOffset(w, #values * h + 12) })
		activePopup = obj
	end
	btn.MouseButton1Click:Connect(function() if isOpen then closePopup() else open() end end)
	function obj.set(v, silent)
		obj.value = v
		refresh()
		if not silent and cb then cb(v) end
	end
	hooks[#hooks + 1] = refresh
	langHooks[#langHooks + 1] = refresh
	refresh()
	return obj
end

local function Segmented(parent, x, y, w, h, values, cur, fmt, cb)
	local bg = box(parent, x, y, w, h, "field", 16)
	strokeOf(bg, "btnStroke", 2)
	local n = #values
	local sw = (w - 8) / n
	local obj = { value = table.find(values, cur) and cur or values[1] }
	local hi = box(bg, 4, 4, sw, h - 8, "accent", 12)
	local btns = {}
	local function paint(anim)
		local idx = table.find(values, obj.value) or 1
		tw(hi, anim and 0.3 or 0, { Position = UDim2.fromOffset(4 + (idx - 1) * sw, 4) }, Enum.EasingStyle.Back)
		for i, b in ipairs(btns) do
			tw(b, anim and 0.2 or 0, { TextColor3 = (i == idx) and T.onAccent or T.sub })
		end
	end
	for i, v in ipairs(values) do
		local b = mk("TextButton", { AutoButtonColor = false, BackgroundTransparency = 1, Position = UDim2.fromOffset(4 + (i - 1) * sw, 4), Size = UDim2.fromOffset(sw, h - 8), Font = F.GothamMedium, TextSize = 26, Text = fmt(v), TextColor3 = T.sub }, bg)
		btns[i] = b
		b.MouseButton1Click:Connect(function()
			obj.value = v
			paint(true)
			if cb then task.spawn(cb, v) end
		end)
	end
	paint(false)
	hooks[#hooks + 1] = function() paint(true) end
	langHooks[#langHooks + 1] = function()
		for i, b in ipairs(btns) do b.Text = fmt(values[i]) end
	end
	return obj
end

local function Slider(parent, x, y, w, mn, mx, init, cb)
	local track = box(parent, x, y - 4, w, 8, "trackOff", 4)
	local fill = box(track, 0, 0, 0, 8, "accent", 4)
	local knob = box(parent, x, y, 30, 30, "knobOn", "full")
	knob.AnchorPoint = Vector2.new(0.5, 0.5)
	strokeOf(knob, "accent", 3)
	local hit = mk("TextButton", { Text = "", BackgroundTransparency = 1, Position = UDim2.fromOffset(x - 20, y - 26), Size = UDim2.fromOffset(w + 40, 52) }, parent)
	local obj = { value = init }
	local function render(a)
		a = math.clamp(a, 0, 1)
		fill.Size = UDim2.fromOffset(w * a, 8)
		knob.Position = UDim2.fromOffset(x + w * a, y)
	end
	render((init - mn) / (mx - mn))
	local dragging = false
	local function fromX(px)
		local a = math.clamp((px - track.AbsolutePosition.X) / math.max(track.AbsoluteSize.X, 1), 0, 1)
		obj.value = math.floor((mn + a * (mx - mn)) * 100 + 0.5) / 100
		render((obj.value - mn) / (mx - mn))
		if cb then cb(obj.value) end
	end
	hit.InputBegan:Connect(function(i)
		if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
			dragging = true
			tw(knob, 0.1, { Size = UDim2.fromOffset(38, 38) })
			fromX(i.Position.X)
		end
	end)
	connect(UIS.InputChanged, function(i)
		if dragging and (i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch) then
			fromX(i.Position.X)
		end
	end)
	connect(UIS.InputEnded, function(i)
		if dragging and (i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch) then
			dragging = false
			tw(knob, 0.18, { Size = UDim2.fromOffset(30, 30) }, Enum.EasingStyle.Back)
		end
	end)
	return obj
end

-- 一行标题(+副标题)
local function rowHead(c, cy, title, sub)
	if sub then
		label(c, title, 35, cy - 15, 28, "text", F.GothamMedium)
		label(c, sub, 35, cy + 16, 24, "sub", F.Gotham)
	else
		label(c, title, 35, cy, 28, "text", F.GothamMedium)
	end
end

----------------------------------------------------------------------
-- 页面容器(内容整体下移 PY,上面留给页面标题)
----------------------------------------------------------------------
local PAGE_LIST = { "home", "activity", "auto", "farm", "player", "visuals", "event", "windows", "server", "config", "settings", "official", "donate" }
local Pages = {}
for _, id in ipairs(PAGE_LIST) do
	Pages[id] = {
		navKey = "nav_" .. id,
		sub = function() return L("tag_" .. id) end,
		frame = mk("Frame", { Name = id, Position = UDim2.fromOffset(PX, PY), Size = UDim2.fromOffset(2070, 1233), BackgroundTransparency = 1, Visible = false, ZIndex = 1 }, Win),
	}
end

----------------------------------------------------------------------
-- 窗口显示 / 缩放 / 收缩
----------------------------------------------------------------------
local visible = false
local collapsed = false
local curScale = 0.4
local function computeScale()
	local vp = Camera.ViewportSize
	local touch = UIS.TouchEnabled and not UIS.KeyboardEnabled
	local s
	if touch then s = math.min(vp.X * 0.94 / W, vp.Y * 0.92 / H) else s = math.min(vp.X * 0.5 / W, vp.Y * 0.82 / H) end
	return math.clamp(s * (Cfg.uiScale or 1), 0.12, 2)
end
local function applyScale()
	local s = computeScale()
	local wPx = math.max(2, math.floor(W * s / 2 + 0.5) * 2) -- 宽度取偶数像素,文字不会落在半个像素上
	s = wPx / W
	curScale = s
	Holder.Size = UDim2.fromOffset(wPx, math.max(2, math.floor(H * s / 2 + 0.5) * 2))
	Scale.Scale = s
end

local fabStroke
function setVisible(v)
	visible = v
	closePopup()
	if v then
		Holder.Visible = true
		Fx.veil.Visible = true
		Fx.veil.BackgroundTransparency = 0
		Scale.Scale = curScale * 0.88
		tw(Scale, 0.45, { Scale = curScale }, Enum.EasingStyle.Back)
		tw(Fx.veil, 0.3, { BackgroundTransparency = 1 })
		task.delay(0.32, function() if visible then Fx.veil.Visible = false end end)
		Fx.setGlow(Cfg.glow)
		tw(BStroke, 0.25, { Transparency = 0 })
	else
		Fx.veil.Visible = true
		tw(Fx.veil, 0.18, { BackgroundTransparency = 0 })
		tw(Scale, 0.25, { Scale = curScale * 0.92 })
		Fx.setGlow(false)
		tw(BStroke, 0.2, { Transparency = 1 })
		task.delay(0.27, function() if not visible then Holder.Visible = false end end)
	end
end
function toggleUI() setVisible(not visible) end

connect(Camera:GetPropertyChangedSignal("ViewportSize"), function() applyScale() end)

----------------------------------------------------------------------
-- 身份(名字 / 头像)
----------------------------------------------------------------------
local nameLabels, handleLabels, avatarImgs = {}, {}, {}
local thumb = ""
local function applyIdentity()
	for _, l in ipairs(nameLabels) do l.Text = Cfg.hideName and "••••••••" or LP.DisplayName end
	for _, l in ipairs(handleLabels) do l.Text = Cfg.hideName and "@••••••••" or ("@" .. LP.Name) end
	for _, i in ipairs(avatarImgs) do
		i.Image = thumb
		tw(i, 0.25, { ImageTransparency = Cfg.hideAvatar and 1 or 0 })
	end
end
task.spawn(function()
	local ok, img = pcall(function()
		return Players:GetUserThumbnailAsync(LP.UserId, Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size150x150)
	end)
	if ok and img then thumb = img end
	if alive then applyIdentity() end
end)

----------------------------------------------------------------------
-- 实时数据 / 服务器操作
----------------------------------------------------------------------
local Live = { fps = 0, ping = 0, players = 0, max = 0, up = 0 }
local tickers = {}
local badges = {}
local function setBadge(id, n)
	if badges[id] then badges[id].Text = tostring(n) end
end

local function getPing()
	local ok, v = pcall(function() return Stats.Network.ServerStatsItem["Data Ping"]:GetValue() end)
	if ok and v then return math.floor(v + 0.5) end
	local ok2, v2 = pcall(function() return LP:GetNetworkPing() * 2000 end)
	if ok2 and v2 then return math.floor(v2 + 0.5) end
	return 0
end

local function rich(num, unit)
	return string.format('%s<font size="30" color="#%s">%s</font>', tostring(num), T.sub:ToHex(), unit)
end
local function fmtShort(s)
	if s < 60 then return s .. "s" end
	if s < 3600 then return math.floor(s / 60) .. "m" end
	return string.format("%dh %02dm", math.floor(s / 3600), math.floor((s % 3600) / 60))
end

local busy = false
local function queueReload()
	local q = queue_on_teleport or (syn and syn.queue_on_teleport)
	if q and CONFIG.ScriptURL ~= "" then
		pcall(q, ('loadstring(game:HttpGet("%s"))()'):format(CONFIG.ScriptURL))
	end
end
local function httpGet(url)
	local ok, res = pcall(function() return game:HttpGet(url) end)
	if ok and res then return res end
	local req = (syn and syn.request) or request or http_request or (http and http.request)
	if req then
		local ok2, r = pcall(req, { Url = url, Method = "GET" })
		if ok2 and r and r.Body then return r.Body end
	end
end
local function doRejoin()
	if busy then return end
	busy = true
	toast(L("Rejoining..."))
	queueReload()
	task.spawn(function()
		if #Players:GetPlayers() <= 1 then
			LP:Kick("\nRejoining...")
			task.wait()
			TeleportService:Teleport(game.PlaceId, LP)
		else
			TeleportService:TeleportToPlaceInstance(game.PlaceId, game.JobId, LP)
		end
	end)
	task.delay(8, function() busy = false end)
end
local function doHop()
	if busy then return end
	busy = true
	toast(L("Searching for a server..."))
	task.spawn(function()
		local body = httpGet("https://games.roblox.com/v1/games/" .. tostring(game.PlaceId) .. "/servers/Public?sortOrder=Asc&limit=100")
		local pick
		if body then
			local ok, data = pcall(function() return HttpService:JSONDecode(body) end)
			if ok and data and data.data then
				local c = {}
				for _, s in ipairs(data.data) do
					if s.id ~= game.JobId and s.playing and s.maxPlayers and s.playing < s.maxPlayers then c[#c + 1] = s.id end
				end
				if #c > 0 then pick = c[math.random(#c)] end
			end
		end
		if not pick then
			toast(L("No other server found"))
			busy = false
			return
		end
		queueReload()
		toast(L("Hopping to a new server..."))
		local ok = pcall(function() TeleportService:TeleportToPlaceInstance(game.PlaceId, pick, LP) end)
		if not ok then toast(L("Teleport failed")) end
		task.delay(8, function() busy = false end)
	end)
end
local function openLink(name)
	local url = CONFIG.Links[name]
	if not url or url == "" then toast(LF("No link set for %s", name)) return end
	copyText(url)
	pcall(function() GuiService:OpenBrowserWindow(url) end)
	toast(LF("%s link copied", name))
end

----------------------------------------------------------------------
-- HOME
----------------------------------------------------------------------
----------------------------------------------------------------------
-- 当前游戏检测(支持 = 金点,不支持 = 红点)+ 可复用卡片
----------------------------------------------------------------------
local RED = Color3.fromRGB(235, 72, 72)
local GREEN = Color3.fromRGB(80, 220, 110)
local GameInfo = { name = "Loading...", supported = false }
local gameHooks = {}
local function matchGame(nm)
	local lower = (nm or ""):lower()
	for _, e in ipairs(CONFIG.SupportedGames or {}) do
		if (e.place and e.place == game.PlaceId) or (e.universe and e.universe == game.GameId)
			or (e.match and lower:find(tostring(e.match):lower(), 1, true)) then
			return e
		end
	end
end
local function applyGame(nm)
	local e = matchGame(nm)
	GameInfo.supported = e ~= nil
	GameInfo.name = (e and e.name) or ((nm and nm ~= "") and nm or "Unknown game")
	for _, f in ipairs(gameHooks) do pcall(f) end
end
applyGame(game.Name)
task.spawn(function()
	local ok, info = pcall(function() return MarketplaceService:GetProductInfo(game.PlaceId) end)
	if alive and ok and info and info.Name then applyGame(info.Name) end
end)

local liveRefs = {}

-- 右对齐的"值"文字(不绑定主题色,颜色由代码控制)
local function valueLabel(parent, x, y, size, font, w)
	return mk("TextLabel", {
		BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.fromOffset(x, y),
		Size = UDim2.fromOffset(w or 500, size + 14), Font = font or F.GothamMedium, TextSize = size,
		TextXAlignment = RIGHT, Text = "", TextColor3 = T.text,
	}, parent)
end

local function serverCard(parent, x, y, w)
	local srv = card(parent, x, y, w, 508)
	local r = w - 37
	label(srv, "$lbl_server", 35, 42, 22, "sub", F.GothamMedium)
	for _, yy in ipairs({ 75, 151, 227, 303 }) do div(srv, yy, 35, w - 71) end
	rowHead(srv, 114, "$rejoin", "$rejoin_sub")
	Button(srv, r - 170, 84, 170, 61, "$rejoin_btn", doRejoin, { icon = "refresh" })
	rowHead(srv, 190, "$hop", "$hop_sub")
	Button(srv, r - 147, 160, 147, 61, "$hop_btn", doHop, { icon = "hop" })
	rowHead(srv, 266, "$players_row", "$players_sub")
	local plVal = label(srv, "", r, 266, 28, "text", F.RobotoMono, RIGHT, 300)
	rowHead(srv, 342, "$version")
	local vp = mk("TextButton", { Text = "", AutoButtonColor = false, Position = UDim2.fromOffset(r - 268, 314), Size = UDim2.fromOffset(268, 57), BorderSizePixel = 0 }, srv)
	bind(vp, "BackgroundColor3", "field")
	corner(vp, 18)
	strokeOf(vp, "btnStroke", 2)
	box(vp, 24, 21, 14, 14, "accent", "full")
	local vlabel = label(vp, "", 52, 28, 25, "text", F.RobotoMono, LEFT, 210)
	vp.MouseButton1Click:Connect(function() copyText(CONFIG.Version) toast(LF("Version %s copied", CONFIG.Version)) end)
	local function refresh()
		plVal.Text = string.format("%d / %d", Live.players, Live.max)
		vlabel.Text = CONFIG.Version .. "  ·  " .. L("working")
	end
	refresh()
	liveRefs[#liveRefs + 1] = refresh
	return srv
end

local function communityCard(parent, x, y, w)
	local com = card(parent, x, y, w, 508)
	label(com, "$lbl_community", 36, 42, 22, "sub", F.GothamMedium)
	for _, yy in ipairs({ 75, 151, 227, 303 }) do div(com, yy, 36, w - 71) end
	local items = { { "$discord", "Discord" }, { "$tiktok", "TikTok" }, { "$changelog", "Changelog" }, { "$report", "Report" } }
	for i, it in ipairs(items) do
		local cy = 114 + 76 * (i - 1)
		label(com, it[1], 36, cy, 28, "text", F.GothamMedium)
		Button(com, w - 36 - 162, cy - 30, 162, 61, "$open", function() openLink(it[2]) end, { icon = "open" })
	end
	return com
end

-- 功能状态说明卡片:绿 / 黄 / 红 / 白 各代表什么
function Fx.statusCard(parent, x, y, w)
	local c = card(parent, x, y, w, 508)
	label(c, "$STATUS", 35, 42, 22, "sub", F.GothamMedium)
	local rows = {
		{ GREEN, "Fully working", "Runs perfectly — every feature is stable.", "STABLE" },
		{ Color3.fromRGB(250, 204, 21), "Working, still improving", "Runs fine, some features are still in progress.", "IN PROGRESS" },
		{ RED, "Unstable", "Works sometimes, but features may fail at times.", "UNSTABLE" },
		{ Color3.fromRGB(244, 244, 244), "Not working", "Cannot run — a major problem is blocking it.", "DOWN" },
	}
	for i, r in ipairs(rows) do
		local cy = 75 + 98 * (i - 0.5)
		if i < 4 then div(c, 75 + 98 * i, 35, w - 71) end
		local halo = box(c, 36, cy - 16, 32, 32, nil, "full")
		mk("UIStroke", { Color = r[1], Thickness = 4, Transparency = 0.6, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, halo)
		local dot = box(c, 44, cy - 8, 16, 16, nil, "full")
		dot.BackgroundTransparency = 0
		dot.BackgroundColor3 = r[1]
		label(c, "$" .. r[2], 96, cy - 20, 28, "text", F.GothamBold, LEFT, 640)
		label(c, "$" .. r[3], 96, cy + 21, 22, "sub", F.Gotham, LEFT, 760)
		local tag = mk("TextLabel", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.fromOffset(w - 36, cy), Size = UDim2.fromOffset(220, 36), Font = F.RobotoMono, TextSize = 22, TextXAlignment = RIGHT, TextColor3 = r[1], Text = "" }, c)
		bindText(tag, r[4])
	end
	return c
end

local refreshLive
local function buildHome()
	local p = Pages.home.frame


	-- Live ------------------------------------------------------------
	local live = card(p, 171, 155, 1072, 508)
	label(live, "$lbl_live", 35, 42, 22, "sub", F.GothamMedium)
	label(live, "$updated", 1036, 42, 20, "sub", F.RobotoMono, RIGHT, 400)
	local sx = { 35, 289, 544, 799 }
	local keys = { "$fps", "$ping", "$lbl_players", "$session" }
	local vals = {}
	for i = 1, 4 do
		label(live, keys[i], sx[i], 156, 22, "sub", F.GothamMedium, LEFT, 250)
		local v = label(live, "", sx[i], 210, 64, "text", F.GothamBold, LEFT, 250)
		v.RichText = true
		vals[i] = v
	end
	label(live, "$chart", 35, 322, 22, "sub", F.GothamMedium, LEFT, 600)
	label(live, "$legend", 1036, 322, 20, "sub", F.RobotoMono, RIGHT, 300)

	local CN, CW, CH = 60, 1001, 107
	local chart = mk("Frame", { Position = UDim2.fromOffset(35, 365), Size = UDim2.fromOffset(CW, CH), BackgroundTransparency = 1, ClipsDescendants = true }, live)
	for _, gy in ipairs({ 0, 52, 105 }) do box(chart, 0, gy, CW, 2, "line") end
	local bars, segP, segF = {}, {}, {}
	for i = 1, CN do
		local b = box(chart, 0, 0, 1, 1, "accent")
		b.BackgroundTransparency = 0.9
		bars[i] = b
	end
	for i = 1, CN - 1 do
		local a = box(chart, 0, 0, 10, 4, "sub")
		a.AnchorPoint = Vector2.new(0.5, 0.5)
		a.BackgroundTransparency = 0.5
		segP[i] = a
	end
	for i = 1, CN - 1 do
		local a = box(chart, 0, 0, 10, 5, "accent")
		a.AnchorPoint = Vector2.new(0.5, 0.5)
		segF[i] = a
	end
	local fh, ph = {}, {}
	local seeded = false
	local function place(seg, a, b)
		local mid = (a + b) / 2
		seg.Size = UDim2.fromOffset((b - a).Magnitude + 1.5, seg.Size.Y.Offset)
		seg.Position = UDim2.fromOffset(mid.X, mid.Y)
		seg.Rotation = math.deg(math.atan2(b.Y - a.Y, b.X - a.X))
	end
	local function drawChart()
		local fMax, pMax = 60, 100
		for i = 1, CN do
			fMax = math.max(fMax, fh[i] * 1.1)
			pMax = math.max(pMax, ph[i] * 1.2)
		end
		local fp, pp = {}, {}
		for i = 1, CN do
			local x = (i - 1) * CW / (CN - 1)
			fp[i] = Vector2.new(x, CH - 6 - (fh[i] / fMax) * (CH - 16))
			pp[i] = Vector2.new(x, CH - 6 - (ph[i] / pMax) * (CH * 0.45))
		end
		local bw = CW / (CN - 1) + 1
		for i = 1, CN do
			bars[i].Position = UDim2.fromOffset(fp[i].X - bw / 2, fp[i].Y)
			bars[i].Size = UDim2.fromOffset(bw, math.max(CH - fp[i].Y, 1))
		end
		for i = 1, CN - 1 do
			place(segP[i], pp[i], pp[i + 1])
			place(segF[i], fp[i], fp[i + 1])
		end
	end
	local function pushSample(f, pg)
		if not seeded then
			for i = 1, CN do fh[i] = f ph[i] = pg end
			seeded = true
		else
			table.remove(fh, 1) table.insert(fh, f)
			table.remove(ph, 1) table.insert(ph, pg)
		end
	end
	local function setLast(f, pg)
		if seeded then fh[CN] = f ph[CN] = pg end
	end

	-- Server / Community(可复用卡片)------------------------------------
	serverCard(p, 1270, 155, 759)
	communityCard(p, 171, 690, 759)
	Fx.statusCard(p, 957, 690, 1072)

	-- 刷新 ------------------------------------------------------------
	function refreshLive()
		vals[1].Text = tostring(Live.fps)
		vals[2].Text = rich(Live.ping, "ms")
		vals[3].Text = rich(Live.players, "/" .. tostring(Live.max))
		local s = Live.up
		if s < 60 then vals[4].Text = rich(s, "s")
		elseif s < 3600 then vals[4].Text = rich(math.floor(s / 60), "m")
		else vals[4].Text = string.format('%d<font size="30" color="#%s">h</font> %02d<font size="30" color="#%s">m</font>', math.floor(s / 3600), T.sub:ToHex(), math.floor((s % 3600) / 60), T.sub:ToHex()) end
		for _, f in ipairs(liveRefs) do pcall(f) end
	end
	hooks[#hooks + 1] = refreshLive
	langHooks[#langHooks + 1] = refreshLive

	tickers[#tickers + 1] = function(tick)
		local f, pg = Live.fps, Live.ping
		if tick % 5 == 1 or not seeded then pushSample(f, pg) else setLast(f, pg) end
		drawChart()
	end
end

----------------------------------------------------------------------
-- 其它页面
----------------------------------------------------------------------
local function buildPremium()
	local p = Pages.donate.frame
	local c = card(p, 171, 155, 1015, 508)
	label(c, "$PLAN", 35, 42, 22, "sub")
	label(c, "$free", 35, 118, 64, "accent", F.GothamBold)
	label(c, "$Upgrade to unlock extra features.", 35, 190, 28, "sub", F.Gotham, LEFT, 800)
	div(c, 250, 35, 945)
	label(c, "$License key", 35, 300, 26, "text")
	local fieldBg = box(c, 35, 340, 640, 64, "field", 18)
	strokeOf(fieldBg, "btnStroke", 2)
	local tb = mk("TextBox", { BackgroundTransparency = 1, Position = UDim2.fromOffset(22, 0), Size = UDim2.new(1, -44, 1, 0), Font = F.RobotoMono, TextSize = 26, TextXAlignment = LEFT, ClearTextOnFocus = false, Text = "", PlaceholderText = "XXXX-XXXX-XXXX" }, fieldBg)
	bind(tb, "TextColor3", "text")
	bind(tb, "PlaceholderColor3", "dim")
	Button(c, 700, 340, 245, 64, "$Redeem", function()
		if tb.Text == "" then toast(L("Enter a key first")) else toast(L("Invalid key")) end
	end, { primary = true })
	local c2 = card(p, 1210, 155, 819, 508)
	label(c2, "$PERKS", 35, 42, 22, "sub")
	local perks = { "Priority updates", "Extra zones", "Faster routes", "Premium role" }
	div(c2, 75, 35, 749)
	for i, t in ipairs(perks) do
		Fx.icon("check", c2, 26, "accent").root.Position = UDim2.fromOffset(35, 114 + (i - 1) * 76 - 13)
		label(c2, "$" .. t, 85, 114 + (i - 1) * 76, 28, "text")
		if i < #perks then div(c2, 151 + (i - 1) * 76, 35, 749) end
	end
end

local ZN = { { 11, "Cherry Blossom" }, { 12, "Titan Temple" }, { 13, "Angels & Demons" }, { 14, "Enchanted Forest" }, { 15, "Alien Planet" }, { 16, "Tundra" } }
local function hasZone(id) return table.find(Cfg.steal.zones, id) ~= nil end
local function buildSteal()
	local p = Pages.auto.frame
	Pages.auto.sub = function() return L("tag_auto") end
	local c1 = card(p, 171, 155, 1073, 508)
	label(c1, "$AUTO STEAL", 35, 42, 22, "sub")
	local tag = label(c1, "", 1037, 42, 20, "sub", F.RobotoMono, RIGHT, 500)
	tag.Visible = false -- 参考图这里是空的
	label(c1, "$Steal loop", 35, 103, 58, "text", F.GothamBold, LEFT, 700)
	label(c1, "$Jumps to the egg, grabs it and flies the return lane.", 35, 162, 28, "sub", F.Gotham, LEFT, 900)
	Toggle(c1, 952, 123, 85, 47, Cfg.steal.on, function(v)
		Cfg.steal.on = v saveCfg() pcall(Hooks.Steal.Toggle, v, Cfg.steal)
	end)
	label(c1, "$LAST RETURN", 35, 268, 22, "sub")
	-- 状态芯片:失败=暗灰 + ×,成功=绿色 + ✓(符号全部用画的,Gotham 没有这些字)
	local function chip(x, letter, ok)
		local f = mk("Frame", { Position = UDim2.fromOffset(x, 243), Size = UDim2.fromOffset(77, 50), BorderSizePixel = 0 }, c1)
		corner(f, 14)
		if ok then
			f.BackgroundColor3 = Color3.fromRGB(19, 36, 25)
			mk("UIStroke", { Color = GREEN, Transparency = 0.55, Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, f)
		else
			bind(f, "BackgroundColor3", "card2")
			strokeOf(f, "btnStroke", 2)
		end
		local l = mk("TextLabel", { BackgroundTransparency = 1, Position = UDim2.fromOffset(15, 0), Size = UDim2.fromOffset(26, 50), Font = F.GothamBold, TextSize = 24, Text = letter, TextXAlignment = LEFT }, f)
		local ic
		if ok then
			l.TextColor3 = GREEN
			ic = Fx.icon("check", f, 22, GREEN)
		else
			bind(l, "TextColor3", "sub")
			ic = Fx.icon("cross", f, 20, "dim")
		end
		ic.root.Position = UDim2.fromOffset(45, ok and 14 or 15)
	end
	chip(205, "A", false)
	chip(298, "A", false)
	Fx.icon("arrow", c1, 24, "dim").root.Position = UDim2.fromOffset(388, 256)
	chip(424, "B", true)
	div(c1, 368, 35, 1002)
	local sv = { { "1,284", "EGGS", 35 }, { "94%", "SUCCESS", 201 }, { "07:42", "NEXT STORM", 349 }, { "Tundra", "BEST ZONE", 538 } }
	local storm
	for i, s in ipairs(sv) do
		local v
		if i == 4 then v = label(c1, "$Tundra", s[3], 416, 42, "text", F.RobotoMono, LEFT, 300) else v = label(c1, s[1], s[3], 416, 42, "text", F.RobotoMono, LEFT, 300) end
		label(c1, "$" .. s[2], s[3], 462, 22, "sub", F.GothamMedium, LEFT, 300)
		if i == 3 then storm = v end
	end
	tickers[#tickers + 1] = function(tick)
		local left = (462 - tick) % 600
		storm.Text = string.format("%02d:%02d", math.floor(left / 60), left % 60)
	end

	local zc = card(p, 1270, 155, 759, 508)
	label(zc, "$TELEPORT ZONES", 36, 42, 22, "sub")
	local count = label(zc, "", 723, 42, 22, "sub", F.RobotoMono, RIGHT, 200)
	local function updateTop()
		local n = #Cfg.steal.zones
		count.Text = string.format("%d / 6", n)
		tag.Text = LF("tag_zones", string.upper(L(Cfg.steal.move)), n)
		setBadge("auto", n)
		refreshHeader()
	end
	langHooks[#langHooks + 1] = updateTop
	for i, z in ipairs(ZN) do
		local col, row = (i - 1) % 2, math.floor((i - 1) / 2)
		local cell = mk("TextButton", { Text = "", AutoButtonColor = false, Position = UDim2.fromOffset(36 + col * 352, 76 + row * 139), Size = UDim2.fromOffset(335, 121), BorderSizePixel = 0 }, zc)
		corner(cell, 26)
		local st = mk("UIStroke", { Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, cell)
		local zl = label(cell, "", 24, 31, 22, "sub", F.RobotoMono)
		bindText(zl, "ZONE", function(s) return s .. " " .. z[1] end)
		label(cell, "$" .. z[2], 24, 86, 28, "text", F.GothamMedium, LEFT, 300)
		local dot = box(cell, 294, 24, 14, 14, "accent", "full")
		local function paint(anim)
			local on = hasZone(z[1])
			local ti = anim and 0.25 or 0
			tw(cell, ti, { BackgroundColor3 = on and T.soft or T.card2 })
			tw(st, ti, { Color = on and T.accent or T.stroke })
			tw(dot, ti, { BackgroundTransparency = on and 0 or 1 })
		end
		paint(false)
		hooks[#hooks + 1] = function() paint(true) end
		cell.MouseButton1Click:Connect(function()
			local idx = table.find(Cfg.steal.zones, z[1])
			if idx then table.remove(Cfg.steal.zones, idx) else table.insert(Cfg.steal.zones, z[1]) end
			paint(true)
			updateTop()
			saveCfg()
		end)
	end

	local sf = card(p, 171, 690, 759, 508)
	label(sf, "$SAFETY", 35, 42, 22, "sub")
	for _, y in ipairs({ 75, 151, 227, 303 }) do div(sf, y) end
	local rows = {
		{ "Anti guard", "Stay clear of guard knockback", "antiGuard" }, { "Map guard", "Never teleport outside the map", "mapGuard" },
		{ "Decoy at start spot", nil, "decoy" }, { "Skip toll areas", nil, "skipToll" },
	}
	for i, r in ipairs(rows) do
		local cy = 114 + 76 * (i - 1)
		rowHead(sf, cy, "$" .. r[1], r[2] and ("$" .. r[2]) or nil)
		Toggle(sf, 658, cy - 20, 66, 40, Cfg.steal[r[3]], function(v) Cfg.steal[r[3]] = v saveCfg() end)
	end

	local rt = card(p, 955, 690, 1074, 508)
	label(rt, "$ROUTE", 35, 42, 22, "sub")
	for _, y in ipairs({ 75, 151, 227, 303 }) do div(rt, y, 35, 1003) end
	rowHead(rt, 114, "$Move to egg")
	Segmented(rt, 652, 88, 386, 53, { "Instant", "Walk", "Teleport" }, Cfg.steal.move, function(v) return L(v) end, function(v)
		Cfg.steal.move = v updateTop() saveCfg()
	end)
	rowHead(rt, 190, "$Delivery method")
	Dropdown(rt, 745, 163, 293, 53, { "Fast tween", "Smooth tween", "Instant", "Fly" }, Cfg.steal.delivery, function(v) return L(v) end, function(v)
		Cfg.steal.delivery = v saveCfg()
	end)
	rowHead(rt, 266, "$Retry delay")
	local rv = label(rt, string.format("%.2fs", Cfg.steal.retry), 1038, 266, 26, "text", F.RobotoMono, RIGHT, 200)
	Slider(rt, 546, 266, 396, 0, 0.25, Cfg.steal.retry, function(v)
		Cfg.steal.retry = v rv.Text = string.format("%.2fs", v)
	end)
	local running = false
	local startLbl, setStartIcon
	local _, sl, si = Button(rt, 885, 412, 153, 62, "", function()
		running = not running
		setStartIcon(running and "stop" or "play")
		startLbl.Text = L(running and "stop_btn" or "start_btn")
		if running then pcall(Hooks.Steal.Start, Cfg.steal) toast(L("Steal started")) else pcall(Hooks.Steal.Stop) toast(L("Steal stopped")) end
	end, { primary = true, icon = { "play", "stop" } })
	startLbl, setStartIcon = sl, si
	startLbl.Text = L("start_btn")
	langHooks[#langHooks + 1] = function() startLbl.Text = L(running and "stop_btn" or "start_btn") end
	Button(rt, 739, 412, 126, 62, "$Reset", function()
		Cfg.steal.retry = 0.15 rv.Text = "0.15s" toast(L("Delay reset to 0.15s")) saveCfg()
	end)
	updateTop()
end

local function buildGeneric(id, def)
	local p = Pages[id].frame
	local function mkCard(x, w, data)
		local c = card(p, x, 155, w, 508)
		label(c, "$" .. data[1], 35, 42, 22, "sub")
		div(c, 75, 35, w - 70)
		for i, r in ipairs(data[2]) do
			local cy = 114 + 76 * (i - 1)
			rowHead(c, cy, "$" .. r[1], "$" .. r[2])
			Toggle(c, w - 35 - 66, cy - 20, 66, 40, r[3], function() end)
			if i < #data[2] then div(c, 151 + 76 * (i - 1), 35, w - 70) end
		end
	end
	mkCard(171, 1015, def.a)
	mkCard(1210, 819, def.b)
end

local GENERIC = {
	farm = {
		a = { "AUTO FARM", { { "Auto collect", "Pick up drops nearby", false }, { "Auto hatch", "Hatch eggs when ready", false }, { "Auto sell", "Sell when inventory is full", false }, { "Anti AFK", "Stay connected while idle", true } } },
		b = { "FARM LIMITS", { { "Safe mode", "Cap the speed", true }, { "Auto stop", "Stop on low health", true } } } },
	visuals = {
		a = { "WORLD", { { "Fullbright", "Remove darkness", false }, { "No fog", "Clear distance fog", false }, { "FOV boost", "Wider field of view", false } } },
		b = { "HUD", { { "FPS counter", "Show FPS on screen", false }, { "Ping counter", "Show ping on screen", false } } } },
	event = {
		a = { "EVENTS", { { "Event alerts", "Notify when an event starts", true }, { "Auto join", "Join events automatically", false }, { "Event timer", "Show the next event countdown", true } } },
		b = { "REWARDS", { { "Auto claim", "Claim rewards when ready", false }, { "Sound alert", "Play a sound on new event", true } } } },
}

local function buildPlayers()
	local p = Pages.player.frame
	Pages.player.sub = function() return LF("sub_players", #Players:GetPlayers()) end
	local c = card(p, 171, 155, 1858, 1043)
	label(c, "$PLAYERS IN SERVER", 35, 42, 22, "sub")
	local cnt = label(c, "", 1823, 42, 22, "accent", F.RobotoMono, RIGHT, 300)
	div(c, 75, 35, 1788)
	local sf = mk("ScrollingFrame", { BackgroundTransparency = 1, BorderSizePixel = 0, Position = UDim2.fromOffset(35, 92), Size = UDim2.fromOffset(1788, 920), CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollBarThickness = 8, ScrollBarImageColor3 = T.dim }, c)
	mk("UIListLayout", { Padding = UDim.new(0, 10), SortOrder = Enum.SortOrder.LayoutOrder }, sf)
	local rows = {}
	local function rebuild()
		for _, r in ipairs(rows) do r:Destroy() end
		rows = {}
		local list = Players:GetPlayers()
		cnt.Text = string.format("%d / %d", #list, Players.MaxPlayers)
		setBadge("player", #list)
		for i, pl in ipairs(list) do
			local r = mk("Frame", { Size = UDim2.fromOffset(1770, 84), BorderSizePixel = 0, LayoutOrder = i }, sf)
			bind(r, "BackgroundColor3", "card2")
			corner(r, 22)
			label(r, pl.DisplayName, 28, 28, 28, "text", F.GothamBold, LEFT, 900)
			label(r, "@" .. pl.Name .. "  ·  " .. tostring(pl.UserId), 28, 58, 22, "sub", F.Gotham, LEFT, 900)
			Button(r, 1590, 12, 160, 60, "$Copy", function() copyText(pl.Name) toast(LF("Copied %s", pl.Name)) end)
			rows[#rows + 1] = r
		end
		refreshHeader()
	end
	rebuild()
	connect(Players.PlayerAdded, function() task.defer(rebuild) end)
	connect(Players.PlayerRemoving, function() task.defer(rebuild) end)
end

local function buildActivity()
	local p = Pages.activity.frame
	local c = card(p, 171, 155, 1858, 1043)
	label(c, "$SESSION LOG", 35, 42, 22, "sub")
	local cnt = label(c, "", 1823, 42, 22, "accent", F.RobotoMono, RIGHT, 300)
	div(c, 75, 35, 1788)
	local sf = mk("ScrollingFrame", { BackgroundTransparency = 1, BorderSizePixel = 0, Position = UDim2.fromOffset(35, 92), Size = UDim2.fromOffset(1788, 920), CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollBarThickness = 8, ScrollBarImageColor3 = T.dim }, c)
	mk("UIListLayout", { Padding = UDim.new(0, 10), SortOrder = Enum.SortOrder.LayoutOrder }, sf)
	local rows = {}
	actRender = function()
		for _, r in ipairs(rows) do r:Destroy() end
		rows = {}
		cnt.Text = tostring(#actLog)
		for i = #actLog, 1, -1 do
			local e = actLog[i]
			local r = mk("Frame", { Size = UDim2.fromOffset(1770, 76), BorderSizePixel = 0, LayoutOrder = #actLog - i }, sf)
			bind(r, "BackgroundColor3", "card2")
			corner(r, 22)
			label(r, e.t, 28, 38, 26, "accent", F.RobotoMono, LEFT, 220)
			label(r, e.msg, 270, 38, 28, "text", F.GothamMedium, LEFT, 1400)
			rows[#rows + 1] = r
		end
	end
	actRender()
end

local function buildWindows()
	local p = Pages.windows.frame
	local c = card(p, 171, 155, 1015, 508)
	label(c, "$INTERFACE", 35, 42, 22, "sub")
	for _, y in ipairs({ 75, 151, 227, 303 }) do div(c, y, 35, 945) end
	rowHead(c, 114, "$Glow effect", "$Gold light around the window")
	Toggle(c, 879, 94, 66, 40, Cfg.glow, function(v)
		Cfg.glow = v saveCfg()
		Fx.setGlow(v)
	end)
	rowHead(c, 190, "$Notifications", "$Small pop-ups at the bottom")
	Toggle(c, 879, 170, 66, 40, Cfg.notify, function(v) Cfg.notify = v saveCfg() end)
	rowHead(c, 266, "$UI scale")
	local sv = label(c, string.format("%d%%", Cfg.uiScale * 100), 945, 266, 26, "text", F.RobotoMono, RIGHT, 140)
	Slider(c, 440, 266, 340, 0.6, 1.4, Cfg.uiScale, function(v)
		Cfg.uiScale = v sv.Text = string.format("%d%%", v * 100) applyScale()
	end)
	rowHead(c, 342, "$FPS HUD", "$Floating FPS and ping readout")
	Toggle(c, 879, 322, 66, 40, Cfg.hud ~= false, function(v)
		Cfg.hud = v saveCfg()
		if Fx.hud then Fx.hud.frame.Visible = v end
	end)

	local k = card(p, 1210, 155, 819, 508)
	label(k, "$WINDOW", 35, 42, 22, "sub")
	for _, y in ipairs({ 75, 151, 227 }) do div(k, y, 35, 749) end
	rowHead(k, 114, "$Collapse window", "$Shrink to the title bar")
	Button(k, 784 - 190, 84, 190, 61, "$Collapse", function() setCollapsed(true) end)
	rowHead(k, 190, "$Window position")
	Button(k, 784 - 165, 160, 165, 61, "$Reset", function() Holder.Position = UDim2.fromScale(0.5, 0.5) toast(L("Position reset")) end)
	rowHead(k, 266, "$Close window", "$Hide the UI (Ctrl to open)")
	Button(k, 784 - 165, 236, 165, 61, "$Hide", function() setVisible(false) end)
end

local function buildServer()
	local p = Pages.server.frame
	serverCard(p, 171, 155, 1073)
	local c = card(p, 1270, 155, 759, 508)
	label(c, "$NETWORK", 36, 42, 22, "sub")
	for _, y in ipairs({ 75, 151, 227 }) do div(c, y, 36, 688) end
	local keys = { "$fps", "$ping", "$session" }
	local vals = {}
	for i = 1, 3 do
		local cy = 114 + 76 * (i - 1)
		label(c, keys[i], 36, cy, 28, "text")
		vals[i] = label(c, "", 723, cy, 28, "text", F.RobotoMono, RIGHT, 300)
	end
	local function refresh()
		vals[1].Text = string.format("%d fps", Live.fps)
		vals[2].Text = string.format("%d ms", Live.ping)
		vals[3].Text = fmtShort(Live.up)
	end
	refresh()
	liveRefs[#liveRefs + 1] = refresh
end

local function buildConfig()
	local p = Pages.config.frame
	local c = card(p, 171, 155, 1015, 508)
	label(c, "$CONFIG", 35, 42, 22, "sub")
	for _, y in ipairs({ 75, 151, 227 }) do div(c, y, 35, 945) end
	rowHead(c, 114, "$Save config", "$Write settings to file")
	Button(c, 945 - 170, 84, 170, 61, "$Save", function() saveCfg() toast(L("Config saved")) end, { primary = true })
	rowHead(c, 190, "$Copy config", "$Copy settings as JSON")
	Button(c, 945 - 170, 160, 170, 61, "$Copy", function()
		local ok, js = pcall(function() return HttpService:JSONEncode(Cfg) end)
		if ok then copyText(js) toast(L("Config copied")) end
	end)
	rowHead(c, 266, "$Reset config", "$Delete the saved file")
	Button(c, 945 - 170, 236, 170, 61, "$Reset", function()
		local done = false
		pcall(function()
			if isfile and delfile and isfile(SAVE) then delfile(SAVE) done = true end
		end)
		toast(L(done and "Config reset" or "Nothing to reset"))
	end)

	local k = card(p, 1210, 155, 819, 508)
	label(k, "$CURRENT", 35, 42, 22, "sub")
	for _, y in ipairs({ 75, 151, 227, 303 }) do div(k, y, 35, 749) end
	local keys = { "$File", "$theme", "$language", "$UI scale" }
	local vals = {}
	for i = 1, 4 do
		local cy = 114 + 76 * (i - 1)
		label(k, keys[i], 35, cy, 28, "text")
		vals[i] = label(k, "", 784, cy, 26, "sub", F.RobotoMono, RIGHT, 460)
	end
	local function refresh()
		vals[1].Text = SAVE
		vals[2].Text = L("th_" .. Cfg.theme)
		vals[3].Text = Cfg.lang
		vals[4].Text = string.format("%d%%", math.floor((Cfg.uiScale or 1) * 100 + 0.5))
	end
	refresh()
	hooks[#hooks + 1] = refresh
	langHooks[#langHooks + 1] = refresh
	tickers[#tickers + 1] = function() refresh() end
end

local function buildSettings()
	local p = Pages.settings.frame
	local c = card(p, 171, 155, 1015, 508)
	label(c, "$SCRIPT", 35, 42, 22, "sub")
	for _, y in ipairs({ 75, 151, 227 }) do div(c, y, 35, 945) end
	local exec = "Unknown"
	pcall(function() if identifyexecutor then exec = tostring((identifyexecutor())) end end)
	local jobId = (game.JobId ~= "" and game.JobId:sub(1, 8)) or "Studio"
	local rowsInfo = { { "$Place ID", tostring(game.PlaceId) }, { "$Job ID", jobId }, { "$Executor", exec } }
	for i, r in ipairs(rowsInfo) do
		local cy = 114 + 76 * (i - 1)
		label(c, r[1], 35, cy, 28, "text")
		label(c, r[2], 945, cy, 26, "sub", F.RobotoMono, RIGHT, 500)
	end
	Button(c, 35, 412, 910, 62, "$Unload script", function() setVisible(false) task.delay(0.3, unload) end)

	local k = card(p, 1210, 155, 819, 508)
	label(k, "$KEYBINDS", 35, 42, 22, "sub")
	for _, y in ipairs({ 75, 151, 227 }) do div(k, y, 35, 749) end
	local binds = { { "Toggle UI", "Ctrl" }, { "Focus search", "/" }, { "Move window", "Drag top bar" } }
	for i, b in ipairs(binds) do
		local cy = 114 + 76 * (i - 1)
		label(k, "$" .. b[1], 35, cy, 28, "text")
		label(k, i == 3 and ("$" .. b[2]) or b[2], 784, cy, 26, "sub", F.RobotoMono, RIGHT, 400)
	end

	local pf = card(p, 171, 690, 1015, 270)
	label(pf, "$PREFERENCES", 35, 42, 22, "sub")
	for _, y in ipairs({ 75, 151, 227 }) do div(pf, y, 35, 945) end
	rowHead(pf, 114, "$language")
	Dropdown(pf, 740, 86, 240, 56, LANGS, Cfg.lang, function(v) return v end, function(v) applyLang(v) end)
	rowHead(pf, 190, "$theme")
	Dropdown(pf, 740, 162, 240, 56, THEME_LIST, Cfg.theme, function(v) return L("th_" .. v) end, function(v) applyTheme(v) end)
end

local function buildOfficial()
	local p = Pages.official.frame
	communityCard(p, 171, 155, 1015)
	local c = card(p, 1210, 155, 819, 508)
	label(c, "$ABOUT", 35, 42, 22, "sub")
	for _, y in ipairs({ 75, 151, 227 }) do div(c, y, 35, 749) end
	rowHead(c, 114, "$version")
	label(c, CONFIG.Version, 784, 114, 28, "text", F.RobotoMono, RIGHT, 400)
	rowHead(c, 190, "$Built for")
	local gv = valueLabel(c, 784, 190, 28, F.GothamMedium, 500)
	rowHead(c, 266, "$Status")
	local sv = valueLabel(c, 784, 266, 28, F.GothamMedium, 500)
	local function refresh()
		gv.Text = GameInfo.name
		gv.TextColor3 = T.text
		sv.Text = L(GameInfo.supported and "Supported" or "Not supported")
		sv.TextColor3 = GameInfo.supported and T.accent or RED
	end
	refresh()
	gameHooks[#gameHooks + 1] = refresh
	langHooks[#langHooks + 1] = refresh
	hooks[#hooks + 1] = refresh
end

-- 主代码块最多只能有 200 个 local:后半部分放进函数里,单独计算
local function buildShell()
----------------------------------------------------------------------
-- 标题栏(整条):Logo + Velora-Hub | V1.0 - 最新版本 + 状态胶囊 + 按钮
----------------------------------------------------------------------
local DragZone = mk("TextButton", { Text = "", AutoButtonColor = false, Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 }, Header)

do -- 放进 do 块,省局部变量名额
	local logoBox = box(Header, 34, 27, 64, 64, nil, 16)
	local logoImg = mk("ImageLabel", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1), Image = CONFIG.Logo, ScaleType = Enum.ScaleType.Fit }, logoBox)
	corner(logoImg, 16)
	strokeOf(logoBox, "stroke", 2)
	local logoBtn = mk("TextButton", { Text = "", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1) }, logoBox)
	local logoScale = mk("UIScale", {}, logoBox)
	logoBtn.MouseEnter:Connect(function() tw(logoScale, 0.15, { Scale = 1.03 }) end)
	logoBtn.MouseLeave:Connect(function() tw(logoScale, 0.15, { Scale = 1 }) end)
	logoBtn.MouseButton1Down:Connect(function() tw(logoScale, 0.08, { Scale = 0.96 }) end)
	logoBtn.MouseButton1Click:Connect(function()
		tw(logoScale, 0.15, { Scale = 1 })
		switchPage("home")
	end)
end

-- 左上品牌区:Logo + Velora Hub + 当前游戏(金点 = 支持 / 红点 = 不支持)
box(Header, SW - 2, 0, 2, HDR, "line")
label(Header, "Velora Hub", 122, 40, 34, "text", F.GothamBold, LEFT, 210)
local gameRow = mk("Frame", { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromOffset(122, 82), Size = UDim2.fromOffset(210, 30), BackgroundTransparency = 1 }, Header)
mk("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, 10), SortOrder = Enum.SortOrder.LayoutOrder }, gameRow)
local gameL = mk("TextLabel", { BackgroundTransparency = 1, AutomaticSize = Enum.AutomaticSize.XY, Size = UDim2.fromOffset(0, 0), Font = F.GothamMedium, TextSize = 22, Text = "", TextColor3 = T.sub, LayoutOrder = 1 }, gameRow)
local gameDot = mk("Frame", { Size = UDim2.fromOffset(14, 14), BorderSizePixel = 0, BackgroundColor3 = RED, LayoutOrder = 2 }, gameRow)
corner(gameDot, "full")
local function paintGame()
	local nm = GameInfo.name
	local n = utf8.len(nm)
	if n and n > 16 then nm = nm:sub(1, utf8.offset(nm, 16) - 1) .. "…" end
	gameL.Text = nm
	gameL.TextColor3 = GameInfo.supported and T.accent or T.sub
	gameDot.BackgroundColor3 = GameInfo.supported and T.accent or RED
end
paintGame()
gameHooks[#gameHooks + 1] = paintGame
hooks[#hooks + 1] = paintGame

-- 页面标题(顶部):选哪页显示哪页 → "Steal | 副标题"
local TX = SW + 44
local titleBox = mk("Frame", { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromOffset(TX, 59), Size = UDim2.fromOffset(740, 60), BackgroundTransparency = 1 }, Header)
mk("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, 22), SortOrder = Enum.SortOrder.LayoutOrder }, titleBox)
local titleL = mk("TextLabel", { BackgroundTransparency = 1, AutomaticSize = Enum.AutomaticSize.XY, Size = UDim2.fromOffset(0, 0), Font = F.Black, TextSize = 40, Text = "", LayoutOrder = 1 }, titleBox)
bind(titleL, "TextColor3", "text")
local sepB = box(titleBox, 0, 0, 3, 30, "line")
sepB.LayoutOrder = 2
local subL = mk("TextLabel", { BackgroundTransparency = 1, AutomaticSize = Enum.AutomaticSize.XY, Size = UDim2.fromOffset(0, 0), Font = F.GothamMedium, TextSize = 27, Text = "", LayoutOrder = 3 }, titleBox)
bind(subL, "TextColor3", "sub")

-- 右侧区域(与原截图同样的相对坐标)
local HR = mk("Frame", { Position = UDim2.fromOffset(SW, 0), Size = UDim2.fromOffset(W - SW, HDR), BackgroundTransparency = 1 }, Header)
local PillBox = mk("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 }, HR)

local function pill(x, w)
	local f = mk("TextButton", { Text = "", AutoButtonColor = false, Position = UDim2.fromOffset(x, 31), Size = UDim2.fromOffset(w, 57), BorderSizePixel = 0 }, PillBox)
	bind(f, "BackgroundColor3", "card")
	corner(f, 18)
	strokeOf(f, "stroke", 2)
	return f
end

-- 健康颜色:FPS 越高越绿,Ping 越低越绿
local WARN = Color3.fromRGB(250, 204, 21)
function Fx.fpsCol(f) return f >= 55 and GREEN or (f >= 30 and WARN or RED) end
function Fx.pingCol(p) return p <= 80 and GREEN or (p <= 160 and WARN or RED) end

-- FPS / ms 读数: [图标] 60 FPS | 42 ms —— 数字按状态变色,单位暗一点,中间一条细竖线
-- o.big / o.small:字号;o.icon:图标像素(0 = 不要);o.real:true 时不放大字号(悬浮窗用真实像素)
function Fx.statRow(parent, o)
	local row = mk("Frame", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1) }, parent)
	mk("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = o.align or Enum.HorizontalAlignment.Center,
		VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, math.floor(o.small * 0.5)), SortOrder = Enum.SortOrder.LayoutOrder,
	}, row)
	local R = {}
	local order = 0
	local function nxt() order += 1 return order end
	if (o.icon or 0) > 0 then
		R.icon = Fx.icon("activity", row, o.icon, GREEN)
		R.icon.root.LayoutOrder = nxt()
	end
	local function txt(size, font, color, unit)
		local l = mk("TextLabel", {
			BackgroundTransparency = 1, AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, o.big + 10),
			Font = font, TextSize = size, Text = "", TextColor3 = color, LayoutOrder = nxt(),
		}, row)
		if o.real then l.TextSize = size end
		if unit then
			l.TextYAlignment = Enum.TextYAlignment.Bottom
			mk("UIPadding", { PaddingBottom = UDim.new(0, math.floor(o.big * 0.12)) }, l)
		end
		return l
	end
	R.fpsN = txt(o.big, F.GothamBold, T.dim)
	R.fpsU = txt(o.small, F.GothamMedium, T.dim, true)
	R.fpsU.Text = "FPS"
	local sep = mk("Frame", { BackgroundColor3 = T.dim, BackgroundTransparency = 0.5, BorderSizePixel = 0, Size = UDim2.fromOffset(2, math.floor(o.big * 0.75)), LayoutOrder = nxt() }, row)
	corner(sep, "full")
	R.pingN = txt(o.big, F.GothamBold, T.dim)
	R.pingU = txt(o.small, F.GothamMedium, T.dim, true)
	R.pingU.Text = "ms"
	R.fpsN.Text, R.pingN.Text = "--", "--"
	function R.set(f, p)
		local fc, pc = Fx.fpsCol(f), Fx.pingCol(p)
		R.fpsN.Text = tostring(f)
		R.fpsN.TextColor3 = fc
		R.pingN.Text = tostring(p)
		R.pingN.TextColor3 = pc
		if R.icon then R.icon.paint(fc, 0.3) end
	end
	return R
end

-- Running:一启动就计时,不可暂停
local runPill = pill(786, 320)
local runDot = box(runPill, 21, 20, 16, 16, "accent", "full")
label(runPill, "$running", 50, 28, 26, "text", F.GothamMedium, LEFT, 150)
local runTime = label(runPill, "00:00:00", 296, 28, 26, "sub", F.RobotoMono, RIGHT, 150)

-- fps | ms
local fpsPill = pill(1120, 300)
local fpsRow = Fx.statRow(fpsPill, { big = 26, small = 17, icon = 30 })

-- Search
local sPill = pill(1442, 299)
do -- 放进 do 块,省下局部变量名额(Luau 上限 200)
	local circ = mk("Frame", { Position = UDim2.fromOffset(24, 18), Size = UDim2.fromOffset(18, 18), BackgroundTransparency = 1 }, sPill)
	corner(circ, "full")
	strokeOf(circ, "sub", 3)
	local handle = box(sPill, 40, 38, 10, 3, "sub", 2)
	handle.Rotation = 45
end
local sbox = mk("TextBox", { BackgroundTransparency = 1, Position = UDim2.fromOffset(62, 0), Size = UDim2.fromOffset(170, 57), Font = F.GothamMedium, TextSize = 26, TextXAlignment = LEFT, ClearTextOnFocus = false, Text = "", PlaceholderText = "" }, sPill)
bind(sbox, "TextColor3", "text")
bind(sbox, "PlaceholderColor3", "sub")
bindText(sbox, "search", nil, "PlaceholderText")
do -- 放进 do 块,省下局部变量名额(Luau 上限 200)
	local keycap = box(sPill, 186, 14, 34, 29, "field", 8)
	strokeOf(keycap, "btnStroke", 2)
	label(keycap, "/", 17, 14, 20, "sub", F.RobotoMono, CENTER, 34)
end
local PAGE_KW = {
	home = "home status legend community discord tiktok changelog bug ping fps 主页 状态 说明 社区",
	activity = "activity log feed history 动态 记录",
	auto = "auto steal egg zone teleport route safety 自动 偷取 传送 区域 安全 路线",
	farm = "farm collect hatch sell afk 农场 收集 孵化 出售",
	player = "player players list 玩家",
	visuals = "visuals esp fullbright fog fov 视觉",
	event = "event events reward 活动 奖励",
	windows = "ui windows interface glow scale notification keybind 界面 窗口 缩放 快捷键",
	server = "server rejoin hop network fps ping 服务器 重连 换服 网络",
	config = "config save copy reset json 配置 保存 重置",
	settings = "settings script place job executor unload language theme preferences 设置 卸载 语言 主题 偏好",
	official = "official discord tiktok changelog report version 官方 社区 反馈",
	donate = "donate premium vip key plan perks 捐赠 会员 密钥",
}
local function doSearch(q)
	q = q:lower():gsub("^%s+", ""):gsub("%s+$", "")
	if q == "" then return end
	for _, id in ipairs(PAGE_LIST) do
		local hay = (L("nav_" .. id) .. " " .. id .. " " .. PAGE_KW[id]):lower()
		if hay:find(q, 1, true) then
			if collapsed then setCollapsed(false) end
			switchPage(id)
			return
		end
	end
	toast(LF("No results for \"%s\"", q))
end
sbox.FocusLost:Connect(function(enter)
	if enter then doSearch(sbox.Text) end
	sbox.Text = ""
end)

-- 收缩 / 关闭按钮
local minBtn = mk("TextButton", { Text = "", AutoButtonColor = false, BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(1793, 58), Size = UDim2.fromOffset(60, 60) }, HR)
local minLine = box(minBtn, 30, 30, 26, 3, "sub", 2)
minLine.AnchorPoint = Vector2.new(0.5, 0.5)
local minSq = mk("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(30, 30), Size = UDim2.fromOffset(22, 22), BackgroundTransparency = 1, Visible = false }, minBtn)
corner(minSq, 5)
local minSqStroke = strokeOf(minSq, "sub", 3)
minBtn.MouseEnter:Connect(function()
	tw(minLine, 0.15, { BackgroundColor3 = T.accent })
	tw(minSqStroke, 0.15, { Color = T.accent })
end)
minBtn.MouseLeave:Connect(function()
	tw(minLine, 0.15, { BackgroundColor3 = T.sub })
	tw(minSqStroke, 0.15, { Color = T.sub })
end)

local closeBtn = mk("TextButton", { Text = "", AutoButtonColor = false, BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(1873, 58), Size = UDim2.fromOffset(60, 60) }, HR)
local xParts = {}
for _, r in ipairs({ 45, -45 }) do
	local l = box(closeBtn, 30, 30, 28, 3, "sub", 2)
	l.AnchorPoint = Vector2.new(0.5, 0.5)
	l.Rotation = r
	xParts[#xParts + 1] = l
end
closeBtn.MouseEnter:Connect(function() for _, l in ipairs(xParts) do tw(l, 0.15, { BackgroundColor3 = T.accent }) end end)
closeBtn.MouseLeave:Connect(function() for _, l in ipairs(xParts) do tw(l, 0.15, { BackgroundColor3 = T.sub }) end end)

-- 关闭确认框(金色 + 黑色,跟随当前主题)
do
	local shade = mk("TextButton", { Text = "", AutoButtonColor = false, Modal = true, Visible = false, BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0.45, BorderSizePixel = 0, Size = UDim2.fromScale(1, 1), ZIndex = 50 }, gui)
	local dlg = mk("Frame", { Active = true, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(860, 500), BorderSizePixel = 0 }, shade)
	bind(dlg, "BackgroundColor3", "bg")
	corner(dlg, 42)
	strokeOf(dlg, "accent", 4)
	local ds = mk("UIScale", {}, dlg)
	local icon = box(dlg, 388, 40, 84, 84, "accent", 22)
	label(icon, "!", 42, 42, 56, "onAccent", F.GothamBold, CENTER, 84)
	label(dlg, "$close_title", 430, 170, 40, "accent", F.GothamBold, CENTER, 780)
	local msg = label(dlg, "$close_msg", 430, 260, 28, "sub", F.GothamMedium, CENTER, 780)
	msg.Size = UDim2.fromOffset(780, 120)
	msg.TextWrapped = true

	local function dismiss()
		UIState.asking = false
		shade.Visible = false
	end
	Button(dlg, 50, 375, 365, 80, "$close_cancel", dismiss, { size = 30 })
	Button(dlg, 445, 375, 365, 80, "$close_ok", function()
		dismiss()
		UIState.hidden = true
		setVisible(false)
		-- 只隐藏,不卸载:循环和功能照常运行
		task.delay(0.3, function() if UIState.hidden then gui.Enabled = false end end)
	end, { primary = true, size = 30 })

	function UIState.show()
		UIState.hidden = false
		gui.Enabled = true
		setVisible(true)
	end

	closeBtn.MouseButton1Click:Connect(function()
		if UIState.asking or UIState.hidden then return end
		UIState.asking = true
		closePopup()
		local vp = Camera.ViewportSize
		local s = math.min(math.max(curScale, 0.5), vp.X * 0.9 / 860, vp.Y * 0.85 / 500)
		ds.Scale = s * 0.9
		shade.Visible = true
		tw(ds, 0.25, { Scale = s }, Enum.EasingStyle.Back)
	end)
end

function setCollapsed(v)
	if v == collapsed then return end
	collapsed = v
	closePopup()
	local h = v and HDR or H
	local ti = 0.42
	tw(Win, ti, { Size = UDim2.fromOffset(W, h) })
	tw(Border, ti, { Size = UDim2.fromOffset(W, h) })
	PillBox.Visible = not v
	minLine.Visible = not v
	minSq.Visible = v
end
minBtn.MouseButton1Click:Connect(function() setCollapsed(not collapsed) end)

-- 拖动标题栏移动窗口(金色虚框先走,松手后窗口再滑过去);收缩状态下单击标题栏空白处展开
do
	-- 拖动标题栏:出现一个金色的框跟着手指走,真正的窗口原地不动;
	-- 松手之后窗口才平滑地滑到框停下的位置
	local ghost = mk("Frame", { BackgroundTransparency = 0.94, Visible = false, ZIndex = 50, BorderSizePixel = 0 }, gui)
	bind(ghost, "BackgroundColor3", "accent")
	local gCorner = mk("UICorner", {}, ghost)
	local gStroke = mk("UIStroke", { Thickness = 2, Transparency = 0.35, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, ghost)
	bind(gStroke, "Color", "accent")
	for _, a in ipairs({ Vector2.new(0, 0), Vector2.new(1, 0), Vector2.new(0, 1), Vector2.new(1, 1) }) do
		for _, size in ipairs({ UDim2.fromOffset(56, 5), UDim2.fromOffset(5, 56) }) do
			local b = mk("Frame", { AnchorPoint = a, Position = UDim2.fromScale(a.X, a.Y), Size = size, BorderSizePixel = 0 }, ghost)
			bind(b, "BackgroundColor3", "accent")
			corner(b, 2)
		end
	end

	local origin, size, gx, gy = Vector2.new(0, 0), Vector2.new(0, 0), 0, 0
	dragger(DragZone, nil, function()
		closePopup()
		origin = Holder.AbsolutePosition
		size = Vector2.new(Holder.AbsoluteSize.X, collapsed and HDR * curScale or Holder.AbsoluteSize.Y)
		gx, gy = origin.X, origin.Y
		ghost.Size = UDim2.fromOffset(size.X, size.Y)
		ghost.Position = UDim2.fromOffset(gx, gy)
		gCorner.CornerRadius = UDim.new(0, Fx.RAD * curScale)
		ghost.Visible = true
	end, function(moved)
		if moved then
			ghost.Visible = false
			local P = Holder.Position
			tw(Holder, 0.32, { Position = UDim2.new(P.X.Scale, P.X.Offset + (gx - origin.X), P.Y.Scale, P.Y.Offset + (gy - origin.Y)) })
		elseif collapsed then
			setCollapsed(false)
		end
	end, function(d)
		local vp = gui.AbsoluteSize
		gx = math.clamp(origin.X + d.X, 120 - size.X, vp.X - 120) -- 框不会被拖出屏幕外
		gy = math.clamp(origin.Y + d.Y, 0, vp.Y - 70)
		ghost.Position = UDim2.fromOffset(gx, gy)
	end)
end

local current
function refreshHeader()
	local pg = current and Pages[current]
	if not pg then return end
	titleL.Text = L(pg.navKey)
	subL.Text = pg.sub()
end
langHooks[#langHooks + 1] = refreshHeader

----------------------------------------------------------------------
-- 左侧导航:4 组(Home/Activity | Main | Tools | Misc)+ 底部头像 + Free
----------------------------------------------------------------------
local ROW_H, ROW_P = 58, 64
-- 侧边栏图标:白色矢量图标,见 Fx.icon
local NAV_GROUPS = {
	{ "home", "activity" },
	{ label = "sec_main", "auto", "farm", "player", "visuals", "event" },
	{ label = "sec_tools", "windows", "server", "config" },
	{ label = "sec_misc", "settings", "official", "donate" },
}
local rowTop = {}
local sideY = 16
for gi, g in ipairs(NAV_GROUPS) do
	if gi > 1 then
		sideY += 8
		box(Side, 24, sideY, SW - 48, 2, "line")
		sideY += 12
	end
	if g.label then
		label(Side, "$" .. g.label, 44, sideY + 16, 20, "dim", F.GothamMedium, LEFT, 250)
		sideY += 36
	end
	for _, id in ipairs(g) do
		rowTop[id] = sideY
		sideY += ROW_P
	end
end
local userLineY = sideY + 8
box(Side, 24, userLineY, SW - 48, 2, "line")

local selector = box(Side, 24, rowTop.home, 292, ROW_H, "soft", 18)
local selStroke = strokeOf(selector, "accent", 2)
selStroke.Transparency = 0.55
local bar = box(Side, 6, rowTop.home + 14, 7, 30, "accent", 4)

local navItems = {}
local function paintNav()
	for _, n in ipairs(navItems) do
		local on = (n.id == current)
		if n.on ~= on then
			n.on = on
			local c = on and T.text or T.ico
			if n.ic then n.ic.paint(c, 0.2) else tw(n.img, 0.2, { ImageColor3 = c }) end
		end
		tw(n.text, 0.2, { TextColor3 = on and T.text or T.sub })
		n.text.Font = on and F.GothamBold or F.GothamMedium
		if n.badge then
			tw(n.badge, 0.2, { TextColor3 = on and T.sub or T.dim })
		end
	end
end
hooks[#hooks + 1] = paintNav

for _, g in ipairs(NAV_GROUPS) do
	for _, id in ipairs(g) do
		local b = mk("TextButton", { Text = "", AutoButtonColor = false, BackgroundTransparency = 1, Position = UDim2.fromOffset(24, rowTop[id]), Size = UDim2.fromOffset(292, ROW_H), BorderSizePixel = 0, ZIndex = 2 }, Side)
		bind(b, "BackgroundColor3", "btn")
		corner(b, 18)
		local ic, img
		if CONFIG.Icons[id] then
			img = mk("ImageLabel", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(46, ROW_H / 2), Size = UDim2.fromOffset(34, 34), Image = CONFIG.Icons[id], ImageColor3 = T.ico }, b)
		else
			ic = Fx.icon(id, b, 36, T.ico)
			ic.root.Position = UDim2.fromOffset(28, (ROW_H - 36) / 2)
		end
		local hasBadge = (id == "auto" or id == "player")
		local txt = mk("TextLabel", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromOffset(88, ROW_H / 2), Size = UDim2.fromOffset(hasBadge and 120 or 186, 46), Font = F.GothamMedium, TextSize = 28, TextXAlignment = LEFT, TextColor3 = T.sub, Text = "", TextTruncate = Enum.TextTruncate.AtEnd }, b)
		bindText(txt, "nav_" .. id)
		local entry = { id = id, ic = ic, img = img, text = txt }
		if hasBadge then
			local bl = mk("TextLabel", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.fromOffset(272, ROW_H / 2), Size = UDim2.fromOffset(60, 34), Font = F.RobotoMono, TextSize = 24, TextXAlignment = RIGHT, Text = "0", TextColor3 = T.dim }, b)
			badges[id] = bl
			entry.badge = bl
		end
		navItems[#navItems + 1] = entry
		b.MouseEnter:Connect(function() if current ~= id then tw(b, 0.15, { BackgroundTransparency = 0.5 }) tw(txt, 0.15, { TextColor3 = T.text }) end end)
		b.MouseLeave:Connect(function() tw(b, 0.15, { BackgroundTransparency = 1 }) if current ~= id then tw(txt, 0.15, { TextColor3 = T.sub }) end end)
		b.MouseButton1Click:Connect(function() switchPage(id) end)
	end
end
setBadge("auto", #Cfg.steal.zones)

-- 底部:头像 + 名字,下面 Free + 绿点
local avY = userLineY + 40
local sav = box(Side, 28, avY, 76, 76, "card2", "full")
strokeOf(sav, "ring", 3)
local savImg = mk("ImageLabel", { BackgroundTransparency = 1, Position = UDim2.fromOffset(5, 5), Size = UDim2.fromOffset(66, 66), Image = "", ScaleType = Enum.ScaleType.Crop }, sav)
corner(savImg, "full")
avatarImgs[#avatarImgs + 1] = savImg
local uName = label(Side, "", 122, avY + 20, 28, "text", F.GothamBold, LEFT, 200)
uName.TextTruncate = Enum.TextTruncate.AtEnd
nameLabels[#nameLabels + 1] = uName
local planRow = mk("Frame", { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromOffset(122, avY + 56), Size = UDim2.fromOffset(200, 26), BackgroundTransparency = 1 }, Side)
mk("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, 10), SortOrder = Enum.SortOrder.LayoutOrder }, planRow)
local planL = mk("TextLabel", { BackgroundTransparency = 1, AutomaticSize = Enum.AutomaticSize.XY, Size = UDim2.fromOffset(0, 0), Font = F.GothamMedium, TextSize = 22, Text = "", LayoutOrder = 1 }, planRow)
bind(planL, "TextColor3", "sub")
bindText(planL, "user_plan")
local planDot = mk("Frame", { Size = UDim2.fromOffset(14, 14), BorderSizePixel = 0, BackgroundColor3 = GREEN, LayoutOrder = 2 }, planRow)
corner(planDot, "full")
applyIdentity()

----------------------------------------------------------------------
-- 页面切换
----------------------------------------------------------------------
Fx.token = 0
function switchPage(id)
	if current == id then return end
	closePopup()
	local old = current
	current = id
	Fx.token += 1
	local my = Fx.token
	local nf = Pages[id].frame
	local cur = Fx.curtain
	local function reveal()
		for pid, pg in pairs(Pages) do
			if pid ~= id then pg.frame.Visible = false end
		end
		nf.Visible = true
		nf.Position = UDim2.fromOffset(PX, PY + 22)
		tw(nf, 0.35, { Position = UDim2.fromOffset(PX, PY) })
		tw(cur, 0.3, { BackgroundTransparency = 1 })
		task.delay(0.32, function() if Fx.token == my then cur.Visible = false end end)
	end
	if old then
		cur.Visible = true
		tw(cur, 0.1, { BackgroundTransparency = 0 })
		task.delay(0.1, function() if Fx.token == my then reveal() end end)
	else
		reveal()
	end
	tw(selector, 0.38, { Position = UDim2.fromOffset(24, rowTop[id]) }, Enum.EasingStyle.Back)
	tw(bar, 0.38, { Position = UDim2.fromOffset(6, rowTop[id] + 14) }, Enum.EasingStyle.Back)
	paintNav()
	refreshHeader()
	-- 标题小动画
	titleL.TextTransparency = 1
	subL.TextTransparency = 1
	tw(titleL, 0.3, { TextTransparency = 0 })
	tw(subL, 0.3, { TextTransparency = 0 })
	titleBox.Position = UDim2.fromOffset(TX + 18, 59)
	tw(titleBox, 0.35, { Position = UDim2.fromOffset(TX, 59) })
end

----------------------------------------------------------------------
-- 构建所有页面
----------------------------------------------------------------------
buildHome()
buildActivity()
buildSteal()
for id, def in pairs(GENERIC) do buildGeneric(id, def) end
buildPlayers()
buildWindows()
buildServer()
buildConfig()
buildSettings()
buildOfficial()
buildPremium()
pushActivity(L("Velora Hub loaded"))

----------------------------------------------------------------------
----------------------------------------------------------------------
-- 悬浮 FPS / ms 小窗(可拖动;Windows 页可以关)
-- 左:脉搏图标(颜色 = 当前状态)  中:FPS | ms  下:状态词  右:最近 12 秒的 FPS 小柱图
----------------------------------------------------------------------
do
	local HW, HH, N = 312, 66, 12
	local hud = mk("Frame", {
		AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 72), Size = UDim2.fromOffset(HW, HH), BorderSizePixel = 0,
		BackgroundColor3 = Color3.fromRGB(10, 10, 12), BackgroundTransparency = 0.08, Visible = Cfg.hud ~= false, ZIndex = 8,
	}, gui)
	corner(hud, 18)
	local hs = mk("UIStroke", { Color = Color3.new(1, 1, 1), Thickness = 1.5, Transparency = 0.45, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, hud)
	local hg = mk("UIGradient", { Rotation = 25 }, hs)
	local function paintHud()
		hg.Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, T.accent), ColorSequenceKeypoint.new(0.5, T.ring), ColorSequenceKeypoint.new(1, T.accent) })
	end
	paintHud()
	hooks[#hooks + 1] = paintHud

	local badge = mk("Frame", { Position = UDim2.fromOffset(14, 13), Size = UDim2.fromOffset(40, 40), BorderSizePixel = 0, BackgroundColor3 = GREEN, BackgroundTransparency = 0.84 }, hud)
	corner(badge, "full")
	local bs = mk("UIStroke", { Color = GREEN, Thickness = 1.5, Transparency = 0.5, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, badge)
	local ic = Fx.icon("activity", badge, 24, GREEN)
	ic.root.AnchorPoint = Vector2.new(0.5, 0.5)
	ic.root.Position = UDim2.fromScale(0.5, 0.5)

	local top = mk("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(66, 7), Size = UDim2.fromOffset(166, 32) }, hud)
	local R = Fx.statRow(top, { big = 24, small = 13, icon = 0, real = true, align = Enum.HorizontalAlignment.Left })

	local bot = mk("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(66, 40), Size = UDim2.fromOffset(166, 18) }, hud)
	mk("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Left, VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }, bot)
	local dot = mk("Frame", { Size = UDim2.fromOffset(7, 7), BackgroundColor3 = GREEN, BorderSizePixel = 0, LayoutOrder = 1 }, bot)
	corner(dot, "full")
	local st = mk("TextLabel", { BackgroundTransparency = 1, AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 18), Font = F.GothamBold, TextSize = 13, TextColor3 = GREEN, Text = "", LayoutOrder = 2 }, bot)
	st.TextSize = 13
	local br = mk("TextLabel", { BackgroundTransparency = 1, AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 18), Font = F.GothamMedium, TextSize = 13, TextColor3 = T.dim, Text = "· Velora", LayoutOrder = 3 }, bot)
	br.TextSize = 13

	local bars, hist = {}, {}
	for i = 1, N do
		local b = mk("Frame", {
			AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromOffset(HW - 14 - (N * 5 - 2) + (i - 1) * 5, 53), Size = UDim2.fromOffset(3, 3),
			BorderSizePixel = 0, BackgroundColor3 = GREEN, BackgroundTransparency = 0.6,
		}, hud)
		corner(b, 2)
		bars[i] = b
	end

	local statusKey = "Smooth"
	local function paintLang() if st.Text ~= "" then st.Text = L(statusKey) end end
	langHooks[#langHooks + 1] = paintLang

	local KEYS, COLS = { "Smooth", "Playable", "Laggy" }, { GREEN, WARN, RED }
	local function level(f, p)
		local a = f >= 55 and 1 or (f >= 30 and 2 or 3)
		local b = p <= 80 and 1 or (p <= 160 and 2 or 3)
		return math.max(a, b)
	end
	local obj = { frame = hud }
	function obj.set(f, p)
		R.set(f, p)
		local lv = level(f, p)
		statusKey = KEYS[lv]
		st.Text = L(statusKey)
		local col = COLS[lv]
		st.TextColor3, dot.BackgroundColor3 = col, col
		badge.BackgroundColor3, bs.Color = col, col
		ic.paint(col, 0.3)
		hist[#hist + 1] = f
		if #hist > N then table.remove(hist, 1) end
		local mx = 60
		for _, v in ipairs(hist) do mx = math.max(mx, v) end
		for i = 1, N do
			local v = hist[#hist - N + i]
			local b = bars[i]
			if v then
				tw(b, 0.4, { Size = UDim2.fromOffset(3, math.clamp(math.floor(v / mx * 32), 3, 32)) })
				b.BackgroundColor3 = Fx.fpsCol(v)
				b.BackgroundTransparency = 0.15 + (N - i) * 0.035
			end
		end
	end
	Fx.hud = obj

	local drag = mk("TextButton", { Text = "", AutoButtonColor = false, BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 9 }, hud)
	dragger(drag, hud, nil, function(moved)
		if not moved then return end
		local vp, ap = gui.AbsoluteSize, hud.AbsolutePosition
		local nx = math.clamp(ap.X, 8, math.max(8, vp.X - HW - 8))
		local ny = math.clamp(ap.Y, 0, math.max(0, vp.Y - HH - 8))
		local P = hud.Position
		tw(hud, 0.2, { Position = UDim2.new(P.X.Scale, P.X.Offset + (nx - ap.X), P.Y.Scale, P.Y.Offset + (ny - ap.Y)) })
	end)
end

-- 悬浮圆角 Logo 按钮(点击开 / 关)
----------------------------------------------------------------------
local Fab = mk("TextButton", { Text = "", AutoButtonColor = false, BackgroundTransparency = 1, Position = UDim2.new(0, 26, 0.5, -24), Size = UDim2.fromOffset(48, 48), BorderSizePixel = 0, ZIndex = 10 }, gui)
local fabImg = mk("ImageLabel", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1), Image = CONFIG.Logo, ScaleType = Enum.ScaleType.Fit }, Fab)
corner(fabImg, 14)
local fabScale = mk("UIScale", {}, Fab)
do
	local drag = false
	Fab.MouseEnter:Connect(function() if not drag then tw(fabScale, 0.15, { Scale = 1.03 }) end end)
	Fab.MouseLeave:Connect(function() if not drag then tw(fabScale, 0.15, { Scale = 1 }) end end)
	Fab.InputBegan:Connect(function(i)
		if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
			drag = true
			tw(fabScale, 0.08, { Scale = 0.95 })
		end
	end)
	dragger(Fab, Fab, nil, function(moved)
		drag = false
		tw(fabScale, 0.15, { Scale = 1 })
		if not moved then toggleUI() end
	end)
end

-- 键盘:Ctrl 开关,"/" 搜索
connect(UIS.InputBegan, function(i, gp)
	if UIState.hidden or UIState.asking or UIS:GetFocusedTextBox() then return end
	if i.KeyCode == Enum.KeyCode.LeftControl or i.KeyCode == Enum.KeyCode.RightControl then
		toggleUI()
	elseif i.KeyCode == Enum.KeyCode.Slash and visible then
		if collapsed then setCollapsed(false) end
		task.defer(function()
			sbox:CaptureFocus()
			task.wait()
			sbox.Text = ""
		end)
	end
end)

----------------------------------------------------------------------
-- 主循环(每秒):FPS / Ping / 玩家数 / 计时 / 图表(启动即计时)
----------------------------------------------------------------------
local frames = 0
connect(RunService.RenderStepped, function() frames += 1 end)
do -- 光环旋转:低频更新;拖动 / 收缩 / 卡顿(FPS 低)时自动暂停,不拖慢手机
	local acc, rot = 0, 0
	connect(RunService.Heartbeat, function(dt)
		acc += dt
		if acc < 0.07 then return end
		local step = acc
		acc = 0
		if not visible or collapsed or UIState.dragging then return end
		if Live.fps > 0 and Live.fps < 30 then return end
		rot = (rot + step * 48) % 360
		for _, g in ipairs(Fx.spinB) do g.Rotation = rot end
		if Cfg.glow then
			for _, g in ipairs(Fx.spinH) do g.Rotation = rot end
		end
	end)
end
task.spawn(function()
	local last = os.clock()
	local tick = 0
	local pulse = false
	while alive do
		task.wait(1)
		if not alive then break end
		local now = os.clock()
		local dt = math.max(now - last, 0.001)
		last = now
		tick += 1
		Live.up += 1
		Live.fps = math.floor(frames / dt + 0.5)
		frames = 0
		Live.ping = getPing()
		Live.players = #Players:GetPlayers()
		Live.max = Players.MaxPlayers
		fpsRow.set(Live.fps, Live.ping)
		if Fx.hud then Fx.hud.set(Live.fps, Live.ping) end
		runTime.Text = string.format("%02d:%02d:%02d", math.floor(Live.up / 3600), math.floor((Live.up % 3600) / 60), Live.up % 60)
		setBadge("player", Live.players)
		pulse = not pulse
		tw(runDot, 1, { BackgroundTransparency = pulse and 0.55 or 0 }, Enum.EasingStyle.Sine)
		if refreshLive then refreshLive() end
		for _, f in ipairs(tickers) do pcall(f, tick) end
		if current == "player" or current == "auto" then refreshHeader() end
	end
end)

----------------------------------------------------------------------
-- 卸载 / 启动
----------------------------------------------------------------------
function unload()
	alive = false
	for _, c in ipairs(conns) do pcall(function() c:Disconnect() end) end
	pcall(function() gui:Destroy() end)
	genv.__VELORA_UNLOAD = nil
	genv.VeloraHub = nil
end
genv.__VELORA_UNLOAD = unload
genv.VeloraHub = { Hooks = Hooks, Cfg = Cfg, Toast = function(m) toast(m) end, Unload = unload, IsHidden = function() return UIState.hidden end, Show = function() UIState.show() end }

applyScale()
switchPage("home")
Live.max = Players.MaxPlayers
Live.players = #Players:GetPlayers()
setBadge("player", Live.players)
refreshLive()

----------------------------------------------------------------------
-- 入场动画(点击 / 触摸屏幕可跳过)
-- 顺序:光点 → 光线向两边展开 → V 从底部尖角往上"扫"出来 → VELORA 字母由中间向两边散开
--      → 一道光扫过 → 整体放大淡出,同时主界面弹出
----------------------------------------------------------------------
do
	local IN = CONFIG.Intro or {}
	if IN.Enabled == false then
		setVisible(true)
		task.delay(genv.__VELORA_BOOT_SECONDS or 3, function() genv.__VELORA_BOOT = nil end)
	else
		Holder.Visible = false -- 动画播完才弹出主界面,先藏起来避免闪一下
		task.spawn(function()
			local root, shown
			local function show()
				if shown or not alive then return end
				shown = true
				pcall(setVisible, true)
			end

			local ok, err = pcall(function()
				local vp = Camera.ViewportSize
				local S = math.clamp(math.min(vp.X * 0.8, vp.Y * 0.78), 200, 620)
				local GOLD = Color3.fromRGB(246, 190, 52)
				local HI = Color3.fromRGB(255, 236, 176)
				local DEEP = Color3.fromRGB(176, 120, 24)
				local WHITE = Color3.new(1, 1, 1)
				local fadeEnds = NumberSequence.new({
					NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0), NumberSequenceKeypoint.new(1, 1),
				})
				local AP = Vector2.new(0.5, 0.5)

				local function new(class, props, parent)
					local o = Instance.new(class)
					for k, v in pairs(props) do o[k] = v end
					o.Parent = parent
					return o
				end
				local function grad(parent, color, trans, rot)
					return new("UIGradient", { Color = color, Transparency = trans, Rotation = rot or 0 }, parent)
				end

				-- 图片:填了 Intro.Image 就用裁好的 V 图(横图),没填就用 Logo(当方图)
				local custom = type(IN.Image) == "string" and IN.Image ~= ""
				local img = custom and IN.Image or CONFIG.Logo
				local Vw = S * (custom and 0.86 or 0.6)
				local Vh = Vw / (custom and (IN.Aspect or 1.454) or 1)
				local VCY = 0.34
				local vBottom, vTop = S * VCY + Vh / 2, S * VCY - Vh / 2
				local LY, TY = S * 0.88, S * 0.745

				-- 根:全屏黑底。用 CanvasGroup,最后整体淡出
				local isCG, cg = pcall(Instance.new, "CanvasGroup")
				root = isCG and cg or Instance.new("Frame")
				root.Name = "VeloraIntro"
				root.BackgroundColor3 = Color3.fromRGB(5, 5, 6)
				root.BorderSizePixel = 0
				root.Size = UDim2.fromScale(1, 1)
				root.ZIndex = 10000
				root.Active = true
				if isCG then root.GroupTransparency = 1 else root.BackgroundTransparency = 1 end
				root.Parent = gui
				local function fadeRoot(t, to, style)
					tw(root, t, isCG and { GroupTransparency = to } or { BackgroundTransparency = to }, style or Enum.EasingStyle.Sine)
				end

				local skipped = false
				root.InputBegan:Connect(function(i)
					if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then skipped = true end
				end)
				local t0 = os.clock()
				local function at(t) -- 等到第 t 秒;被跳过 / 脚本被卸载就返回 false
					while alive and not skipped and os.clock() - t0 < t do task.wait() end
					return alive and not skipped
				end

				local stage = new("Frame", { BackgroundTransparency = 1, AnchorPoint = AP, Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(S, S) }, root)
				local stageScale = new("UIScale", {}, stage)

				-- 屏幕角落的斜线(像 Logo 背景那样的金色斜切线)
				local function diag(cx, cy, len, th, tr, ox, oy, s)
					local d = new("Frame", {
						AnchorPoint = AP, Position = UDim2.new(cx, ox - 56 * s, cy, oy + 56 * s), Size = UDim2.fromOffset(len, th),
						Rotation = -45, BackgroundColor3 = GOLD, BackgroundTransparency = 1, BorderSizePixel = 0,
					}, root)
					grad(d, ColorSequence.new(GOLD), fadeEnds)
					return function()
						tw(d, 2, { Position = UDim2.new(cx, ox, cy, oy) })
						tw(d, 1.6, { BackgroundTransparency = tr }, Enum.EasingStyle.Sine)
					end
				end
				local m = math.min(vp.X, vp.Y)
				local diagIn = {
					diag(0.15, 0.24, m * 0.55, 2, 0.4, 0, 0, 1),
					diag(0.15, 0.24, m * 0.34, 1, 0.75, 14, 14, 1),
					diag(0.85, 0.78, m * 0.55, 2, 0.4, 0, 0, -1),
					diag(0.85, 0.78, m * 0.34, 1, 0.75, -14, -14, -1),
				}

				-- 横线 + 光点
				local LW = S * 1.9
				local lineGlow = new("Frame", { AnchorPoint = AP, Position = UDim2.fromOffset(S / 2, LY), Size = UDim2.fromOffset(0, 8), BackgroundColor3 = GOLD, BackgroundTransparency = 0.8, BorderSizePixel = 0 }, stage)
				grad(lineGlow, ColorSequence.new(GOLD), fadeEnds)
				local line = new("Frame", { AnchorPoint = AP, Position = UDim2.fromOffset(S / 2, LY), Size = UDim2.fromOffset(0, 2), BackgroundColor3 = HI, BorderSizePixel = 0 }, stage)
				grad(line, ColorSequence.new(HI), fadeEnds)

				local SP = S * 0.11
				local spark = new("Frame", { AnchorPoint = AP, Position = UDim2.fromOffset(S / 2, LY), Size = UDim2.fromOffset(SP, SP), BackgroundTransparency = 1, Rotation = -90 }, stage)
				local sparkScale = new("UIScale", { Scale = 0 }, spark)
				local hb = new("Frame", { AnchorPoint = AP, Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(1, 0, 0, 2), BackgroundColor3 = HI, BorderSizePixel = 0 }, spark)
				grad(hb, ColorSequence.new(HI), fadeEnds)
				local vb = new("Frame", { AnchorPoint = AP, Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(0, 2, 1, 0), BackgroundColor3 = HI, BorderSizePixel = 0 }, spark)
				grad(vb, ColorSequence.new(HI), fadeEnds, 90)
				new("Frame", { AnchorPoint = AP, Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(9, 9), Rotation = 45, BackgroundColor3 = WHITE, BorderSizePixel = 0 }, spark)

				-- V:从底部尖角往上扫出来
				local clip = new("Frame", { BackgroundTransparency = 1, ClipsDescendants = true, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromOffset(S / 2, vBottom), Size = UDim2.fromOffset(Vw, 0) }, stage)
				local logo = new("ImageLabel", {
					BackgroundTransparency = 1, Image = img, ImageColor3 = Color3.fromRGB(80, 80, 80), ScaleType = Enum.ScaleType.Fit,
					AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 1), Size = UDim2.fromOffset(Vw, Vh),
				}, clip)
				local scan = new("Frame", { AnchorPoint = AP, Position = UDim2.fromOffset(S / 2, vBottom), Size = UDim2.fromOffset(Vw * 0.8, 2), BackgroundColor3 = HI, BackgroundTransparency = 1, BorderSizePixel = 0 }, stage)
				grad(scan, ColorSequence.new(HI), fadeEnds)

				-- VELORA 字母
				local fontL = Enum.Font.GothamBold
				pcall(function() fontL = Enum.Font.Michroma end)
				local goldText = ColorSequence.new({ ColorSequenceKeypoint.new(0, HI), ColorSequenceKeypoint.new(0.5, GOLD), ColorSequenceKeypoint.new(1, DEEP) })
				local STEP, ts = S * 0.125, math.max(14, math.floor(S * 0.075))
				local letters = {}
				for i, ch in ipairs({ "V", "E", "L", "O", "R", "A" }) do
					local l = new("TextLabel", {
						BackgroundTransparency = 1, AnchorPoint = AP, Position = UDim2.fromOffset(S / 2 + (i - 3.5) * STEP * 0.45, TY + S * 0.02),
						Size = UDim2.fromOffset(S * 0.13, S * 0.12), Font = fontL, Text = ch, TextSize = ts, TextColor3 = WHITE, TextTransparency = 1,
					}, stage)
					grad(l, goldText, nil, 90)
					letters[i] = l
				end

				-- 扫光
				local sweep = new("Frame", { BackgroundTransparency = 1, Size = UDim2.fromOffset(0, 0), Position = UDim2.fromOffset(S * 0.02, S * VCY), Rotation = 18 }, stage)
				local s1 = new("Frame", { AnchorPoint = AP, Size = UDim2.fromOffset(2, S * 0.8), BackgroundColor3 = WHITE, BackgroundTransparency = 1, BorderSizePixel = 0 }, sweep)
				grad(s1, ColorSequence.new(WHITE), fadeEnds, 90)
				local s2 = new("Frame", { AnchorPoint = AP, Size = UDim2.fromOffset(S * 0.07, S * 0.8), BackgroundColor3 = HI, BackgroundTransparency = 1, BorderSizePixel = 0 }, sweep)
				grad(s2, ColorSequence.new(HI), fadeEnds, 90)

				local function play()
					fadeRoot(0.35, 0)
					if not at(0.3) then return end
					tw(sparkScale, 0.6, { Scale = 1 }, Enum.EasingStyle.Back)
					tw(spark, 0.8, { Rotation = 0 })
					if not at(0.7) then return end
					tw(line, 1.1, { Size = UDim2.fromOffset(LW, 2) })
					tw(lineGlow, 1.1, { Size = UDim2.fromOffset(LW, 8) })
					if not at(0.95) then return end
					for _, f in ipairs(diagIn) do f() end
					if not at(1.05) then return end
					local ti = { Enum.EasingStyle.Quart, Enum.EasingDirection.InOut }
					tw(clip, 1.4, { Size = UDim2.fromOffset(Vw, Vh) }, ti[1], ti[2])
					tw(logo, 1.4, { ImageColor3 = WHITE }, ti[1], ti[2])
					tw(scan, 1.4, { Position = UDim2.fromOffset(S / 2, vTop) }, ti[1], ti[2])
					tw(scan, 0.2, { BackgroundTransparency = 0.05 }, Enum.EasingStyle.Sine)
					task.delay(1.1, function() tw(scan, 0.4, { BackgroundTransparency = 1 }, Enum.EasingStyle.Sine) end)
					if not at(2.05) then return end
					for k, i in ipairs({ 3, 4, 2, 5, 1, 6 }) do
						task.delay(math.floor((k - 1) / 2) * 0.12, function()
							tw(letters[i], 1.1, { Position = UDim2.fromOffset(S / 2 + (i - 3.5) * STEP, TY) })
							tw(letters[i], 0.7, { TextTransparency = 0 }, Enum.EasingStyle.Sine)
						end)
					end
					if not at(2.45) then return end
					tw(sweep, 1, { Position = UDim2.fromOffset(S * 0.98, S * VCY) }, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
					tw(s1, 0.2, { BackgroundTransparency = 0.1 }, Enum.EasingStyle.Sine)
					tw(s2, 0.2, { BackgroundTransparency = 0.9 }, Enum.EasingStyle.Sine)
					task.delay(0.8, function()
						tw(s1, 0.25, { BackgroundTransparency = 1 }, Enum.EasingStyle.Sine)
						tw(s2, 0.25, { BackgroundTransparency = 1 }, Enum.EasingStyle.Sine)
					end)
					tw(sparkScale, 0.2, { Scale = 1.6 }, Enum.EasingStyle.Quad)
					task.delay(0.2, function() tw(sparkScale, 0.6, { Scale = 1 }, Enum.EasingStyle.Sine) end)
					tw(spark, 1, { Rotation = 90 })
					at(3.55) -- 停一下再收尾
				end
				play()

				-- 收尾:整体轻微放大 + 淡出,主界面同时弹出
				if not alive then return end
				show()
				tw(stageScale, 0.9, { Scale = 1.12 }, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
				fadeRoot(0.8, 1, Enum.EasingStyle.Quad)
				task.wait(0.85)
			end)

			if not ok then warn("[Velora] intro error: " .. tostring(err)) end
			show() -- 动画出错也一定要把主界面叫出来
			if root then pcall(function() root:Destroy() end) end
			genv.__VELORA_BOOT = nil
		end)
	end
end
end
buildShell()
